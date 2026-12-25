-- Molly: the menu, and the features that plug into its pages. First feature: Shove M1.

if not shared then
	return warn("No shared, no script.")
end

if shared.Molly then
	pcall(shared.Molly.detach)
end

local Molly = { connections = {}, pages = {}, tabs = {}, painters = {}, dead = false }

-- Constants.
local WINDOW = Vector2.new(700, 446)
local TIMER_SECONDS = 8

-- Combat. Block is the F key. The gap between two M1s, how long a click is held, and how long block waits to come back
-- after an M1.
local BLOCK_KEY = Enum.KeyCode.F
local PRESS = { Goal = "KeyPress", Key = BLOCK_KEY }
local RELEASE = { Goal = "KeyRelease", Key = BLOCK_KEY }
local M1_GAP = 0.12
local M1_HOLD = 0.06
local M1_RESUME = 0.26

-- Shove M1: the shove animation, how much the enemy must face us (the cosine of the angle) and how near it may be to
-- not need to, how long before the same enemy is answered again, how long a shove stays worth answering (a late M1 is
-- only a wasted swing), how often the fighters in the folder are matched against the ones listened to, how far ahead an
-- enemy is judged, how far past the range enemies are still watched, and how long the click is held.
local SHOVE_ID = 10471336737
local SHOVE_AIM = -0.5
local SHOVE_FACE_HOLD = 0.3
local SHOVE_REPEAT = 0.14
local SHOVE_RANGE = 8
local SHOVE_CLOSE = 4
local SHOVE_COOLDOWN = 0.5
local SHOVE_LIFE = 0.5
local SHOVE_SYNC = 1
local SHOVE_LOOKAHEAD = 0.1
local SHOVE_SLACK = 10
local SHOVE_HOLD = 0.04
local SHOVE_FLAT = Vector3.new(1, 0, 1)

-- Consecutive Block: the string's animation, how far away it is blocked, and how long a string lasts when its track
-- does not say.
local CONSEC_ID = 10466974800
local CONSEC_RANGE = 8.382
local CONSEC_FALLBACK = 1
local POPPINS = "rbxasset://fonts/families/Poppins.json"
local COLORS = {
	window = Color3.fromRGB(21, 21, 21),
	sidebar = Color3.fromRGB(17, 17, 17),
	card = Color3.fromRGB(27, 27, 27),
	active = Color3.fromRGB(32, 32, 32),
	stroke = Color3.fromRGB(52, 52, 52),
	accent = Color3.fromRGB(151, 117, 127),
	text = Color3.fromRGB(226, 226, 226),
	dim = Color3.fromRGB(128, 128, 128),
}

-- Services.
local userInputService = game:GetService("UserInputService")
local runService = game:GetService("RunService")
local coreGui = game:GetService("CoreGui")
local playersService = game:GetService("Players")
local httpService = game:GetService("HttpService")

-- State.
local settings = {
	keyOne = "B",
	keyTwo = "P",
	indicators = true,
	moveTimer = true,
	animated = false,
	shoveM1 = false,
	shoveDelay = 0,
	shoveFace = true,
	keyShove = "None",
	consecBlock = false,
	consecLead = 50,
	keyConsec = "None",
}
local localPlayer = playersService.LocalPlayer
local capture = nil
local dragMode = false
local timerEnd = 0

local function connect(signal, callback)
	local connection = signal:Connect(callback)
	table.insert(Molly.connections, connection)
	return connection
end

-- Saved settings.
local CONFIG_FOLDER = "molly"
local CONFIG_FILE = CONFIG_FOLDER .. "/config.json"

-- What a value is checked against when it is loaded: the defaults give each setting its type, and these give
-- numbers their range and step.
local DEFAULTS = {}
for key, value in pairs(settings) do
	DEFAULTS[key] = value
end

local RANGES = { shoveDelay = { 0, 150 }, consecLead = { 0, 200 } }
local STEPS = { shoveDelay = 5, consecLead = 5 }
local KEY_SETTINGS = { "keyOne", "keyTwo", "keyShove", "keyConsec" }

local keyCodes = nil

---The key a name stands for, or nil. Only names the game's own key list holds are real; Unknown is not a key.
---@param name any
---@return Enum.KeyCode?
local function keyCodeOf(name)
	if type(name) ~= "string" then
		return nil
	end

	if not keyCodes then
		keyCodes = {}
		for _, item in ipairs(Enum.KeyCode:GetEnumItems()) do
			if item ~= Enum.KeyCode.Unknown then
				keyCodes[item.Name] = item
			end
		end
	end

	return keyCodes[name]
end

---Whether a loaded value is acceptable for a setting: the right type, a real key where a key is expected, a number in
---range and on the slider's step.
---@param key string
---@param value any
---@return boolean
local function fits(key, value)
	local default = DEFAULTS[key]
	if type(value) ~= type(default) then
		return false
	end

	if type(value) == "number" then
		local range = RANGES[key]
		if value ~= value or value == math.huge or value == -math.huge then
			return false
		end

		if range then
			if value < range[1] or value > range[2] then
				return false
			end

			local steps = (value - range[1]) / (STEPS[key] or 1)
			return math.abs(steps - math.floor(steps + 0.5)) < 1e-6
		end
	end

	if type(value) == "string" and string.sub(key, 1, 3) == "key" then
		return value == "None" or keyCodeOf(value) ~= nil
	end

	return true
end

local Config = { lastText = nil, queued = false, dead = false }

