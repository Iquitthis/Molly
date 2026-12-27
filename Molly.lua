-- Molly: the menu, and the features that plug into its pages. First feature: Shove M1.

if not shared then
	return warn("No shared, no script.")
end

if shared.Molly then
	pcall(shared.Molly.detach)
end

local Molly = { connections = {}, pages = {}, tabs = {}, painters = {}, held = {}, dead = false }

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

-- Auto Block: the animations of plain M1 swings and of the M1 uppercut (the uppercut move is not in it); how wide the
-- aim cone is (widened by how much of the view our body fills, never past the maximum) and how wide it is up close;
-- how far in front of us an enemy must be (the cosine of the angle, since block only stops blows from the front) and
-- how near counts as overlapping; how far past the range a held block lasts; how long a swing's track may stop before
-- its end and still count as cut short; how long a marker's hold is renewed for, and the longest a marker swing is
-- followed; how long a swing lasts when its track does not say; the most the ping adds to a hold; how far ahead an
-- enemy's position is read; and the shortest hold the marker may end.
local UPPERCUT_IDS = { [10503381238] = true, [13379003796] = true }
local M1_IDS = {
	[10469493270] = true,
	[10469630950] = true,
	[10469639222] = true,
	[10469643643] = true,
	[13532562418] = true,
	[13532600125] = true,
	[13532604085] = true,
	[13294471966] = true,
	[13491635433] = true,
	[13296577783] = true,
	[13295919399] = true,
	[13295936866] = true,
	[13370310513] = true,
	[13390230973] = true,
	[13378751717] = true,
	[13378708199] = true,
	[14004222985] = true,
	[13997092940] = true,
	[14001963401] = true,
	[14136436157] = true,
	[15259161390] = true,
	[15240216931] = true,
	[15240176873] = true,
	[15162694192] = true,
	[16515503507] = true,
	[16515520431] = true,
	[16515448089] = true,
	[16552234590] = true,
	[17889458563] = true,
	[17889461810] = true,
	[17889471098] = true,
	[17889290569] = true,
	[123005629431309] = true,
	[100059874351664] = true,
	[104895379416342] = true,
}
local BLOCK_AIM = math.rad(70)
local BLOCK_AIM_MAX = math.rad(115)
local BLOCK_HITBOX = 2.5
local BLOCK_CLOSE = 5
local BLOCK_CLOSE_AIM = math.rad(110)
local BLOCK_RELEASE_PAST = 8
local BLOCK_CUT_SLACK = 0.04
local BLOCK_MARKER_RENEW = 0.12
local BLOCK_MARKER_MAX = 1
local BLOCK_FALLBACK = 0.5
local BLOCK_PING_MAX = 0.1
local BLOCK_FRONT = -0.2
local SIDE_IDS = { [10480793962] = true, [10480796021] = true }
local BLOCK_OVERLAP = 2
local BLOCK_LOOKAHEAD = 0.2
local BLOCK_MIN_HOLD = 0.1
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
	on = Color3.fromRGB(94, 203, 119),
}

-- Services.
local userInputService = game:GetService("UserInputService")
local runService = game:GetService("RunService")
local coreGui = game:GetService("CoreGui")
local playersService = game:GetService("Players")
local httpService = game:GetService("HttpService")
local statsService = game:GetService("Stats")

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
	autoBlock = false,
	blockUppercut = true,
	blockRange = 12,
	blockTail = 40,
	keyBlock = "None",
	deviceSpoof = false,
	keySpoof = "None",
	mouseTap = false,
	keyTap = "None",
	holdShove = false,
	holdConsec = false,
	holdBlock = false,
	holdSide = false,
	holdPredict = false,
	sideM1 = false,
	keySide = "None",
	sideRange = 10,
	sideDelay = 0,
	sidePredict = false,
	keyPredict = "None",
	predictRange = 12,
	predictTail = 200,
	featIndicator = true,
	featX = 0.012,
	featY = 0.35,
}
local localPlayer = playersService.LocalPlayer

-- The features of the Combat tab: the setting that switches each on, its key, and the setting that makes the key a hold.
-- In Hold mode the checkbox is the master switch and the feature runs only while its key is down; the key never touches
-- the checkbox.
local FEATURES = {
	{ flag = "shoveM1", name = "Shove M1", key = "keyShove", hold = "holdShove" },
	{ flag = "consecBlock", name = "Consecutive Block", key = "keyConsec", hold = "holdConsec" },
	{ flag = "autoBlock", name = "Auto Block", key = "keyBlock", hold = "holdBlock" },
	{ flag = "sideM1", name = "Side Dash M1", key = "keySide", hold = "holdSide" },
	{ flag = "sidePredict", name = "Predict Block", key = "keyPredict", hold = "holdPredict" },
}
local HOLD_OF = {}
for _, feature in ipairs(FEATURES) do
	HOLD_OF[feature.flag] = feature.hold
end

---Whether a feature is running right now.
---@param flag string
---@return boolean
local function active(flag)
	if not settings[flag] then
		return false
	end

	return not settings[HOLD_OF[flag]] or Molly.held[flag] == true
end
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

local RANGES = { shoveDelay = { 0, 150 }, consecLead = { 0, 200 }, blockRange = { 5, 30 }, blockTail = { 0, 150 }, sideRange = { 4, 20 }, sideDelay = { 0, 150 }, predictRange = { 5, 30 }, predictTail = { 0, 400 }, featX = { 0, 1 }, featY = { 0, 1 } }
local STEPS = { shoveDelay = 5, consecLead = 5, blockRange = 1, blockTail = 5, sideRange = 1, sideDelay = 5, predictRange = 1, predictTail = 5, featX = 0.001, featY = 0.001 }
local KEY_SETTINGS = { "keyOne", "keyTwo", "keyShove", "keyConsec", "keyBlock", "keySpoof", "keyTap", "keySide", "keyPredict" }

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
	if not Molly.statusSub then
		return
	end

	local on = {}
	for _, feature in ipairs(FEATURES) do
		if active(feature.flag) then
			table.insert(on, feature.name)
		end
	end

	Molly.statusSub.Text = #on > 0 and #on .. " feature" .. (#on > 1 and "s" or "") .. " on" or "no features on"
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
local function draggable(handle, target, allowed, finished)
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
			local moved = start ~= nil
			start = nil
			if moved and finished then
				finished()
			end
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

-- Block: every swing or string owns its own hold, and block is down while any hold is. Block that the player holds
-- with the key is never pressed again or let go of from here.
local Block = { holding = false, holds = {}, pausedUntil = 0 }

-- A click of the mouse held down by Mouse Tap: no automatic M1 goes out while it is.
local Tap = { down = false }

---Press or let go of block to match the holds.
---@param now number
function Block.update(now)
	local wanted = false
	for owner, deadline in pairs(Block.holds) do
		if deadline <= now then
			Block.holds[owner] = nil
		else
			wanted = true
		end
	end

	if wanted then
		if not Block.holding and now >= Block.pausedUntil and not userInputService:IsKeyDown(BLOCK_KEY) and not selfDown() then
			Block.holding = send(PRESS)
		end

		return
	end

	if Block.holding then
		Block.holding = false
		if not userInputService:IsKeyDown(BLOCK_KEY) then
			send(RELEASE)
		end
	end
