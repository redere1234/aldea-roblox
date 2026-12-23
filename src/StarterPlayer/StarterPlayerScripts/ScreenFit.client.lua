local Players = game:GetService("Players")

local DESIGN_WIDTH, DESIGN_HEIGHT = 1280, 720
local SMALLEST = 0.7
local FIT_NAME = "ScreenFit"
local ROBLOX_SCREENS = { TouchGui = true, ContextActionGui = true, ProximityPrompts = true, Chat = true, BubbleChat = true, Freecam = true }

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local fitted = {}

local function fitScale()
	local camera = workspace.CurrentCamera
	if not camera then
		return 1
	end
	local view = camera.ViewportSize
	return math.clamp(math.min(view.X / DESIGN_WIDTH, view.Y / DESIGN_HEIGHT), SMALLEST, 1)
end

local function scalesItself(inst)
	return inst:IsA("UIScale") and inst.Name ~= FIT_NAME and not inst.Parent:IsA("GuiButton")
end

local function release(gui)
	local held = fitted[gui]
	if not held then
		return
	end
	fitted[gui] = nil
	held.added:Disconnect()
	held.childAdded:Disconnect()
	held.childRemoved:Disconnect()
	for _, moved in held.moved do
		moved:Disconnect()
	end
	held.fit:Destroy()
end

local function atPixelPoint(child)
	local at, anchor = child.Position, child.AnchorPoint
	return at.X.Scale == 0
		and at.Y.Scale == 0
		and (at.X.Offset ~= 0 or at.Y.Offset ~= 0)
		and (anchor.X ~= 0 or anchor.Y ~= 0)
end

local function watchChild(gui, held, child)
	if not child:IsA("GuiObject") then
		return
	end
	local pinned = atPixelPoint(child)
	held.moved[child] = child:GetPropertyChangedSignal("Position"):Connect(function()
		local still = atPixelPoint(child)
		if pinned and still then
			release(gui)
		end
		pinned = still
	end)
end

local function fitScreen(gui)
	if not gui:IsA("ScreenGui") or ROBLOX_SCREENS[gui.Name] or fitted[gui] then
		return
	end
	for _, inst in gui:GetDescendants() do
		if scalesItself(inst) then
			return
		end
	end
	local fit = Instance.new("UIScale")
	fit.Name = FIT_NAME
	fit.Scale = fitScale()
	local held = { fit = fit, moved = {} }
	held.added = gui.DescendantAdded:Connect(function(inst)
		if scalesItself(inst) then
			release(gui)
		end
	end)
	held.childAdded = gui.ChildAdded:Connect(function(child)
		watchChild(gui, held, child)
	end)
	held.childRemoved = gui.ChildRemoved:Connect(function(child)
		local moved = held.moved[child]
		if moved then
			held.moved[child] = nil
			moved:Disconnect()
		end
	end)
	fitted[gui] = held
	for _, child in gui:GetChildren() do
		watchChild(gui, held, child)
	end
	fit.Parent = gui
end

local function refit()
	local scale = fitScale()
	for _, held in fitted do
		held.fit.Scale = scale
	end
end

local viewportChanged = nil
local function followCamera()
	if viewportChanged then
		viewportChanged:Disconnect()
		viewportChanged = nil
	end
	local camera = workspace.CurrentCamera
	if camera then
		viewportChanged = camera:GetPropertyChangedSignal("ViewportSize"):Connect(refit)
	end
	refit()
end

workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(followCamera)
followCamera()
playerGui.ChildAdded:Connect(fitScreen)
playerGui.ChildRemoved:Connect(release)
for _, child in playerGui:GetChildren() do
	fitScreen(child)
end
