-- Sky camera: no physical body. Pan with WASD/arrows (Shift = faster),
-- right/middle/left-drag or one finger; rotate with Q/E or the on-screen
-- buttons; tilt with PageUp/PageDown; zoom with the wheel, +/-, pinch or the
-- buttons. Gamepad: left stick pans, right stick turns and tilts, triggers zoom,
-- R3 recentres. Home key recentres too.
-- Supersedes the older SkyView camera by disabling that LocalScript.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local input = game:GetService("UserInputService")
local player = Players.LocalPlayer

-- Disable the old camera without blocking startup if it doesn't exist.
task.spawn(function()
	local playerScripts = player:WaitForChild("PlayerScripts")
	local features = playerScripts:WaitForChild("Features", 5)
	local oldCamera = features and features:WaitForChild("SkyView", 5)
	if oldCamera and oldCamera:IsA("LocalScript") then
		oldCamera.Enabled = false
	end
end)

local camp = workspace:WaitForChild("Gameplay"):WaitForChild("GP_Camp")
local center = camp.Position

local MIN_DISTANCE, MAX_DISTANCE = 14, 240
local MIN_PITCH, MAX_PITCH = math.rad(-78), math.rad(-18)
local HOME_PITCH, HOME_DISTANCE = math.rad(-56), 112
local PAN_LIMIT = 195
local DRAG_THRESHOLD = 6 -- pixels a left-drag must move before it pans (clicks stay clicks)
local STICK_DEADZONE = 0.15

local focus, targetFocus = center, center
local yaw, targetYaw = 0, 0
local pitch, targetPitch = HOME_PITCH, HOME_PITCH
local distance, targetDistance = HOME_DISTANCE, HOME_DISTANCE
local rightHeld, middleHeld = false, false
local leftDown, leftDragging, leftTravel = false, false, 0
local touches = {}
local touchCentre, touchSpan = nil, nil
local heldButtons = {} -- button -> {input, zoom, rotate}
local heldKeys = {}
local stickL, stickR = Vector2.zero, Vector2.zero
local triggerL, triggerR = 0, 0

local function typing()
	return input:GetFocusedTextBox() ~= nil
end

local function down(key)
	if typing() then return 0 end -- chatting must not move the camera
	local code = Enum.KeyCode[key]
	return (heldKeys[code] or input:IsKeyDown(code)) and 1 or 0
end

local function clampFocus(point)
	return Vector3.new(
		math.clamp(point.X, center.X - PAN_LIMIT, center.X + PAN_LIMIT),
		center.Y,
		math.clamp(point.Z, center.Z - PAN_LIMIT, center.Z + PAN_LIMIT)
	)
end

-- No minimum step: tiny per-frame changes (high FPS, slow pinch) must still count.
local function setTargetDistance(newDistance)
	targetDistance = math.clamp(newDistance, MIN_DISTANCE, MAX_DISTANCE)
end

local function recentre()
	targetFocus = center
	targetYaw, targetPitch, targetDistance = 0, HOME_PITCH, HOME_DISTANCE
end

local function panBy(dx, dy)
	local camera = workspace.CurrentCamera
	if not camera then return end
	local right = camera.CFrame.RightVector
	local look = camera.CFrame.LookVector
	local forward = Vector3.new(look.X, 0, look.Z)
	if forward.Magnitude > 0.01 then
		-- Scale with distance and screen height so a drag feels the same
		-- on a phone and on a big monitor.
		local viewport = camera.ViewportSize.Y > 0 and camera.ViewportSize.Y or 720
		local scale = math.max(distance, 40) * 1.15 / viewport
		targetFocus = clampFocus(targetFocus + (-right * dx + forward.Unit * dy) * scale)
	end
end

-- ---------- On-screen buttons ----------
local playerGui = player:WaitForChild("PlayerGui")
local controls = Instance.new("ScreenGui")
controls.Name = "CameraControls"
controls.DisplayOrder = 8
controls.ResetOnSpawn = false
controls.IgnoreGuiInset = true
controls.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
controls.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
controls.Parent = playerGui
local NAVY, WHITE, PRESSED = Color3.fromRGB(42, 43, 49), Color3.fromRGB(255, 255, 255), Color3.fromRGB(204, 228, 255)
local buttonFont = Font.new("rbxasset://fonts/families/FredokaOne.json")

local function holdTotals()
	local zoom, rotate = 0, 0
	for _, hold in heldButtons do
		zoom += hold.zoom
		rotate += hold.rotate
	end
	return math.clamp(zoom, -1, 1), math.clamp(rotate, -1, 1)
end

local function release(button)
	if heldButtons[button] then
		heldButtons[button] = nil
		button.BackgroundColor3 = WHITE
	end