end

---Hold block for this owner from now.
---@param owner table
---@param seconds number
---@param now number
function Block.hold(owner, seconds, now)
	Block.holds[owner] = now + seconds
	Block.update(now)
end

---Drop one owner's hold.
---@param owner table
---@param now number
function Block.cut(owner, now)
	if Block.holds[owner] ~= nil then
		Block.holds[owner] = nil
		Block.update(now)
	end
end

---Forget every hold, and let go of block when asked to.
---@param release boolean?
function Block.reset(release)
	table.clear(Block.holds)
	local was = Block.holding
	Block.holding = false
	if was and release and not userInputService:IsKeyDown(BLOCK_KEY) then
		send(RELEASE)
	end
end

-- M1.
local M1 = { nextAt = 0 }

---Send an M1. The game ignores one while block is up, so block is let go of first whenever the player may be holding
---it (the key is down, or this is a touch screen), and picked up again after the swing if the key is still down.
---@param hold number
---@return boolean sent False when the gap after the last M1 has not passed, or we cannot act.
local function sendM1(hold)
	local now = os.clock()
	if Molly.dead or Tap.down or now < M1.nextAt or not getCommunicate() or selfDown() then
		return false
	end

	M1.nextAt = now + math.max(M1_GAP, hold + 0.02)
	local blocking = userInputService:IsKeyDown(BLOCK_KEY)
	if blocking or userInputService.TouchEnabled or Block.holding then
		-- Our own block is dropped for the swing and comes back on its own while a hold is still on.
		Block.holding = false
		Block.pausedUntil = now + hold + 0.06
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
local AutoBlock = { list = {}, count = 0 }
local SideDash = { pending = {}, count = 0 }
local Predict = { list = {}, count = 0 }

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

	local record = { model = model, alive = true, ready = false, connections = {}, listened = {}, shoveDone = setmetatable({}, { __mode = "k" }), consecDone = setmetatable({}, { __mode = "k" }), blockDone = setmetatable({}, { __mode = "k" }), predictDone = setmetatable({}, { __mode = "k" }), sideDone = setmetatable({}, { __mode = "k" }), sideTracks = setmetatable({}, { __mode = "k" }) }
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
				Molly.guard("autoblock", AutoBlock.onTrack, record, track)
				Molly.guard("predict", Predict.onTrack, record, track)
				Molly.guard("side", SideDash.onTrack, record, track)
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
			elseif instance.Name == "M1ing" and instance.Parent == model then
				Molly.guard("blockmarker", AutoBlock.onMarker, record, instance)
			end

			if instance.Name == "SideDash" or instance.Name == "dodgevelocity" or instance.Name == "InDash" then
				Molly.guard("sidemarker", SideDash.onMarker, record, instance)
				if instance.Name == "SideDash" then
					Molly.guard("predictmarker", Predict.onMarker, record, instance)
				end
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

---The tracks an enemy is playing. They are read once per frame (in the pass before physics) and the pass after it
---reuses them: events cover anything that starts in between.
---@param record table
---@return table
local function playingTracks(record)
	if not record.tracks or (Molly.fresh and record.tracksPass ~= Molly.pass) then
		record.tracks = record.source:GetPlayingAnimationTracks()
		record.tracksPass = Molly.pass
	end

	return record.tracks
end

---Whether an enemy is within this many studs across the ground, without making any vectors.
---@param record table
---@param myPos Vector3
---@param reach number
---@return boolean
local function isNear(record, myPos, reach)
	local position = record.root.Position
	local dx, dz = position.X - myPos.X, position.Z - myPos.Z
	return dx * dx + dz * dz <= reach * reach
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
	local target = lock.root.Position
	if lock.lead and lock.lead > 0 then
		-- Aim a little ahead of a dasher, never more than a few studs.
		local ahead = lock.root.AssemblyLinearVelocity * SHOVE_FLAT * lock.lead
		if ahead.Magnitude > 3 then
			ahead = ahead.Unit * 3
		end

		target = target + ahead
	end

	local offset = (target - root.Position) * SHOVE_FLAT
	if offset.Magnitude > 0.1 then
		root.CFrame = CFrame.new(root.Position, root.Position + offset.Unit)
	end
end

---Turn to the shover for the swing and keep facing it for a moment.
---@param record table
local function shoveTurn(record, lead)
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
		Shove.face.lead = lead
		Shove.face.untilAt = now + SHOVE_FACE_HOLD
	else
		Shove.face = { root = record.root, lead = lead, untilAt = now + SHOVE_FACE_HOLD, autoRotate = humanoid.AutoRotate }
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
	if not active("shoveM1") or not record.ready or not record.alive then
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
	if not active("shoveM1") or not record.ready or not record.alive or record.shoveDone[marker] then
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
	if not active("shoveM1") then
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
	if Molly.fresh then
		Enemies.sync(now)
		for _, record in pairs(Enemies.byModel) do
			if record.ready and record.alive and record.root.Parent and isNear(record, myPos, SHOVE_RANGE + SHOVE_SLACK) then
				for _, track in ipairs(playingTracks(record)) do
					Shove.onTrack(record, track)
				end

				local marker = record.model:FindFirstChild("Shove", true)
				if marker then
					Shove.onMarker(record, marker)
				end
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
local function consecRelease(item)
	Block.cut(item, os.clock())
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
		consecRelease(item)
	end
end

---Follow a string from the moment it starts.
---@param record table
---@param track AnimationTrack
function Consec.onTrack(record, track)
	if not active("consecBlock") or not record.ready or not record.alive or record.consecDone[track] or not track.IsPlaying then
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
	if not active("consecBlock") then
		if #Consec.list > 0 then
			Consec.reset()
		end

		return
	end

	if not myPos then
		return
	end

	if Molly.fresh then
		Enemies.sync(now)
		for _, record in pairs(Enemies.byModel) do
			if record.ready and record.alive and record.root.Parent and isNear(record, myPos, CONSEC_RANGE + SHOVE_SLACK) then
				for _, track in ipairs(playingTracks(record)) do
					Consec.onTrack(record, track)
				end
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
				consecRelease(item)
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
				Block.hold(item, math.huge, now)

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
			consecRelease(item)
		end
	end

	table.clear(Consec.list)
end

-- Auto Block. Only M1 swings and M1 uppercuts are answered (the uppercut move, shoves, strings and everything else
-- are left alone). A swing is blocked on the frame its animation starts, or the frame the enemy's M1 marker appears,
-- whichever the game shows first. Block only stops blows from the front, so an enemy is a threat only while it is in
-- front of us, aimed at us, and (where it will be when the blow lands) in reach. Every swing owns its own hold, so a
-- chain of M1s is one unbroken block. A hold ends when the swing does: when the game takes the enemy's M1 marker away,
-- when its track ends (plus the tail and half the ping), or at once when the swing is cut short (the track stops early,
-- or the enemy is ragdolled, frozen or launched).

