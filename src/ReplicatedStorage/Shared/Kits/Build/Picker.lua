local Config = require(script.Parent.Config)
local Grid = require(script.Parent.Grid)
local Look = require(script.Parent.Look)

local SLOT_SIZE = Vector2.new(96, 40)
local GAP = 4
local PAD = 4
local EDGE = 8
local TEXT_SIZE = 15

local Picker = {}

local function slotText(id)
	local price = Config.Things[id] and Config.Things[id].price or 0
	return if price > 0 then `{id}\n{price}` else id
end

local function newButton(name, text, look, parent)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Text = text
	button.TextSize = TEXT_SIZE
	button.TextWrapped = true
	button.AutoButtonColor = true
	button.BorderSizePixel = 0
	button.Size = UDim2.fromOffset(SLOT_SIZE.X, SLOT_SIZE.Y)
	button.BackgroundColor3 = look.track
	Look.words(button, look, look.text)
	Look.card(button, look, false)
	button.Parent = parent
	return button
end

local function addSlots(events, gui, look)
	local choices = Grid.order()
	for _, tool in Grid.TOOLS do
		table.insert(choices, tool)
	end
	local slots = Instance.new("Frame")
	slots.Name = "Slots"
	slots.AnchorPoint = Vector2.new(1, 0.5)
	slots.Position = UDim2.new(1, -EDGE, 0.5, 0)
	slots.Size = UDim2.fromOffset(SLOT_SIZE.X + 2 * PAD, (SLOT_SIZE.Y + GAP) * #choices - GAP + 2 * PAD)
	slots.BackgroundColor3 = look.panel
	slots.BackgroundTransparency = look.panelTransparency
	slots.BorderSizePixel = 0
	Look.card(slots, look, true)
	local padding = Instance.new("UIPadding")
	for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
		padding[side] = UDim.new(0, PAD)
	end
	padding.Parent = slots
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = slots
	slots.Parent = gui
	for index, choice in choices do
		local slot = newButton(choice, slotText(choice), look, slots)
		slot.LayoutOrder = index
		slot.Activated:Connect(function()
			events.BuildChoose:FireServer(choice)
		end)
	end
	return slots
end

local function paint(button, look, lit)
	button.BackgroundColor3 = if lit then look.accent else look.track
	button.TextColor3 = if lit then look.panel else look.text
end

function Picker.build(player, events, look)
	local gui = Instance.new("ScreenGui")
	gui.Name = "BuildPicker"
	gui.ResetOnSpawn = false
	local slots = addSlots(events, gui, look)
	local toggle = newButton("Toggle", "Build", look, gui)
	toggle.AnchorPoint = Vector2.new(1, 1)
	toggle.Position = UDim2.new(1, -EDGE - PAD, 0.5, -slots.Size.Y.Offset / 2 - GAP)
	paint(toggle, look, true)
	toggle.Activated:Connect(function()
		events.BuildToggle:FireServer()
	end)
	local function show()
		local building = player:GetAttribute("Building") == true
		slots.Visible = building
		toggle.Text = if building then "Done" else "Build"
		for _, slot in slots:GetChildren() do
			if slot:IsA("TextButton") then
				paint(slot, look, slot.Name == player:GetAttribute("BuildChoice"))
			end
		end
	end
	player:GetAttributeChangedSignal("Building"):Connect(show)
	player:GetAttributeChangedSignal("BuildChoice"):Connect(show)
	show()
	gui.Parent = player:WaitForChild("PlayerGui")
end

return Picker