end

local function cameraButton(index, label, onStep, zoom, rotate)
	local button = Instance.new("TextButton")
	button.Name = "Camera" .. index
	button.AnchorPoint = Vector2.new(0, 1)
	button.Position = UDim2.new(0, 16 + (index - 1) * 62, 1, -16)
	button.Size = UDim2.fromOffset(56, 56)
	button.BackgroundColor3 = WHITE
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Text = label
	button.FontFace = buttonFont
	button.TextColor3 = NAVY
	button.TextSize = 32
	button.ZIndex = 2
	button.Parent = controls
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = NAVY
	stroke.Thickness = 4
	stroke.Parent = button
	button.InputBegan:Connect(function(object)
		local kind = object.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
			return
		end
		onStep()
		button.BackgroundColor3 = PRESSED
		heldButtons[button] = {input = object, zoom = zoom, rotate = rotate}
	end)
	-- Only the press that started the hold ends it (hover-leave doesn't).
	button.InputEnded:Connect(function(object)
		local hold = heldButtons[button]
		if hold and hold.input == object then
			release(button)
		end
	end)
end
cameraButton(1, "-", function() setTargetDistance(targetDistance * 1.15) end, -1, 0)
cameraButton(2, "+", function() setTargetDistance(targetDistance / 1.15) end, 1, 0)
cameraButton(3, "<", function() targetYaw += 0.22 end, 0, 1)
cameraButton(4, ">", function() targetYaw -= 0.22 end, 0, -1)

-- ---------- Touch ----------
local function touchState()
	local count = #touches
	if count == 0 then return 0, 0, 0, 0 end
	local cx, cy = 0, 0
	for _, item in touches do
		cx += item.x
		cy += item.y
	end
	cx /= count
	cy /= count
	local span = 0
	if count >= 2 then
		local a, b = touches[1], touches[2]
		span = math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
	end
	return count, cx, cy, span
end

-- ---------- Input ----------
input.InputBegan:Connect(function(event, processed)
	if event.KeyCode ~= Enum.KeyCode.Unknown and not typing() then
		heldKeys[event.KeyCode] = true
		if event.KeyCode == Enum.KeyCode.ButtonR3 then recentre() end
	end
	local kind = event.UserInputType
	if kind == Enum.UserInputType.MouseButton2 then
		rightHeld = not processed
	elseif kind == Enum.UserInputType.MouseButton3 then
		middleHeld = not processed
	elseif kind == Enum.UserInputType.MouseButton1 then
		if not processed and player:GetAttribute("Building") ~= true then
			leftDown, leftDragging, leftTravel = true, false, 0
		end
	elseif kind == Enum.UserInputType.Touch then
		if not processed then
			table.insert(touches, {input = event, x = event.Position.X, y = event.Position.Y})
			touchCentre, touchSpan = nil, nil
		end
	end
end)

input.InputEnded:Connect(function(event)
	heldKeys[event.KeyCode] = nil
	local kind = event.UserInputType
	if kind == Enum.UserInputType.MouseButton2 then
		rightHeld = false
	elseif kind == Enum.UserInputType.MouseButton3 then
		middleHeld = false
	elseif kind == Enum.UserInputType.MouseButton1 then
		leftDown, leftDragging = false, false
	elseif kind == Enum.UserInputType.Touch then
		for i = #touches, 1, -1 do
			if touches[i].input == event then table.remove(touches, i) end
		end
		touchCentre, touchSpan = nil, nil
	end
	-- A finger or click released off the button still ends that button's hold.
	for button, hold in heldButtons do
		if hold.input == event then release(button) end
	end
end)

local function releaseAll()
	rightHeld, middleHeld, leftDown, leftDragging = false, false, false, false
	table.clear(heldKeys)
	for button in heldButtons do button.BackgroundColor3 = WHITE end
	table.clear(heldButtons)
	table.clear(touches)
	touchCentre, touchSpan = nil, nil
	stickL, stickR, triggerL, triggerR = Vector2.zero, Vector2.zero, 0, 0
end
input.WindowFocusReleased:Connect(releaseAll)
input.TextBoxFocused:Connect(function() table.clear(heldKeys) end)

input.InputChanged:Connect(function(event, processed)
	local kind = event.UserInputType
	if kind == Enum.UserInputType.MouseWheel then
		if processed then return end -- scrolling a GUI list must not zoom
		-- Position.Z is the wheel step: positive (wheel up) zooms in.
		local delta = event.Position.Z
		if delta == 0 and event.Delta then delta = event.Delta.Z end
		if delta ~= 0 then
			setTargetDistance(targetDistance * (0.88 ^ delta))
		end
	elseif kind == Enum.UserInputType.MouseMovement then
		local delta = event.Delta
		if leftDown and not leftDragging then
			leftTravel += delta.Magnitude
			leftDragging = leftTravel >= DRAG_THRESHOLD
		end
		if rightHeld or middleHeld or leftDragging then
			panBy(delta.X, delta.Y)
		end
	elseif kind == Enum.UserInputType.Touch then
		local item
		for _, touch in touches do
			if touch.input == event then item = touch break end
		end
		if not item then return end
		item.x, item.y = event.Position.X, event.Position.Y
		local count, cx, cy, span = touchState()
		if count == 0 then return end
		if touchCentre then
			local dx, dy = cx - touchCentre.x, cy - touchCentre.y
			if count >= 2 then
				if touchSpan and touchSpan > 12 and span > 12 then
					-- Fingers apart zooms in, together zooms out.
					setTargetDistance(targetDistance * (touchSpan / span))
				end
				panBy(dx, dy)
			elseif player:GetAttribute("Building") ~= true then
				panBy(dx, dy)
			end
		end
		touchCentre = {x = cx, y = cy}
		touchSpan = span
	elseif event.KeyCode == Enum.KeyCode.Thumbstick1 then
		stickL = Vector2.new(event.Position.X, event.Position.Y)
	elseif event.KeyCode == Enum.KeyCode.Thumbstick2 then
		stickR = Vector2.new(event.Position.X, event.Position.Y)
	elseif event.KeyCode == Enum.KeyCode.ButtonL2 then
		triggerL = event.Position.Z
	elseif event.KeyCode == Enum.KeyCode.ButtonR2 then
		triggerR = event.Position.Z
	end
end)

local function dead(v)
	return if v.Magnitude < STICK_DEADZONE then Vector2.zero else v
end

-- ---------- Update ----------
local published = {}
local publishedCamera = nil
local function publish(camera, key, value)
	-- A new CurrentCamera starts with no attributes: publish everything to it again.
	if camera ~= publishedCamera then
		publishedCamera = camera
		table.clear(published)
	end
	if published[key] ~= value then
		published[key] = value
		camera:SetAttribute(key, value)
	end
end

local function update(dt)
	local camera = workspace.CurrentCamera
	if not camera then return end
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	if dt > 0 then
		dt = math.min(dt, 0.05)
		local holdZoom, holdRotate = holdTotals()
		local ls, rs = dead(stickL), dead(stickR)
		local zoomIn = down("Equals") + down("KeypadPlus") - down("Minus") - down("KeypadMinus")
			+ holdZoom + triggerR - triggerL
		if zoomIn ~= 0 then
			-- Multiplicative: zoom feels the same up close and far away.
			setTargetDistance(targetDistance * math.exp(-zoomIn * dt * 1.3))
		end
		targetYaw += (down("Q") - down("E") + holdRotate - rs.X) * dt * 1.8
		targetPitch = math.clamp(
			targetPitch + (down("PageUp") - down("PageDown") + rs.Y) * dt * 0.8,
			MIN_PITCH, MAX_PITCH
		)
		local motion = Vector3.new(
			down("D") + down("Right") - down("A") - down("Left") + ls.X,
			0,
			down("S") + down("Down") - down("W") - down("Up") - ls.Y
		)
		if motion.Magnitude > 0 then
			if motion.Magnitude > 1 then motion = motion.Unit end
			local boost = (down("LeftShift") + down("RightShift") > 0) and 2 or 1
			targetFocus = clampFocus(targetFocus
				+ CFrame.Angles(0, targetYaw, 0):VectorToWorldSpace(motion) * dt * math.max(distance, 36) * 0.85 * boost)
		end
		if down("Home") > 0 then
			recentre()
		end
		-- Glide toward the targets instead of snapping.
		local blend = 1 - math.exp(-14 * dt)
		focus = focus:Lerp(targetFocus, blend)
		yaw += (targetYaw - yaw) * blend
		pitch += (targetPitch - pitch) * blend
		distance += (targetDistance - distance) * blend
	end
	publish(camera, "PanDistance", (focus - center).Magnitude)
	publish(camera, "Yaw", yaw)
	publish(camera, "Pitch", pitch)
	publish(camera, "ZoomDistance", distance)
	publish(camera, "TargetZoomDistance", targetDistance)
	camera.Focus = CFrame.new(focus)
	camera.CFrame = camera.Focus * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.new(0, 0, distance)
end

-- Run right after Roblox's own camera step, before the frame is drawn:
-- no one-frame lag and nothing overrides it.
RunService:BindToRenderStep("SkyCamera", Enum.RenderPriority.Camera.Value + 1, update)
update(0)