local pingAt, pingValue = -1, 0

---Half the round trip, so a hold lasts until the server has seen the swing end.
---@param now number
---@return number
local function pingLead(now)
	if now - pingAt >= 0.5 then
		pingAt = now
		local ok, value = pcall(function()
			return statsService.Network.ServerStatsItem["Data Ping"]:GetValue()
		end)
		pingValue = ok and type(value) == "number" and math.clamp(value / 2000, 0, BLOCK_PING_MAX) or 0
	end

	return pingValue
end

---The way we face, flat on the ground.
---@return Vector3?
local function getSelfLook()
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root and root.CFrame.LookVector * SHOVE_FLAT
end

---Whether a blow from this enemy can be stopped by blocking and is meant for us: in front of us, aimed at us (the cone
---widens with how much of the view our body fills), and at this distance.
---@param record table
---@param myPos Vector3
---@param myLook Vector3?
---@param distance number
---@return boolean
local function blockAimed(record, myPos, myLook, distance)
	local toMe = (myPos - record.root.Position) * SHOVE_FLAT
	if toMe.Magnitude < 0.01 then
		return true
	end

	if distance > BLOCK_OVERLAP and myLook and myLook.Magnitude > 0.01 and myLook.Unit:Dot(-toMe.Unit) < BLOCK_FRONT then
		return false
	end

	local look = record.root.CFrame.LookVector * SHOVE_FLAT
	if look.Magnitude < 0.01 then
		return true
	end

	local limit = distance <= BLOCK_CLOSE and BLOCK_CLOSE_AIM or math.min(BLOCK_AIM + math.atan(BLOCK_HITBOX / distance), BLOCK_AIM_MAX)
	return math.acos(math.clamp(look.Unit:Dot(toMe.Unit), -1, 1)) <= limit
end

---Where the enemy is in relation to us when the blow lands: across the ground, now or a little ahead (never past the
---end of the swing), whichever is nearer.
---@param record table
---@param myPos Vector3
---@param seconds number
---@return number
local function threatDistance(record, myPos, seconds)
	local position = record.root.Position
	local velocity = record.root.AssemblyLinearVelocity
	local ahead = math.clamp(seconds, 0, BLOCK_LOOKAHEAD)
	local nowX, nowZ = position.X - myPos.X, position.Z - myPos.Z
	local laterX, laterZ = nowX + velocity.X * ahead, nowZ + velocity.Z * ahead
	return math.min(math.sqrt(nowX * nowX + nowZ * nowZ), math.sqrt(laterX * laterX + laterZ * laterZ))
end

---Drop one swing's hold.
---@param item table
local function blockCut(item)
	Block.cut(item, os.clock())
end

---Whether a swing was cut short: the enemy was ragdolled, frozen or launched.
---@param record table
---@return boolean
local function swingCancelled(record)
	local model = record.model
	return model:FindFirstChild("Ragdoll") ~= nil or model:FindFirstChild("Freeze") ~= nil or model:FindFirstChild("BeingLaunched") ~= nil
end

---Judge one swing: block it if it is a threat, and say whether it is over.
---@param item table
---@param now number
---@param myPos Vector3
---@param myLook Vector3?
---@return boolean done
local function blockJudge(item, now, myPos, myLook)
	local record, track = item.record, item.track
	if not record.alive or not record.root.Parent or selfDown() then
		blockCut(item)
		return true
	end

	-- A swing that was cut short stops blocking at once, however much of its track was left.
	if swingCancelled(record) or (track and not track.IsPlaying and now < item.endsAt - BLOCK_CUT_SLACK) then
		blockCut(item)
		return true
	end

	local tail = settings.blockTail / 1000
	local settle = tail + item.ping

	-- The game's own marker ends the swing when it goes, once it has been seen, and never sooner than a minimum hold.
	local marker = item.marker or record.m1ing
	if marker and marker.Parent then
		item.sawMarker = true
	elseif item.sawMarker and not item.gone and (not item.holdAt or now - item.holdAt >= BLOCK_MIN_HOLD) then
		item.gone = now
		item.endsAt = math.min(item.endsAt, now)
		if item.holding then
			Block.hold(item, settle, now)
		end
	end

	if now >= item.endsAt + settle then
		blockCut(item)
		return true
	end

	local distance = threatDistance(record, myPos, item.endsAt - now)
	if item.holding then
		if distance > settings.blockRange + BLOCK_RELEASE_PAST then
			blockCut(item)
			return true
		end

		-- A marker lasts as long as the swing does, so its hold is renewed for as long as it is there.
		if item.marker and not item.gone then
			Block.hold(item, BLOCK_MARKER_RENEW + item.ping, now)
		end

		return false
	end

	if distance <= settings.blockRange and blockAimed(record, myPos, myLook, distance) and answerable(record) and not (isrbxactive and not isrbxactive()) then
		item.holding = true
		item.holdAt = now
		AutoBlock.count += 1
		if Molly.blockStat then
			Molly.blockStat.Text = string.format("%d blocked", AutoBlock.count)
		end

		if item.marker and not item.gone then
			Block.hold(item, BLOCK_MARKER_RENEW + item.ping, now)
		else
			Block.hold(item, math.max(item.endsAt + settle - now, settle), now)
		end
	end

	return false
end

---Start following a swing.
---@param record table
---@param track AnimationTrack?
---@param marker Instance?
local function blockAdd(record, track, marker)
	local now = os.clock()
	local item = { record = record, track = track, marker = marker, holding = false, ping = pingLead(now) }
	if track then
		local speed = track.Speed > 0 and track.Speed or 1
		local length = track.Length > 0 and track.Length or BLOCK_FALLBACK
		item.endsAt = now - track.TimePosition / speed + length / speed
	else
		item.endsAt = now + BLOCK_MARKER_MAX
	end

	table.insert(AutoBlock.list, item)
	local myPos = getSelf()
	if myPos and blockJudge(item, now, myPos, getSelfLook()) then
		table.remove(AutoBlock.list, table.find(AutoBlock.list, item))
	end
end

---An enemy played an animation: an M1 swing or an M1 uppercut is followed.
---@param record table
---@param track AnimationTrack
function AutoBlock.onTrack(record, track)
	if not active("autoBlock") or not record.ready or not record.alive or record.blockDone[track] or not track.IsPlaying then
		return
	end

	local id = tonumber(string.match(track.Animation and track.Animation.AnimationId or "", "%d+"))
	if not id or not (M1_IDS[id] or (settings.blockUppercut and UPPERCUT_IDS[id])) then
		return
	end

	record.blockDone[track] = true
	pcall(function()
		local connection
		connection = track.Stopped:Connect(function()
			connection:Disconnect()
			task.delay(0.3, function()
				record.blockDone[track] = nil
			end)
		end)
	end)

	-- The marker may have been followed first: the swing is then the same one, now with its real length.
	for _, item in ipairs(AutoBlock.list) do
		if item.record == record and item.marker and not item.track and not item.gone then
			local speed = track.Speed > 0 and track.Speed or 1
			local length = track.Length > 0 and track.Length or BLOCK_FALLBACK
			item.track = track
			item.endsAt = os.clock() - track.TimePosition / speed + length / speed
			return
		end
	end

	blockAdd(record, track, nil)