---Write a file without ever leaving it half written: to a copy first, read back, then swapped in and read back again.
---The copy stays until the real file is proven good.
---@param path string
---@param text string
---@return boolean
local function writeSafe(path, text)
	local temp = path .. ".tmp"
	return (pcall(function()
		writefile(temp, text)
		if readfile(temp) ~= text then
			error("the copy did not read back")
		end

		writefile(path, text)
		if readfile(path) ~= text then
			error("the file did not read back, the copy is kept")
		end

		if delfile and isfile(temp) then
			delfile(temp)
		end
	end))
end

---Load the saved settings over the defaults. A value that does not fit is skipped, with a warning, and the default stays.
function Config.load()
	if not (isfile and readfile) then
		return
	end

	local data
	for _, path in ipairs({ CONFIG_FILE, CONFIG_FILE .. ".tmp" }) do
		if isfile(path) then
			local ok, decoded = pcall(function()
				return httpService:JSONDecode(readfile(path))
			end)
			if ok and type(decoded) == "table" then
				data = decoded
				break
			end
		end
	end

	if not data then
		return
	end

	for key in pairs(DEFAULTS) do
		if data[key] ~= nil then
			if fits(key, data[key]) then
				settings[key] = data[key]
			else
				warn("[molly] ignored a saved value that does not fit: " .. key)
			end
		end
	end

	-- A key does one thing: a later duplicate loses its key.
	local taken = {}
	for _, key in ipairs(KEY_SETTINGS) do
		local name = settings[key]
		if name ~= "None" and taken[name] then
			settings[key] = DEFAULTS[key] ~= name and DEFAULTS[key] or "None"
		end

		taken[settings[key]] = true
	end
end

---Write the settings, only when they changed.
function Config.save()
	if not writefile or Config.dead then
		return
	end

	pcall(function()
		if isfolder and makefolder and not isfolder(CONFIG_FOLDER) then
			makefolder(CONFIG_FOLDER)
		end

		local text = httpService:JSONEncode(settings)
		if text ~= Config.lastText and writeSafe(CONFIG_FILE, text) then
			Config.lastText = text
		end
	end)
end

---Save a moment from now, so a dragged slider writes once.
function Config.queueSave()
	if Config.queued or Config.dead then
		return
	end

	Config.queued = true
	task.delay(1, function()
		Config.queued = false
		Config.save()
	end)
end

---Say what the menu's status card says.
local function refreshStatus()
	if Molly.statusSub then
		Molly.statusSub.Text = (settings.shoveM1 and settings.consecBlock and "shove + consec on") or (settings.shoveM1 and "shove m1 on") or (settings.consecBlock and "consec block on") or "no features on"
	end
end

local function create(class, props, parent)
	local instance = Instance.new(class)
	for name, value in pairs(props) do
		instance[name] = value
	end

	instance.Parent = parent
	return instance
end

local function round(instance, radius)
	create("UICorner", { CornerRadius = UDim.new(0, radius) }, instance)
end

