-- Molly: the menu. Features plug into the empty pages.

if not shared then
	return warn("No shared, no script.")
end

if shared.Molly then
	pcall(shared.Molly.detach)
end

local Molly = { connections = {}, pages = {}, tabs = {} }

-- Constants.
local WINDOW = Vector2.new(700, 446)
local TIMER_SECONDS = 8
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

-- State.
local settings = { keyOne = "B", keyTwo = "P", indicators = true, moveTimer = true, animated = false }
local capture = nil
local dragMode = false
local timerEnd = 0

local function connect(signal, callback)
	local connection = signal:Connect(callback)
	table.insert(Molly.connections, connection)
	return connection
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
	end)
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
			elseif code.Name ~= settings[other] then
				settings[key] = code.Name
			end

			box.Text = settings[key]
		end
	end)
	outline(box)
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
	label(status, "no features yet", 25, 16, 90, 11, 8, COLORS.dim)

	for name, page in pairs(pages) do
		if name ~= "Misc" then
			local empty = card(page, name, 10, 18, 268, 70)
			label(empty, "Nothing here yet", 13, 34, 200, 18, 11)
		end
	end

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
		end
	end)

	Molly.select("Misc")
end

local ok, message = xpcall(build, debug.traceback)
if not ok then
	warn("Molly failed to start: " .. tostring(message))
	Molly.detach()
else
	shared.Molly = Molly
end