end

---The game marked an enemy as in the middle of an M1: followed when nothing else is being followed for it and it is
---not playing an animation that is known to be something else.
---@param record table
---@param marker Instance
function AutoBlock.onMarker(record, marker)
	record.m1ing = marker
	if not active("autoBlock") or not record.ready or not record.alive then
		return
	end

	for _, item in ipairs(AutoBlock.list) do
		if item.record == record and not item.gone then
			return
		end
	end

	for _, track in ipairs(playingTracks(record)) do
		local id = tonumber(string.match(track.Animation and track.Animation.AnimationId or "", "%d+"))
		if id and track.IsPlaying and (SHOVE_ID == id or CONSEC_ID == id or (UPPERCUT_IDS[id] and not settings.blockUppercut)) then
			return
		end
	end

	blockAdd(record, nil, marker)
end

---Find swings nothing announced, judge every swing being followed, and keep block in step with the holds.
---@param now number
---@param myPos Vector3?
function AutoBlock.step(now, myPos)
	if not active("autoBlock") then
		if #AutoBlock.list > 0 then
			AutoBlock.reset()
		end

		return
	end

	if not myPos then
		return
	end

	if Molly.fresh then
		Enemies.sync(now)
		local reach = settings.blockRange + SHOVE_SLACK
		for _, record in pairs(Enemies.byModel) do
			if record.ready and record.alive and record.root.Parent and isNear(record, myPos, reach) then
				for _, track in ipairs(playingTracks(record)) do
					AutoBlock.onTrack(record, track)
				end

				local marker = record.model:FindFirstChild("M1ing")
				record.m1ing = marker
				if marker then
					AutoBlock.onMarker(record, marker)
				end
			end
		end
	end

	if #AutoBlock.list == 0 then
		return
	end

	local myLook = getSelfLook()
	for index = #AutoBlock.list, 1, -1 do
		if blockJudge(AutoBlock.list[index], now, myPos, myLook) then
			table.remove(AutoBlock.list, index)
		end
	end
end

---Let go of every swing.
function AutoBlock.reset()
	for _, item in ipairs(AutoBlock.list) do
		blockCut(item)
	end

	table.clear(AutoBlock.list)
end

-- Side Dash M1. An enemy's side dash is answered with an M1 as it comes out of the dash. A dash is seen three ways, and
-- whichever shows first answers: its animation (the event, and the animations read every frame), the game's dash
-- marker, and the enemy's own movement (a sudden burst of sideways speed, whatever the animation). Close up the dash is
-- taken from any side and with a wider window; farther out the enemy has to face us and not be carrying itself away. The
-- turn leads the dasher a little, and the click goes out on the same frame as the turn.

local DASH_FLAGS = setOf({ "dodgevelocity", "InDash", "SideDash" })
local SIDE_NO_M1 = setOf({ "Counter", "AtomicCounter", "HunterCounter" })
local SIDE = {
	START_WINDOW = 0.2, CLOSE_WINDOW = 0.4, COOLDOWN = 0.3, AIM_DOT = 0.2, CLOSE_DIST = 6,
	BURST_SPEED = 34, BURST_JUMP = 22, CLOSE_SPEED = 30, CLOSE_JUMP = 18, KEEN_SPEED = 22, KEEN_JUMP = 12,
	MARK_KEEN = 0.2, SIDEWAYS = 0.7, HURT_QUIET = 0.6, AWAY_SPEED = 8, LOOKAHEAD = 0.1, CLOSE_SLACK = 4,
	RETRY = 0.25, CLOSE_RETRY = 0.4, HOLD = 0.04, LEAD = 0.1, TRACK_LIFE = 0.5, REACH_SLACK = 10,
}

---The id of an animation track, or nil.
---@param track AnimationTrack
---@return number?
local function animationId(track)
	return tonumber(string.match(track.Animation and track.Animation.AnimationId or "", "%d+"))
end

---Cosine of the angle between the way an enemy faces and the way to us, across the ground.
---@param record table
---@param myPos Vector3
---@return number
local function aimCosine(record, myPos)
	local toMe = (myPos - record.root.Position) * SHOVE_FLAT
	local look = record.root.CFrame.LookVector * SHOVE_FLAT
	if toMe.Magnitude < 0.01 or look.Magnitude < 0.01 then
		return 1
	end

	return look.Unit:Dot(toMe.Unit)
end

---Whether an M1 may go out at this enemy: only a counter is worth sparing.
---@param record table
---@return boolean
local function canSideM1(record)
	local character = localPlayer.Character
	if character and character:FindFirstChild("CanBringUp") then
		return false
	end

	return not hasChild(record.model, SIDE_NO_M1)
end

---Whether a dash is already carrying the enemy away from us.
---@param record table
---@param myPos Vector3
---@return boolean
local function movingAway(record, myPos)
	local flat = record.root.AssemblyLinearVelocity * SHOVE_FLAT
	if flat.Magnitude < SIDE.BURST_SPEED - 4 then
		return false
	end

	local offset = (myPos - record.root.Position) * SHOVE_FLAT
	if offset.Magnitude < 0.1 then
		return false
	end

	return flat:Dot(offset.Unit) < -SIDE.AWAY_SPEED
end

---Whether the enemy is playing a side dash animation.
---@param record table
---@return boolean
local function playingSideDash(record)
	for _, track in ipairs(playingTracks(record)) do
		local id = animationId(track)
		if id and SIDE_IDS[id] and track.IsPlaying then
			return true
		end
	end

	return false
end

---Turn to the dasher, ahead of where it is going, and click on the same frame.
---@param record table
---@param seenAt number
---@param age number? How far into its animation the dash was when seen, nil when seen by its movement.
---@return boolean done False when only the M1 gap turned it down, so it is worth another try.
local function answerSide(record, seenAt, age)
	if not active("sideM1") or not record.alive or not answerable(record) or not canSideM1(record) then
		return true
	end

	local now = os.clock()
	shoveTurn(record, SIDE.LEAD)
	if not sendM1(SIDE.HOLD) then
		return M1.nextAt <= now
	end

	SideDash.count += 1
	local waited = math.floor((now - seenAt) * 1000 + 0.5)
	local how = age and string.format("seen +%d ms in", math.floor(age * 1000 + 0.5)) or "by movement"
	if Molly.sideStat then
		Molly.sideStat.Text = string.format("%d answered, %s, sent +%d ms", SideDash.count, how, waited)
	end

	return true
end