local function outline(instance, color)
	create("UIStroke", { Color = color or COLORS.stroke, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, instance)
end

local function frame(parent, x, y, width, height, color, radius)
	local result = create("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, height), BackgroundColor3 = color, BorderSizePixel = 0 }, parent)
	round(result, radius or 0)
	return result
end

local function label(parent, text, x, y, width, height, size, color, weight)
	return create("TextLabel", {
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(width, height),
		BackgroundTransparency = 1,
		Text = text,
		TextSize = size,
		TextColor3 = color or COLORS.text,
		FontFace = Font.new(POPPINS, weight or Enum.FontWeight.Regular),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
end

local function button(parent, text, x, y, width, height, color, callback)
	local result = create("TextButton", {
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = text,
		TextSize = 11,
		TextColor3 = COLORS.text,
		FontFace = Font.new(POPPINS, Enum.FontWeight.Medium),
	}, parent)
	round(result, 5)
	connect(result.Activated, callback)
	return result
end

---Drag target by handle. A press that barely moves still counts as a click.
local function draggable(handle, target, allowed)
	local start, origin
	connect(handle.InputBegan, function(input)
		local kind = input.UserInputType
		if (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch) and (not allowed or allowed()) then
			start, origin = input.Position, target.Position
		end
	end)
	connect(userInputService.InputChanged, function(input)
		if start and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local offset = input.Position - start
			target.Position = UDim2.new(origin.X.Scale, origin.X.Offset + offset.X, origin.Y.Scale, origin.Y.Offset + offset.Y)
		end
	end)
	connect(userInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			start = nil
		end
	end)
end

local function card(page, title, x, y, width, height)
	local result = frame(page, x, y, width, height, COLORS.card, 6)
	outline(result)
	label(result, title, 13, 8, width - 26, 18, 12, COLORS.dim, Enum.FontWeight.Medium)
	return result
end

local function checkbox(parent, y, text, key)
	local box
	local function paint()
		box.Text = settings[key] and "\u{2713}" or ""
		box.BackgroundColor3 = settings[key] and COLORS.active or COLORS.card
	end

	box = button(parent, "", 13, y, 17, 17, COLORS.card, function()
		settings[key] = not settings[key]
		paint()
		refreshStatus()
		Config.queueSave()
	end)
	Molly.painters[key] = paint
	box.TextColor3 = COLORS.accent
	box.TextSize = 14
	outline(box)
	label(parent, text, 38, y - 1, 200, 19, 11)
	paint()
end

local function keybind(parent, y, text, key, other)
	label(parent, text, 13, y, 120, 19, 11)

	local box
	box = button(parent, settings[key], 180, y, 74, 19, COLORS.window, function()
		if capture then
			return
		end

		box.Text = "..."
		capture = function(code)
			capture = nil
			if code == Enum.KeyCode.Backspace then
				settings[key] = "None"
			elseif code ~= Enum.KeyCode.Escape and keyCodeOf(code.Name) then
				-- A key does one thing: it is refused while another setting has it.
				local taken = false
				for _, name in ipairs(KEY_SETTINGS) do
					if name ~= key and settings[name] == code.Name then
						taken = true
					end
				end

				if not taken then
					settings[key] = code.Name
				end
			end

			box.Text = settings[key]
			Config.queueSave()
		end
	end)
	outline(box)
end

---A slider bound to a number setting, with the value beside it. It follows the drag at once.
---@param parent Frame
---@param y number
---@param text string
---@param key string
---@param minimum number
---@param maximum number
---@param step number
---@param suffix string
local function slider(parent, y, text, key, minimum, maximum, step, suffix)
	label(parent, text, 13, y, 150, 17, 11)
	local value = label(parent, "", 155, y, 100, 17, 11, COLORS.dim)
	value.TextXAlignment = Enum.TextXAlignment.Right

	local track = frame(parent, 13, y + 24, 242, 4, COLORS.active, 2)
	local fill = frame(track, 0, 0, 0, 4, COLORS.accent, 2)
	local knob = frame(track, 0, -4, 12, 12, COLORS.text, 6)
	local hit = create("TextButton", {
		Position = UDim2.fromOffset(13, y + 14),
		Size = UDim2.fromOffset(242, 24),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
	}, parent)

	local function paint()
		local alpha = math.clamp((settings[key] - minimum) / (maximum - minimum), 0, 1)
		fill.Size = UDim2.fromOffset(242 * alpha, 4)
		knob.Position = UDim2.fromOffset(242 * alpha - 6, -4)
		value.Text = settings[key] .. suffix
	end

	local function follow(position)
		local alpha = math.clamp((position.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		settings[key] = minimum + math.floor((maximum - minimum) * alpha / step + 0.5) * step
		paint()
		Config.queueSave()
	end

	local dragging = false
	connect(hit.InputBegan, function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging = true
			follow(input.Position)
		end
	end)
	connect(userInputService.InputChanged, function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			follow(input.Position)
		end
	end)
	connect(userInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)

	paint()
end

-- Combat core: input, the fighters and what is answered.

---Run a feature step. A failure is warned about (at most every few seconds per feature) and does not stop the rest.
---@param name string
---@param callback function
function Molly.guard(name, callback, ...)
	local ok, message = pcall(callback, ...)
	if not ok then
		local now = os.clock()
		Molly.warnedAt = Molly.warnedAt or {}
		if now - (Molly.warnedAt[name] or 0) > 5 then
			Molly.warnedAt[name] = now
			warn("[molly] " .. name .. ": " .. tostring(message))
		end
	end
end

---The remote the game listens to, on our own character.
---@return RemoteEvent?
local function getCommunicate()
	local character = localPlayer.Character
	return character and character:FindFirstChild("Communicate")
end

---Fire the remote.
---@param payload table
---@return boolean
local function send(payload)
	local communicate = getCommunicate()
	if not communicate then
		return false
	end

	communicate:FireServer(payload)
	return true
end

---Where we stand, or nil while there is no character.
---@return Vector3?
local function getSelf()
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root and root.Position
end

---@param names table
---@return table
local function setOf(names)
	local set = {}
	for _, name in ipairs(names) do
		set[name] = true
	end

	return set
end

-- What the game puts into a character while it does something. Nothing is answered while we are in one of the first
-- states or the enemy is in one of the second, and no M1 goes out at an enemy in one of the last.
local IGNORE_LOCAL = setOf({ "Counter", "HunterCounter", "DoingEmote", "CancelEmote", "CancelEmote2", "BeingLaunched", "Ragdoll", "Freeze", "BarrageBind" })
local IGNORE_ENEMY = setOf({ "DoingEmote", "CancelEmote", "CancelEmote2", "BeingLaunched", "Freeze" })
local IGNORE_M1 = setOf({ "Counter", "AbsoluteImmortal", "AtomicCounter", "HunterCounter", "UpFrames", "Ragdoll", "ForceField", "CanBringUp" })

local DOWN_STATES = {
	[Enum.HumanoidStateType.Ragdoll] = true,
	[Enum.HumanoidStateType.FallingDown] = true,
	[Enum.HumanoidStateType.Physics] = true,
	[Enum.HumanoidStateType.Dead] = true,
}

---Whether we are knocked down or dead, and so cannot act.
---@return boolean
local function selfDown()
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return true
	end

	local ok, state = pcall(humanoid.GetState, humanoid)
	return ok and DOWN_STATES[state] == true
end

---Whether a model has a child with one of these names.
---@param model Instance
---@param set table
---@return boolean
local function hasChild(model, set)
	for _, child in ipairs(model:GetChildren()) do
		if set[child.Name] then
			return true
		end
	end

	return false
end

---Whether we can answer this enemy at all right now: neither of us is in a state that makes it pointless.
---@param record table
---@return boolean
local function answerable(record)
	local character = localPlayer.Character
	if not character or selfDown() or hasChild(character, IGNORE_LOCAL) then
		return false
	end

	return record.root.Parent ~= nil and record.humanoid.Health > 0 and not hasChild(record.model, IGNORE_ENEMY)
end

---Whether an M1 can land on this enemy.
---@param record table
---@return boolean
local function canM1(record)
	local character = localPlayer.Character
	if character and character:FindFirstChild("CanBringUp") then
		return false
	end

	return not hasChild(record.model, IGNORE_M1)
end

-- Block we pressed ourselves, so an M1 knows to let go of it.
local Block = { held = false }

-- M1.
local M1 = { nextAt = 0 }

---Send an M1. The game ignores one while block is up, so block is let go of first whenever the player may be holding
---it (the key is down, or this is a touch screen), and picked up again after the swing if the key is still down.
---@param hold number
---@return boolean sent False when the gap after the last M1 has not passed, or we cannot act.
local function sendM1(hold)
	local now = os.clock()
	if Molly.dead or now < M1.nextAt or not getCommunicate() or selfDown() then
		return false
	end

	M1.nextAt = now + math.max(M1_GAP, hold + 0.02)
	local blocking = userInputService:IsKeyDown(BLOCK_KEY)
	if blocking or userInputService.TouchEnabled or Block.held then
		Block.held = false
		send(RELEASE)
	end

	send({ Goal = "LeftClick", Mobile = true })
	task.delay(hold, function()
		-- A click that was started is always finished, even if the script is gone by then.
		send({ Goal = "LeftClickRelease", Mobile = true })
	end)

	if blocking then
		task.delay(M1_RESUME, function()
			if not Molly.dead and userInputService:IsKeyDown(BLOCK_KEY) and not userInputService:GetFocusedTextBox() then
				send(PRESS)
			end
		end)
	end

	return true
end

-- Shove M1 keeps its state here, so the enemy listeners below can reach it.
local Shove = { list = {}, again = {}, count = 0, lag = "none yet" }
local Consec = { list = {}, count = 0 }

-- Enemies: every fighter in the Live folder is listened to. A model that goes away, or whose character is replaced,
-- has all of its connections let go of, and the folder is matched against the records once a second, so no fighter is
-- missed and no record outlives its model.
local Enemies = { byModel = {}, syncAt = 0 }

---Listen to one fighter.
---@param model Instance
function Enemies.add(model)
	if Molly.dead or Enemies.byModel[model] or not model:IsA("Model") or model == localPlayer.Character then
		return
	end

	if playersService:GetPlayerFromCharacter(model) == localPlayer then
		return
	end

	local record = { model = model, alive = true, ready = false, connections = {}, listened = {}, shoveDone = setmetatable({}, { __mode = "k" }), consecDone = setmetatable({}, { __mode = "k" }) }
	Enemies.byModel[model] = record

	task.spawn(function()
		local humanoid = model:WaitForChild("Humanoid", 5)
		local root = model:WaitForChild("HumanoidRootPart", 5)

		-- The wait can end after the fighter is gone, or after it was removed by hand: then there is nothing to keep.
		if Molly.dead or Enemies.byModel[model] ~= record or not humanoid or not root then
			if Enemies.byModel[model] == record then
				Enemies.remove(model)
			end

			return
		end

		record.humanoid = humanoid
		record.root = root
		record.source = humanoid:FindFirstChildOfClass("Animator") or humanoid

		local function listen(source)
			if record.listened[source] then
				return
			end

			record.listened[source] = true
			table.insert(record.connections, source.AnimationPlayed:Connect(function(track)
				Molly.guard("animation", Shove.onTrack, record, track)
				Molly.guard("consec", Consec.onTrack, record, track)
			end))
		end

		listen(record.source)
		table.insert(record.connections, humanoid.ChildAdded:Connect(function(child)
			if child:IsA("Animator") then
				record.source = child
				listen(child)
			end
		end))
		table.insert(record.connections, model.DescendantAdded:Connect(function(instance)
			if instance.Name == "Shove" then
				Molly.guard("marker", Shove.onMarker, record, instance)
			end
		end))
		table.insert(record.connections, humanoid.Died:Connect(function()
			record.alive = false
		end))

		record.ready = true
	end)
end

---Let go of one fighter and everything that was following it.
---@param model Instance
function Enemies.remove(model)
	local record = Enemies.byModel[model]
	if not record then
		return
	end

	record.alive = false
	for _, connection in ipairs(record.connections) do
		connection:Disconnect()
	end

	for index = #Shove.list, 1, -1 do
		if Shove.list[index].record == record then
			table.remove(Shove.list, index)
		end
	end

	Enemies.byModel[model] = nil
end

---Match the folder against the records: add what is missing, drop what has left the game.
---@param now number
function Enemies.sync(now)
	local live = Enemies.live
	if not live or now - Enemies.syncAt < SHOVE_SYNC then
		return
	end

	Enemies.syncAt = now
	for _, model in ipairs(live:GetChildren()) do
		Enemies.add(model)
	end

	for model in pairs(Enemies.byModel) do
		if not model.Parent then
			Enemies.remove(model)
		end
	end
end

---Start following the folder the fighters stand in.
function Enemies.start()
	task.spawn(function()
		local live = workspace:WaitForChild("Live", 15)
		if Molly.dead or not live then
			return
		end

		Enemies.live = live
		for _, model in ipairs(live:GetChildren()) do
			Enemies.add(model)
		end

		connect(live.ChildAdded, Enemies.add)
		connect(live.ChildRemoved, Enemies.remove)
	end)
end

-- Shove M1. An enemy's shove is answered with an M1 that cuts it off. Detection does not rest on an event: each frame
-- (before the physics step and after it) the animations and the marker of every enemy in reach are read as they are, and
-- the events (the animation played, the marker added) answer on the very frame they fire when the delay is 0. The enemy
-- is judged where it will be a moment from now, has to face us unless it is right on top of us, and the click goes out
-- through our own block after we have turned to it. A shove that is over is never answered late.

---How far an enemy is across the ground, or a moment from now when that is nearer, and the way to us.
---@param record table
---@param myPos Vector3
---@return number, Vector3
local function shoveDistance(record, myPos)
	local toMe = (myPos - record.root.Position) * SHOVE_FLAT
	local velocity = record.root.AssemblyLinearVelocity * SHOVE_FLAT
	local ahead = (myPos - (record.root.Position + velocity * SHOVE_LOOKAHEAD)) * SHOVE_FLAT
	return math.min(toMe.Magnitude, ahead.Magnitude), toMe
end

---Whether a shove can be answered now: close enough, aimed our way (not asked of an enemy on top of us), and neither of
---us in a state that makes it pointless.
---@param record table
---@param myPos Vector3
---@return boolean
local function shoveReady(record, myPos)
	local distance, toMe = shoveDistance(record, myPos)
	if distance > SHOVE_RANGE then
		return false
	end

	if distance > SHOVE_CLOSE and toMe.Magnitude > 0.01 then
		local look = record.root.CFrame.LookVector * SHOVE_FLAT
		if look.Magnitude > 0.01 and look.Unit:Dot(toMe.Unit) < SHOVE_AIM then
			return false
		end
	end

	return answerable(record)
end

---A shove is answered once. The track of an animation the game plays again is the same object, so it is forgotten a
---moment after it stops, and the next shove is seen as a new one.
---@param record table
---@param track AnimationTrack
local function shoveFinished(record, track)
	record.shoveDone[track] = true
	pcall(function()
		local connection
		connection = track.Stopped:Connect(function()
			connection:Disconnect()
			task.delay(0.3, function()
				record.shoveDone[track] = nil
			end)
		end)
	end)
end

---Point us at the face lock's enemy. Shift lock (and AutoRotate) turn the character toward the camera every frame, so
---the turn is written again on every step for a short while, the last one after the camera has had its say.
local function faceApply()
	local lock = Shove.face
	if not lock then
		return
	end

	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if os.clock() > lock.untilAt or not root or not humanoid or not lock.root.Parent then
		if humanoid then
			humanoid.AutoRotate = lock.autoRotate
		end

		Shove.face = nil
		pcall(runService.UnbindFromRenderStep, runService, "MollyFace")
		return
	end

	humanoid.AutoRotate = false
	local offset = (lock.root.Position - root.Position) * SHOVE_FLAT
	if offset.Magnitude > 0.1 then
		root.CFrame = CFrame.new(root.Position, root.Position + offset.Unit)
	end
end

---Turn to the shover for the swing and keep facing it for a moment.
---@param record table
local function shoveTurn(record)
	if not settings.shoveFace then
		return
	end

	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end

	local now = os.clock()
	if Shove.face then
		Shove.face.root = record.root
		Shove.face.untilAt = now + SHOVE_FACE_HOLD
	else
		Shove.face = { root = record.root, untilAt = now + SHOVE_FACE_HOLD, autoRotate = humanoid.AutoRotate }
		pcall(runService.BindToRenderStep, runService, "MollyFace", Enum.RenderPriority.Last.Value, faceApply)
	end

	faceApply()
end

---Answer the shoves being followed whose delay is up and whose enemy is in reach: the nearest first, one click at a
---time.
---@param now number
---@param myPos Vector3
function Shove.answer(now, myPos)
	for index = #Shove.list, 1, -1 do
		local item = Shove.list[index]
		local record, track = item.record, item.track
		local gone = not record.alive or not record.root.Parent
		if track and not track.IsPlaying then
			gone = true
		elseif not track and not (item.marker and item.marker.Parent) then
			gone = true
		elseif now - item.seenAt > SHOVE_LIFE then
			gone = true
		elseif record.shoveAt and record.shoveAt >= item.seenAt then
			-- Another signal already answered this shove.
			gone = true
		end

		if gone then
			table.remove(Shove.list, index)
		end
	end

	if #Shove.list == 0 or now < M1.nextAt or (isrbxactive and not isrbxactive()) then
		return
	end

	local best, bestDistance
	for _, item in ipairs(Shove.list) do
		if now >= item.dueAt and shoveReady(item.record, myPos) and canM1(item.record) then
			local distance = shoveDistance(item.record, myPos)
			if not best or distance < bestDistance then
				best, bestDistance = item, distance
			end
		end
	end

	if not best then
		return
	end

	-- The delay counts from the moment the shove is seen, so a shove that only comes into range later is answered as
	-- soon as it does, with nothing added on top.
	local record = best.record
	shoveTurn(record)
	if not sendM1(SHOVE_HOLD) then
		return
	end

	record.shoveAt = now
	table.insert(Shove.again, { record = record, track = best.track, marker = best.marker, at = now + SHOVE_REPEAT, until_ = best.seenAt + SHOVE_LIFE + 0.3 })
	if best.track then
		shoveFinished(record, best.track)
	end

	if best.marker then
		record.shoveDone[best.marker] = true
	end

	table.remove(Shove.list, table.find(Shove.list, best))
	Shove.count += 1
	Shove.lag = string.format("%d answered, last sent %d ms after seen", Shove.count, math.floor((os.clock() - best.seenAt) * 1000 + 0.5))
	if Molly.shoveStat then
		Molly.shoveStat.Text = Shove.lag
	end
end

---A shove that is still going a moment after the M1 went out was not stopped (the click was dropped, or the enemy
---was not yet hittable): swing once more.
---@param now number
---@param myPos Vector3
function Shove.repeatPass(now, myPos)
	for index = #Shove.again, 1, -1 do
		local item = Shove.again[index]
		local record = item.record
		local active = (item.track and item.track.IsPlaying) or (item.marker and item.marker.Parent)
		if not active or not record.alive or not record.root.Parent or now > item.until_ then
			table.remove(Shove.again, index)
		elseif now >= item.at and now >= M1.nextAt and shoveReady(record, myPos) and canM1(record) then
			shoveTurn(record)
			if sendM1(SHOVE_HOLD) then
				table.remove(Shove.again, index)
			end
		end
	end
end

---Answer on this very frame, for a shove whose event has just fired.
local function shoveNow()
	local myPos = getSelf()
	if myPos and #Shove.list > 0 then
		Shove.answer(os.clock(), myPos)
	end
end

---An enemy played an animation. A shove is queued, once, whether or not it is in range yet.
---@param record table
---@param track AnimationTrack
function Shove.onTrack(record, track)
	if not settings.shoveM1 or not record.ready or not record.alive then
		return
	end

	local id = tonumber(string.match(track.Animation and track.Animation.AnimationId or "", "%d+"))
	if id ~= SHOVE_ID or record.shoveDone[track] or not track.IsPlaying then
		return
	end

	for _, item in ipairs(Shove.list) do
		if item.track == track then
			return
		end
	end

	local now = os.clock()
	if record.shoveAt and now - record.shoveAt < SHOVE_COOLDOWN then
		shoveFinished(record, track)
		return
	end

	table.insert(Shove.list, { record = record, track = track, seenAt = now - track.TimePosition, dueAt = now - track.TimePosition + settings.shoveDelay / 1000 })
	shoveNow()
end

---A shove marker is in the enemy: it appeared just now, or it is found there by the scan. It is followed for as long as
---it is there. If the animation already queued this shove, or this marker was answered, nothing happens.
---@param record table
---@param marker Instance
function Shove.onMarker(record, marker)
	if not settings.shoveM1 or not record.ready or not record.alive or record.shoveDone[marker] then
		return
	end

	local now = os.clock()
	if record.shoveAt and now - record.shoveAt < SHOVE_COOLDOWN then
		record.shoveDone[marker] = true
		return
	end

	for _, item in ipairs(Shove.list) do
		if item.record == record then
			return
		end
	end

	table.insert(Shove.list, { record = record, marker = marker, seenAt = now, dueAt = now + settings.shoveDelay / 1000 })
	shoveNow()
end

---Look for shoves nothing announced, and send the answers whose delay is up.
---@param now number
---@param myPos Vector3?
function Shove.step(now, myPos)
	faceApply()
	if not settings.shoveM1 then
		if #Shove.list > 0 then
			table.clear(Shove.list)
		end

		return
	end

	if not myPos then
		return
	end

	-- Persistent detection: nothing depends on an event arriving. Every frame, each enemy near enough has its playing
	-- animations listed and its character searched for the shove marker, so a shove is found whether its event fired
	-- or not, and whichever of the two shows first.
	Enemies.sync(now)
	for _, record in pairs(Enemies.byModel) do
		if record.ready and record.alive and record.root.Parent and ((record.root.Position - myPos) * SHOVE_FLAT).Magnitude <= SHOVE_RANGE + SHOVE_SLACK then
			for _, track in ipairs(record.source:GetPlayingAnimationTracks()) do
				Shove.onTrack(record, track)
			end

			local marker = record.model:FindFirstChild("Shove", true)
			if marker then
				Shove.onMarker(record, marker)
			end
		end
	end

	Shove.answer(now, myPos)
	Shove.repeatPass(now, myPos)
end

---Forget everything a shove was about to do.
function Shove.reset()
	table.clear(Shove.list)
	table.clear(Shove.again)
	if Shove.face then
		Shove.face.untilAt = 0
		faceApply()
	end
end

-- Consecutive Block. A string of punches is blocked from the first frame it is aimed at us in reach, and the block is
-- let go of a moment before the string ends, so the player can M1 back in its endlag. Detection reads the enemy's playing
-- animations every frame, as the shove does, and answers on the frame the animation event fires.

---Let go of block if we are the ones holding it.
local function consecRelease()
	if Block.held then
		Block.held = false
		if not userInputService:IsKeyDown(BLOCK_KEY) then
			send(RELEASE)
		end
	end
end

---Forget a finished string's track a moment after it stops, since the game plays the same track object again.
---@param record table
---@param track AnimationTrack
local function consecFinished(record, track)
	record.consecDone[track] = true
	pcall(function()
		local connection
		connection = track.Stopped:Connect(function()
			connection:Disconnect()
			task.delay(0.3, function()
				record.consecDone[track] = nil
			end)
		end)
	end)
end

---The string has ended (or is about to): let go of block so the player can M1 back.
---@param item table
local function consecFinish(item)
	if item.holding then
		consecRelease()
	end
end

---Follow a string from the moment it starts.
---@param record table
---@param track AnimationTrack
function Consec.onTrack(record, track)
	if not settings.consecBlock or not record.ready or not record.alive or record.consecDone[track] or not track.IsPlaying then
		return
	end

	local id = tonumber(string.match(track.Animation and track.Animation.AnimationId or "", "%d+"))
	if id ~= CONSEC_ID then
		return
	end

	for _, item in ipairs(Consec.list) do
		if item.track == track then
			return
		end
	end

	consecFinished(record, track)
	local now = os.clock()
	local speed = track.Speed > 0 and track.Speed or 1
	local length = track.Length > 0 and track.Length or CONSEC_FALLBACK
	local began = now - track.TimePosition / speed
	table.insert(Consec.list, { record = record, track = track, holding = false, endsAt = began + length / speed })
	local myPos = getSelf()
	if myPos then
		Consec.step(now, myPos)
	end
end

---Block the strings that are aimed at us in reach, and finish the ones that are over.
---@param now number
---@param myPos Vector3?
function Consec.step(now, myPos)
	if not settings.consecBlock then
		if #Consec.list > 0 then
			Consec.reset()
		end

		return
	end

	if not myPos then
		return
	end

	Enemies.sync(now)
	for _, record in pairs(Enemies.byModel) do
		if record.ready and record.alive and record.root.Parent and ((record.root.Position - myPos) * SHOVE_FLAT).Magnitude <= CONSEC_RANGE + SHOVE_SLACK then
			for _, track in ipairs(record.source:GetPlayingAnimationTracks()) do
				Consec.onTrack(record, track)
			end
		end
	end

	for index = #Consec.list, 1, -1 do
		local item = Consec.list[index]
		local record, track = item.record, item.track
		local over = not track.IsPlaying or now >= item.endsAt - settings.consecLead / 1000
		local dead = not record.alive or not record.root.Parent or selfDown()
		if dead then
			if item.holding then
				consecRelease()
			end

			table.remove(Consec.list, index)
		elseif over then
			consecFinish(item)
			table.remove(Consec.list, index)
		elseif not item.holding then
			-- Blocks once the string is aimed at us in reach, and keeps it up until it ends.
			local distance, toMe = shoveDistance(record, myPos)
			local aimed = distance <= SHOVE_CLOSE or toMe.Magnitude < 0.01 or (record.root.CFrame.LookVector * SHOVE_FLAT).Unit:Dot(toMe.Unit) >= SHOVE_AIM
			if distance <= CONSEC_RANGE and aimed and answerable(record) and not (isrbxactive and not isrbxactive()) then
				item.holding = true
				Consec.count += 1
				if not userInputService:IsKeyDown(BLOCK_KEY) then
					Block.held = true
					send(PRESS)
				end

				if Molly.consecStat then
					Molly.consecStat.Text = string.format("%d blocked", Consec.count)
				end
			end
		end
	end
end

---Let go of everything.
function Consec.reset()
	for _, item in ipairs(Consec.list) do
		if item.holding then
			consecRelease()
		end
	end

	table.clear(Consec.list)
end

function Molly.select(name)
	for key, page in pairs(Molly.pages) do
		local active = key == name
		local tab = Molly.tabs[key]
		page.Visible = active
		tab.button.BackgroundTransparency = active and 0 or 1
		tab.bar.Visible = active
		tab.text.TextColor3 = active and COLORS.text or COLORS.dim
		tab.icon.TextColor3 = active and COLORS.text or COLORS.dim
	end
end

local function addTab(sidebar, window, name, glyph, y)
	local tab = {}
	tab.button = button(sidebar, "", 9, y, 112, 25, COLORS.active, function()
		Molly.select(name)
	end)
	tab.bar = frame(tab.button, 0, 4, 2, 17, COLORS.accent, 1)
	tab.icon = label(tab.button, glyph, 9, 0, 18, 25, 13, COLORS.dim)
	tab.text = label(tab.button, name, 33, 0, 76, 25, 11, COLORS.dim, Enum.FontWeight.Medium)

	local page = create("Frame", { Position = UDim2.fromOffset(132, 0), Size = UDim2.fromOffset(WINDOW.X - 132, WINDOW.Y), BackgroundTransparency = 1 }, window)
	Molly.pages[name] = page
	Molly.tabs[name] = tab
	return page
end

function Molly.detach()
	-- Save while the settings are still ours, then stop every queued save and delayed click.
	Config.save()
	Config.dead = true
	Molly.dead = true
	for model in pairs(Enemies.byModel) do
		Enemies.remove(model)
	end

	Shove.reset()
	Consec.reset()
	for _, connection in ipairs(Molly.connections) do
		connection:Disconnect()
	end

	table.clear(Molly.connections)
	if Molly.gui then
		Molly.gui:Destroy()
	end

	if shared.Molly == Molly then
		shared.Molly = nil
	end
end

local function build()
	Molly.gui = create("ScreenGui", { Name = "Molly", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 100 }, (gethui and gethui()) or coreGui)

	local window = frame(Molly.gui, 0, 0, WINDOW.X, WINDOW.Y, COLORS.window, 8)
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Active = true
	outline(window)

	local viewport = workspace.CurrentCamera.ViewportSize
	create("UIScale", { Scale = math.min(1, (viewport.X - 20) / WINDOW.X, (viewport.Y - 20) / WINDOW.Y) }, window)

	local sidebar = frame(window, 0, 0, 131, WINDOW.Y, COLORS.sidebar, 8)
	sidebar.Active = true
	frame(window, 131, 0, 1, WINDOW.Y, COLORS.stroke)

	local title = label(sidebar, "Molly<font color=\"rgb(151,117,127)\">.</font>", 17, 17, 100, 28, 21, COLORS.text, Enum.FontWeight.SemiBold)
	title.RichText = true
	label(sidebar, "MOLLY", 18, 45, 100, 12, 8, COLORS.dim, Enum.FontWeight.Medium)

	label(sidebar, "Features", 9, 66, 100, 16, 11, COLORS.dim)
	local pages = {}
	pages.Combat = addTab(sidebar, window, "Combat", "\u{2694}", 82)
	pages.Movement = addTab(sidebar, window, "Movement", "\u{27A4}", 113)
	pages.Whitelist = addTab(sidebar, window, "Whitelist", "\u{265F}", 144)
	label(sidebar, "Utility", 9, 174, 100, 16, 11, COLORS.dim)
	pages.Misc = addTab(sidebar, window, "Misc", "\u{2699}", 189)
	pages.Macros = addTab(sidebar, window, "Macros", "\u{2572}", 221)
	pages.Timing = addTab(sidebar, window, "Timing", "\u{25C9}", 253)

	local status = frame(sidebar, 7, 405, 118, 31, COLORS.card, 5)
	outline(status)
	frame(status, 9, 12, 7, 7, COLORS.accent, 4)
	label(status, "Menu ready", 25, 3, 90, 13, 10, COLORS.text, Enum.FontWeight.Medium)
	Molly.statusSub = label(status, "no features on", 25, 16, 90, 11, 8, COLORS.dim)

	for name, page in pairs(pages) do
		if name ~= "Misc" and name ~= "Combat" then
			local empty = card(page, name, 10, 18, 268, 70)
			label(empty, "Nothing here yet", 13, 34, 200, 18, 11)
		end
	end

	-- Combat: Shove M1.
	local shove = card(pages.Combat, "Shove M1", 10, 18, 268, 178)
	checkbox(shove, 37, "Shove M1", "shoveM1")
	keybind(shove, 62, "Toggle Key", "keyShove", "keyOne")
	checkbox(shove, 88, "Face enemy", "shoveFace")
	slider(shove, 114, "M1 Delay", "shoveDelay", 0, 150, 5, " ms")
	Molly.shoveStat = label(shove, Shove.lag, 13, 152, 242, 17, 10, COLORS.dim)

	-- Combat: Consecutive Block.
	local consec = card(pages.Combat, "Consecutive Block", 10, 206, 268, 152)
	checkbox(consec, 37, "Consecutive Block", "consecBlock")
	keybind(consec, 62, "Toggle Key", "keyConsec", "keyOne")
	slider(consec, 88, "Unblock Lead", "consecLead", 0, 200, 5, " ms")
	Molly.consecStat = label(consec, "0 blocked", 13, 126, 242, 17, 10, COLORS.dim)
	refreshStatus()

	-- Indicator: the move timer readout.
	local indicator = frame(Molly.gui, 0, 0, 110, 28, COLORS.window, 6)
	indicator.Position = UDim2.new(0.5, -55, 0.15, 0)
	indicator.Active = true
	indicator.Visible = false
	outline(indicator, COLORS.accent)
	local readout = label(indicator, "Move 8.0s", 0, 0, 110, 28, 12, COLORS.text, Enum.FontWeight.Medium)
	readout.TextXAlignment = Enum.TextXAlignment.Center
	draggable(indicator, indicator, function()
		return dragMode
	end)

	local interface = card(pages.Misc, "Interface", 10, 18, 268, 230)
	keybind(interface, 37, "Menu Key 1", "keyOne", "keyTwo")
	keybind(interface, 62, "Menu Key 2", "keyTwo", "keyOne")
	checkbox(interface, 88, "Indicators", "indicators")
	checkbox(interface, 113, "Move Timer", "moveTimer")
	checkbox(interface, 138, "Animated Background", "animated")
	button(interface, "Test move timer (8s)", 13, 163, 242, 22, COLORS.accent, function()
		timerEnd = os.clock() + TIMER_SECONDS
	end)
	local drag
	drag = button(interface, "Drag Indicators", 13, 193, 242, 22, COLORS.accent, function()
		dragMode = not dragMode
		drag.Text = dragMode and "Done dragging" or "Drag Indicators"
	end)

	connect(runService.RenderStepped, function()
		local left = math.max(0, timerEnd - os.clock())
		indicator.Visible = dragMode or (settings.indicators and settings.moveTimer and left > 0)
		readout.Text = string.format("Move %.1fs", left > 0 and left or TIMER_SECONDS)
	end)

	-- The small button that brings the menu back.
	local opener
	local pressedAt
	local function setOpen(open)
		window.Visible = open
		opener.Visible = not open
	end

	opener = button(Molly.gui, "M", 10, 80, 28, 28, COLORS.sidebar, function()
		-- A drag of the button should not also open the menu.
		if not pressedAt or (opener.AbsolutePosition - pressedAt).Magnitude < 6 then
			setOpen(true)
		end
	end)
	round(opener, 14)
	outline(opener, COLORS.accent)
	opener.Visible = false
	connect(opener.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			pressedAt = opener.AbsolutePosition
		end
	end)
	draggable(opener, opener)
	draggable(sidebar, window)

	local close = button(window, "\u{00D7}", WINDOW.X - 27, 4, 22, 18, COLORS.window, function()
		setOpen(false)
	end)
	close.TextSize = 18
	close.TextColor3 = COLORS.dim
	close.ZIndex = 5

	connect(userInputService.InputBegan, function(input, processed)
		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end

		if capture then
			capture(input.KeyCode)
			return
		end

		if processed or userInputService:GetFocusedTextBox() then
			return
		end

		local name = input.KeyCode.Name
		if name == settings.keyOne or name == settings.keyTwo then
			setOpen(not window.Visible)
		elseif name == settings.keyConsec then
			settings.consecBlock = not settings.consecBlock
			Molly.painters.consecBlock()
			refreshStatus()
			Config.queueSave()
		elseif name == settings.keyShove then
			settings.shoveM1 = not settings.shoveM1
			Molly.painters.shoveM1()
			refreshStatus()
			Config.queueSave()
		end
	end)

	-- Every feature runs from here, each in its own guard so one failing does not stop the others.
	local function frameStep()
		local now = os.clock()
		local myPos = getSelf()
		Molly.guard("consec", Consec.step, now, myPos)
		Molly.guard("shove", Shove.step, now, myPos)
	end

	-- Before the physics step as well as after it, so a shove is seen a frame sooner.
	connect(runService.PreSimulation, frameStep)
	connect(runService.Heartbeat, frameStep)

	Molly.select("Misc")
end

local function start()
	Config.load()
	build()
	Enemies.start()
end

local ok, message = xpcall(start, debug.traceback)
if not ok then
	warn("Molly failed to start: " .. tostring(message))
	Molly.detach()
else
	shared.Molly = Molly
end