---A side dash has just begun: answered on this very frame, or when its delay is up. Returns whether it is dealt with.
---@param record table
---@param myPos Vector3
---@param now number
---@param age number?
---@return boolean
local function startSide(record, myPos, now, age)
	if record.sideAt and now - record.sideAt < SIDE.COOLDOWN then
		return true
	end

	if isrbxactive and not isrbxactive() then
		return false
	end

	local distance = threatDistance(record, myPos, SIDE.LOOKAHEAD)
	if distance > settings.sideRange then
		return false
	end

	local close = distance <= SIDE.CLOSE_DIST
	if age and age > (close and SIDE.CLOSE_WINDOW or SIDE.START_WINDOW) then
		return true
	end

	if not close and (aimCosine(record, myPos) < SIDE.AIM_DOT or movingAway(record, myPos)) then
		return false
	end

	if not answerable(record) then
		return false
	end

	record.sideAt = now
	local delay = settings.sideDelay / 1000
	local retry = close and SIDE.CLOSE_RETRY or SIDE.RETRY
	if delay <= 0 then
		if not answerSide(record, now, age) then
			table.insert(SideDash.pending, { record = record, dueAt = now, seenAt = now, age = age, expiresAt = now + retry })
		end

		return true
	end

	table.insert(SideDash.pending, { record = record, dueAt = now + delay, seenAt = now, age = age, expiresAt = now + delay + SIDE.RETRY })
	return true
end

---Send the answers whose delay is up, and drop the ones that took too long or no longer make sense.
---@param now number
local function stepPending(now)
	local pending = SideDash.pending
	for index = #pending, 1, -1 do
		local item = pending[index]
		if now > item.expiresAt or not item.record.alive then
			table.remove(pending, index)
		elseif now >= item.dueAt and answerSide(item.record, item.seenAt, item.age) then
			table.remove(pending, index)
		end
	end
end

---An enemy played an animation: a side dash is answered the moment it is seen, and kept in sight until it is.
---@param record table
---@param track AnimationTrack
function SideDash.onTrack(record, track)
	if not active("sideM1") or not record.ready or not record.alive or record.sideDone[track] then
		return
	end

	local id = animationId(track)
	if not id or not SIDE_IDS[id] or not track.IsPlaying then
		return
	end

	local myPos = getSelf()
	if not myPos then
		return
	end

	-- Not in range yet or not answerable yet: step looks again every frame while the dash is young.
	if startSide(record, myPos, os.clock(), track.TimePosition) then
		record.sideDone[track] = true
		pcall(function()
			local connection
			connection = track.Stopped:Connect(function()
				connection:Disconnect()
				task.delay(0.3, function()
					record.sideDone[track] = nil
				end)
			end)
		end)
	else
		record.sideTracks[track] = os.clock()
	end
end

---A dash marker appeared in an enemy's character: SideDash is a side dash by name; the others are one when a side dash
---animation is playing, and otherwise make the movement check keener for a moment.
---@param record table
---@param instance Instance
function SideDash.onMarker(record, instance)
	if not active("sideM1") or not record.ready or not record.alive or not DASH_FLAGS[instance.Name] then
		return
	end

	local myPos = getSelf()
	if not myPos then
		return
	end

	local now = os.clock()
	if instance.Name == "SideDash" or playingSideDash(record) then
		startSide(record, myPos, now, 0)
	else
		record.dashMarkAt = now
	end
end

---Whether the enemy's speed across the ground has just leapt sideways: a side dash, whatever its animation.
---@param record table
---@param now number
---@return boolean
local function burstSideways(record, now)
	local root, humanoid = record.root, record.humanoid
	if record.lastHealth and humanoid.Health < record.lastHealth then
		record.hurtAt = now
	end

	record.lastHealth = humanoid.Health

	local velocity = root.AssemblyLinearVelocity * SHOVE_FLAT
	if velocity.Magnitude < 1 and record.motionPos and now > record.motionAt then
		velocity = (root.Position - record.motionPos) * SHOVE_FLAT / (now - record.motionAt)
	end

	record.motionPos, record.motionAt = root.Position, now

	local previous = record.planar or velocity
	local older = record.planarOlder or previous
	record.planarOlder, record.planar = previous, velocity

	local keen = record.dashMarkAt and now - record.dashMarkAt < SIDE.MARK_KEEN
	local close = record.sideNear
	local speed = keen and SIDE.KEEN_SPEED or (close and SIDE.CLOSE_SPEED or SIDE.BURST_SPEED)
	local leap = keen and SIDE.KEEN_JUMP or (close and SIDE.CLOSE_JUMP or SIDE.BURST_JUMP)
	if velocity.Magnitude < speed or now - (record.hurtAt or 0) <= SIDE.HURT_QUIET then
		return false
	end

	if math.max((velocity - previous).Magnitude, (velocity - older).Magnitude) < leap then
		return false
	end

	local state = humanoid:GetState()
	if state == Enum.HumanoidStateType.Ragdoll or state == Enum.HumanoidStateType.FallingDown or state == Enum.HumanoidStateType.PlatformStanding then
		return false
	end

	local look = root.CFrame.LookVector * SHOVE_FLAT
	local along = look.Magnitude >= 0.1 and look.Unit:Dot(velocity.Unit) or 0
	return math.abs(along) < SIDE.SIDEWAYS
end

---One pass of side dash M1. The pass before physics reads animations and markers; the one after it watches movement,
---and both send the answers whose time has come.
---@param now number
---@param myPos Vector3?
function SideDash.step(now, myPos)
	if not active("sideM1") then
		if #SideDash.pending > 0 then
			table.clear(SideDash.pending)
		end

		return
	end

	if not myPos then
		return
	end

	stepPending(now)
	local reach = settings.sideRange + SIDE.REACH_SLACK
	for model, record in pairs(Enemies.byModel) do
		if record.ready and record.alive and record.root.Parent and record.humanoid.Health > 0 and isNear(record, myPos, reach) then
			if Molly.fresh then
				for track, seenAt in pairs(record.sideTracks) do
					if not track.IsPlaying or now - seenAt > SIDE.TRACK_LIFE or record.sideDone[track] then
						record.sideTracks[track] = nil
					elseif startSide(record, myPos, now, track.TimePosition) then
						record.sideDone[track] = true
						record.sideTracks[track] = nil
					end
				end

				for _, track in ipairs(playingTracks(record)) do
					SideDash.onTrack(record, track)
				end

				local marker = record.model:FindFirstChild("SideDash")
				if marker and not record.sideDone[marker] then
					record.sideDone[marker] = true
					SideDash.onMarker(record, marker)
				elseif not marker then
					record.sideDone.marker = nil
				end
			else
				record.sideNear = isNear(record, myPos, SIDE.CLOSE_DIST + SIDE.CLOSE_SLACK)
				if burstSideways(record, now) then
					startSide(record, myPos, now, nil)
				end
			end
		else
			record.planar, record.planarOlder, record.motionPos = nil, nil, nil
		end
	end
end

---Forget everything a side dash was about to do.
function SideDash.reset()
	table.clear(SideDash.pending)
	for _, record in pairs(Enemies.byModel) do
		table.clear(record.sideTracks)
		record.sideAt = nil
	end
end

-- Predict Block. An enemy's side dash close to us is blocked from the moment it starts, before its M1 exists to be
-- answered, and block is let go of once the dash and a short tail are over. It is the passive answer to a side dash; the
-- aggressive one is Side Dash M1.


---Whether an enemy is in front of us (block only stops blows from the front).
---@param record table
---@param myPos Vector3
---@param myLook Vector3?
---@param distance number
---@return boolean
local function isInFront(record, myPos, myLook, distance)
	local toMe = (myPos - record.root.Position) * SHOVE_FLAT
	if distance <= BLOCK_OVERLAP or toMe.Magnitude < 0.01 or not myLook or myLook.Magnitude < 0.01 then
		return true
	end

	return myLook.Unit:Dot(-toMe.Unit) >= BLOCK_FRONT
end

---Judge one dash: block it if it is a threat in reach, and say whether it is over.
---@param item table
---@param now number
---@param myPos Vector3
---@param myLook Vector3?
---@return boolean done
local function predictJudge(item, now, myPos, myLook)
	local record, track = item.record, item.track
	if not record.alive or not record.root.Parent or selfDown() or swingCancelled(record) then
		Block.cut(item, now)
		return true
	end

	local tail = settings.predictTail / 1000
	if track and not track.IsPlaying and now < item.endsAt - BLOCK_CUT_SLACK and not item.holding then
		return true
	end

	if item.marker and not item.marker.Parent and not item.gone then
		item.gone = now
		item.endsAt = now
		if item.holding then
			Block.hold(item, tail, now)
		end
	end

	if now >= item.endsAt + tail then
		Block.cut(item, now)
		return true
	end

	local distance = threatDistance(record, myPos, BLOCK_LOOKAHEAD)
	if item.holding then
		if distance > settings.predictRange + BLOCK_RELEASE_PAST then
			Block.cut(item, now)
			return true
		end

		if item.marker and not item.gone then
			Block.hold(item, BLOCK_MARKER_RENEW + tail, now)
		end

		return false
	end

	if distance <= settings.predictRange and isInFront(record, myPos, myLook, distance) and not movingAway(record, myPos) and answerable(record) and not (isrbxactive and not isrbxactive()) then
		item.holding = true
		Predict.count += 1
		if Molly.predictStat then
			Molly.predictStat.Text = string.format("%d blocked", Predict.count)
		end

		if item.marker and not item.gone then
			Block.hold(item, BLOCK_MARKER_RENEW + tail, now)
		else
			Block.hold(item, math.max(item.endsAt + tail - now, tail), now)
		end
	end

	return false
end

---Start following a dash.
---@param record table
---@param track AnimationTrack?
---@param marker Instance?
local function predictAdd(record, track, marker)
	local now = os.clock()
	local item = { record = record, track = track, marker = marker, holding = false }
	if track then
		local speed = track.Speed > 0 and track.Speed or 1
		local length = track.Length > 0 and track.Length or BLOCK_FALLBACK
		item.endsAt = now - track.TimePosition / speed + length / speed
	else
		item.endsAt = now + BLOCK_MARKER_MAX
	end

	table.insert(Predict.list, item)
	local myPos = getSelf()
	if myPos and predictJudge(item, now, myPos, getSelfLook()) then
		table.remove(Predict.list, table.find(Predict.list, item))
	end
end

---An enemy played an animation: a side dash is followed.
---@param record table
---@param track AnimationTrack
function Predict.onTrack(record, track)
	if not active("sidePredict") or not record.ready or not record.alive or record.predictDone[track] or not track.IsPlaying then
		return
	end

	local id = animationId(track)
	if not id or not SIDE_IDS[id] then
		return
	end

	record.predictDone[track] = true
	pcall(function()
		local connection
		connection = track.Stopped:Connect(function()
			connection:Disconnect()
			task.delay(0.3, function()
				record.predictDone[track] = nil
			end)
		end)
	end)

	for _, item in ipairs(Predict.list) do
		if item.record == record and item.marker and not item.track and not item.gone then
			local speed = track.Speed > 0 and track.Speed or 1
			local length = track.Length > 0 and track.Length or BLOCK_FALLBACK
			item.track = track
			item.endsAt = os.clock() - track.TimePosition / speed + length / speed
			return
		end
	end

	predictAdd(record, track, nil)
end

---The game's SideDash marker appeared in an enemy: followed when nothing else is being followed for it.
---@param record table
---@param marker Instance
function Predict.onMarker(record, marker)
	if not active("sidePredict") or not record.ready or not record.alive then
		return
	end

	for _, item in ipairs(Predict.list) do
		if item.record == record and not item.gone then
			return
		end
	end

	predictAdd(record, nil, marker)
end

---Find dashes nothing announced and judge every dash being followed.
---@param now number
---@param myPos Vector3?
function Predict.step(now, myPos)
	if not active("sidePredict") then
		if #Predict.list > 0 then
			Predict.reset()
		end

		return
	end

	if not myPos then
		return
	end

	if Molly.fresh then
		local reach = settings.predictRange + SHOVE_SLACK
		for _, record in pairs(Enemies.byModel) do
			if record.ready and record.alive and record.root.Parent and isNear(record, myPos, reach) then
				for _, track in ipairs(playingTracks(record)) do
					Predict.onTrack(record, track)
				end

				local marker = record.model:FindFirstChild("SideDash")
				if marker then
					Predict.onMarker(record, marker)
				end
			end
		end
	end

	if #Predict.list == 0 then
		return
	end

	local myLook = getSelfLook()
	for index = #Predict.list, 1, -1 do
		if predictJudge(Predict.list[index], now, myPos, myLook) then
			table.remove(Predict.list, index)
		end
	end
end

---Let go of every dash.
function Predict.reset()
	for _, item in ipairs(Predict.list) do
		Block.cut(item, os.clock())
	end

	table.clear(Predict.list)
end

-- Device Spoofer. The game's own scripts are shown a PC: no touch screen, a keyboard and a mouse, the last input from a
-- keyboard, a Windows platform. Molly's own reads see the real values (checkcaller). The hooks go in the first time the
-- spoofer is switched on and stay for the session, passing everything through while it is off. A script that read the
-- device once when it loaded has to load again (a respawn is usually enough).

local SPOOF_VALUES = { TouchEnabled = false, KeyboardEnabled = true, MouseEnabled = true, GamepadEnabled = false, VREnabled = false }
local Spoof = shared.MollySpoof or { on = false, installed = false }
shared.MollySpoof = Spoof

---Hook the input service's reads. Returns false when the executor lacks what is needed.
---@return boolean
function Spoof.install()
	if Spoof.installed then
		return true
	end

	if not (hookmetamethod and newcclosure and checkcaller and getnamecallmethod) then
		Spoof.failed = true
		return false
	end

	Spoof.service = userInputService
	local methods = {
		GetLastInputType = newcclosure(function()
			return Enum.UserInputType.Keyboard
		end),
		GetPlatform = newcclosure(function()
			return Enum.Platform.Windows
		end),
	}

	local oldIndex
	oldIndex = hookmetamethod(game, "__index", newcclosure(function(self, key)
		if Spoof.on and self == Spoof.service and not checkcaller() then
			local value = SPOOF_VALUES[key]
			if value ~= nil then
				return value
			end

			if methods[key] then
				return methods[key]
			end
		end

		return oldIndex(self, key)
	end))

	local oldNamecall
	oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
		if Spoof.on and self == Spoof.service and not checkcaller() then
			local method = getnamecallmethod()
			if method == "GetLastInputType" then
				return Enum.UserInputType.Keyboard
			elseif method == "GetPlatform" then
				return Enum.Platform.Windows
			end
		end

		return oldNamecall(self, ...)
	end))

	Spoof.installed = true
	return true
end

---Follow the setting, and keep the card's line up to date.
function Spoof.step()
	local want = settings.deviceSpoof and not Molly.dead
	if want and not Spoof.installed then
		Spoof.install()
	end

	Spoof.on = want and Spoof.installed or false
	if Molly.deviceStat then
		local text = (Spoof.failed and want) and "Spoofer needs hookmetamethod" or (Spoof.on and "Spoofer on, respawn to apply" or "Spoofer off")
		if Molly.deviceStat.Text ~= text then
			Molly.deviceStat.Text = text
		end
	end
end

-- Mouse Tap. The left mouse button is sent to the game as an M1: the press when the button goes down, the release when
-- it comes up, and nothing in between, since the game keeps swinging while the click is held. Block is let go of first,
-- as for any M1. A click on a button or a window is not an M1.

---Whether the pointer is over one of Molly's windows or a clickable part of the game's own screen.
---@param input InputObject
---@return boolean
local function overGui(input)
	local mouse = userInputService:GetMouseLocation()
	for _, object in ipairs({ Molly.window, Molly.opener }) do
		if object and object.Visible then
			local position, size = object.AbsolutePosition, object.AbsoluteSize
			if mouse.X >= position.X and mouse.X <= position.X + size.X and mouse.Y >= position.Y and mouse.Y <= position.Y + size.Y then
				return true
			end
		end
	end

	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return false
	end

	local ok, objects = pcall(playerGui.GetGuiObjectsAtPosition, playerGui, input.Position.X, input.Position.Y)
	if not ok then
		return false
	end

	for _, object in ipairs(objects) do
		if object.Visible and (object:IsA("GuiButton") or object.Active) then
			return true
		end
	end

	return false
end

---The mouse went down.
---@param input InputObject
---@param processed boolean
function Tap.press(input, processed)
	if Molly.dead or Tap.down or not settings.mouseTap or capture or dragMode or userInputService:GetFocusedTextBox() then
		return
	end

	if processed and overGui(input) then
		return
	end

	if not getCommunicate() then
		return
	end

	local now = os.clock()
	if userInputService:IsKeyDown(BLOCK_KEY) or userInputService.TouchEnabled or Block.holding then
		Block.holding = false
		Block.pausedUntil = now + M1_HOLD
		send(RELEASE)
	end

	Tap.down = true
	M1.nextAt = math.max(M1.nextAt, now + M1_GAP)
	send({ Goal = "LeftClick", Mobile = true })
end

---The mouse came up (or the toggle went off, or we are leaving): the click is always finished.
function Tap.release()
	if not Tap.down then
		return
	end

	Tap.down = false
	M1.nextAt = math.max(M1.nextAt, os.clock() + M1_GAP)
	send({ Goal = "LeftClickRelease", Mobile = true })
	if userInputService:IsKeyDown(BLOCK_KEY) and not userInputService:GetFocusedTextBox() then
		task.delay(M1_HOLD, function()
			if not Molly.dead and userInputService:IsKeyDown(BLOCK_KEY) then
				send(PRESS)
			end
		end)
	end
end

---Finish a click whose release was missed.
function Tap.step()
	if Tap.down and (not settings.mouseTap or not userInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)) then
		Tap.release()
	end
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

local function addTab(sidebar, window, name, glyph, y, canvasHeight)
	local tab = {}
	tab.button = button(sidebar, "", 9, y, 112, 25, COLORS.active, function()
		Molly.select(name)
	end)
	tab.bar = frame(tab.button, 0, 4, 2, 17, COLORS.accent, 1)
	tab.icon = label(tab.button, glyph, 9, 0, 18, 25, 13, COLORS.dim)
	tab.text = label(tab.button, name, 33, 0, 76, 25, 11, COLORS.dim, Enum.FontWeight.Medium)

	local page = create(canvasHeight and "ScrollingFrame" or "Frame", { Position = UDim2.fromOffset(132, 0), Size = UDim2.fromOffset(WINDOW.X - 132, WINDOW.Y), BackgroundTransparency = 1 }, window)
	if canvasHeight then
		page.CanvasSize = UDim2.fromOffset(0, canvasHeight)
		page.ScrollBarThickness = 4
		page.BorderSizePixel = 0
		page.ScrollingDirection = Enum.ScrollingDirection.Y
	end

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
	AutoBlock.reset()
	Predict.reset()
	SideDash.reset()
	Block.reset(true)
	Tap.release()
	Spoof.on = false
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
	Molly.window = window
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
	pages.Combat = addTab(sidebar, window, "Combat", "\u{2694}", 82, 640)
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

	-- Combat: one card per feature. Each has its master checkbox, its key, and Hold Mode (the feature runs only while the
	-- key is down).
	local shove = card(pages.Combat, "Shove M1", 10, 18, 268, 202)
	checkbox(shove, 37, "Shove M1", "shoveM1")
	keybind(shove, 62, "Key", "keyShove", "keyOne")
	checkbox(shove, 88, "Hold Mode", "holdShove")
	checkbox(shove, 113, "Face enemy", "shoveFace")
	slider(shove, 139, "M1 Delay", "shoveDelay", 0, 150, 5, " ms")
	Molly.shoveStat = label(shove, Shove.lag, 13, 177, 242, 17, 10, COLORS.dim)

	local consec = card(pages.Combat, "Consecutive Block", 10, 230, 268, 170)
	checkbox(consec, 37, "Consecutive Block", "consecBlock")
	keybind(consec, 62, "Key", "keyConsec", "keyOne")
	checkbox(consec, 88, "Hold Mode", "holdConsec")
	slider(consec, 114, "Unblock Lead", "consecLead", 0, 200, 5, " ms")
	Molly.consecStat = label(consec, "0 blocked", 13, 148, 242, 17, 10, COLORS.dim)

	local side = card(pages.Combat, "Side Dash M1", 10, 410, 268, 210)
	checkbox(side, 37, "Side Dash M1", "sideM1")
	keybind(side, 62, "Key", "keySide", "keyOne")
	checkbox(side, 88, "Hold Mode", "holdSide")
	slider(side, 114, "Range", "sideRange", 4, 20, 1, " studs")
	slider(side, 150, "M1 Delay", "sideDelay", 0, 150, 5, " ms")
	Molly.sideStat = label(side, "0 answered", 13, 188, 242, 17, 10, COLORS.dim)

	local autoBlock = card(pages.Combat, "Auto Block", 288, 18, 268, 238)
	checkbox(autoBlock, 37, "Auto Block", "autoBlock")
	keybind(autoBlock, 62, "Key", "keyBlock", "keyOne")
	checkbox(autoBlock, 88, "Hold Mode", "holdBlock")
	checkbox(autoBlock, 113, "Block uppercut", "blockUppercut")
	slider(autoBlock, 139, "Block Range", "blockRange", 5, 30, 1, " studs")
	slider(autoBlock, 175, "Hold Tail", "blockTail", 0, 150, 5, " ms")
	Molly.blockStat = label(autoBlock, "0 blocked", 13, 213, 242, 17, 10, COLORS.dim)

	local predict = card(pages.Combat, "Predict Block", 288, 266, 268, 210)
	checkbox(predict, 37, "Predict Block", "sidePredict")
	keybind(predict, 62, "Key", "keyPredict", "keyOne")
	checkbox(predict, 88, "Hold Mode", "holdPredict")
	slider(predict, 114, "Range", "predictRange", 5, 30, 1, " studs")
	slider(predict, 150, "Hold Tail", "predictTail", 0, 400, 5, " ms")
	Molly.predictStat = label(predict, "0 blocked", 13, 188, 242, 17, 10, COLORS.dim)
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

	-- Misc: Device Spoofer and Mouse Tap.
	local device = card(pages.Misc, "Device", 288, 18, 268, 172)
	checkbox(device, 37, "Device Spoofer", "deviceSpoof")
	keybind(device, 62, "Spoofer Key", "keySpoof", "keyOne")
	checkbox(device, 88, "Mouse Tap", "mouseTap")
	keybind(device, 113, "Tap Key", "keyTap", "keyOne")
	Molly.deviceStat = label(device, "Spoofer off", 13, 144, 242, 17, 10, COLORS.dim)

	-- Misc: the feature window, a small see-through list of the Combat features: green while one is running, grey
	-- while it is not. It can be moved while the menu is open, and where it is left is kept.
	local windowCard = card(pages.Misc, "Feature Window", 10, 258, 268, 62)
	checkbox(windowCard, 37, "Show feature window", "featIndicator")
	local featureFrame = frame(Molly.gui, 0, 0, 160, 10 + #FEATURES * 20, COLORS.window, 6)
	featureFrame.BackgroundTransparency = 0.6
	featureFrame.Position = UDim2.fromScale(settings.featX, settings.featY)
	local featureRows, featureShown = {}, {}
	for index, feature in ipairs(FEATURES) do
		featureRows[index] = label(featureFrame, feature.name, 12, 5 + (index - 1) * 20, 140, 18, 11, COLORS.dim, Enum.FontWeight.Medium)
	end

	draggable(featureFrame, featureFrame, function()
		return window.Visible
	end, function()
		local view = workspace.CurrentCamera.ViewportSize
		if not (view.X > 0 and view.Y > 0) then
			return
		end

		local position = featureFrame.AbsolutePosition
		settings.featX = math.clamp(math.floor(position.X / view.X * 1000 + 0.5) / 1000, 0, 1)
		settings.featY = math.clamp(math.floor(position.Y / view.Y * 1000 + 0.5) / 1000, 0, 1)
		Config.queueSave()
	end)

	connect(runService.RenderStepped, function()
		featureFrame.Visible = settings.featIndicator
		featureFrame.Active = window.Visible
		for index, feature in ipairs(FEATURES) do
			local on = active(feature.flag)
			if featureShown[index] ~= on then
				featureShown[index] = on
				featureRows[index].TextColor3 = on and COLORS.on or COLORS.dim
			end
		end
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
	Molly.opener = opener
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
		end

		if name == settings.keySpoof then
			settings.deviceSpoof = not settings.deviceSpoof
			Molly.painters.deviceSpoof()
			Config.queueSave()
		end

		if name == settings.keyTap then
			settings.mouseTap = not settings.mouseTap
			Molly.painters.mouseTap()
			Config.queueSave()
		end

		-- A feature's key: in Hold Mode it runs the feature while it is down, otherwise it switches it on or off.
		for _, feature in ipairs(FEATURES) do
			if name == settings[feature.key] then
				if settings[feature.hold] then
					Molly.held[feature.flag] = true
				else
					settings[feature.flag] = not settings[feature.flag]
					Molly.painters[feature.flag]()
					Config.queueSave()
				end

				refreshStatus()
			end
		end
	end)

	-- Letting go of a feature's key ends its Hold Mode run, whatever else is going on.
	connect(userInputService.InputEnded, function(input)
		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end

		local name = input.KeyCode.Name
		for _, feature in ipairs(FEATURES) do
			if name == settings[feature.key] and Molly.held[feature.flag] then
				Molly.held[feature.flag] = nil
				refreshStatus()
			end
		end
	end)

	-- Mouse Tap: the left button is the M1 while it is held.
	connect(userInputService.InputBegan, function(input, processed)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			Molly.guard("tap", Tap.press, input, processed)
		end
	end)
	connect(userInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			Molly.guard("tap", Tap.release)
		end
	end)

	-- Block stays up through a physical release of the key while a swing is still being held against.
	connect(userInputService.InputEnded, function(input)
		if input.KeyCode == BLOCK_KEY and Block.holding then
			task.delay(0.03, function()
				if not Molly.dead and Block.holding then
					send(PRESS)
				end
			end)
		end
	end)

	-- A new character starts with nothing held.
	connect(localPlayer.CharacterRemoving, function()
		Shove.reset()
		Consec.reset()
		AutoBlock.reset()
		Predict.reset()
		SideDash.reset()
		Block.reset(false)
		Tap.down = false
	end)

	-- Every feature runs from here, each in its own guard so one failing does not stop the others.
	local function frameStep(fresh)
		local now = os.clock()
		local myPos = getSelf()
		Molly.fresh = fresh
		if fresh then
			Molly.pass = (Molly.pass or 0) + 1
		end

		Molly.guard("autoblock", AutoBlock.step, now, myPos)
		Molly.guard("predict", Predict.step, now, myPos)
		Molly.guard("side", SideDash.step, now, myPos)
		Molly.guard("consec", Consec.step, now, myPos)
		Molly.guard("shove", Shove.step, now, myPos)
		Molly.guard("block", Block.update, now)
		if fresh then
			Molly.guard("spoof", Spoof.step)
			Molly.guard("tap", Tap.step)
		end
	end

	-- The pass before physics reads the animations and markers (and so sees a swing a frame sooner); the pass after it
	-- only judges what is already followed.
	connect(runService.PreSimulation, function()
		frameStep(true)
	end)
	connect(runService.Heartbeat, function()
		frameStep(false)
	end)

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
