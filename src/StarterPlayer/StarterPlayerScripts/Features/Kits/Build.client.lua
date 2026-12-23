local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Kits.Build.Config)
local Grid = require(ReplicatedStorage.Shared.Kits.Build.Grid)
local Rules = require(ReplicatedStorage.Shared.Kits.Build.Rules)
local Picker = require(ReplicatedStorage.Shared.Kits.Build.Picker)
local Look = require(ReplicatedStorage.Shared.Kits.Build.Look)
local Ghost = require(ReplicatedStorage.Shared.Kits.Build.Ghost)
local Body = require(ReplicatedStorage.Shared.Kits.Build.Body)
local Settle = require(ReplicatedStorage.Shared.Kits.Build.Settle)
local View = require(ReplicatedStorage.Shared.Kits.Build.View)
local events = ReplicatedStorage:WaitForChild("GameEvents")
local player = Players.LocalPlayer
local look = Look.read()

local RAY_LENGTH = 1000
local BUILD_KEY = Enum.KeyCode[Config.Keys.build]
local TURN_KEY = Enum.KeyCode[Config.Keys.turn]

local turn = 0
local held = nil
local lastTap = nil
local lastHit = nil
local rotateEvent = Instance.new("BindableEvent")
rotateEvent.Name = "BuildRotate"
rotateEvent.Parent = player:WaitForChild("PlayerGui")

local function hitUnder(screenPoint, fromViewport)
	local camera = workspace.CurrentCamera
	local ray = if fromViewport then camera:ViewportPointToRay(screenPoint.X, screenPoint.Y) else camera:ScreenPointToRay(screenPoint.X, screenPoint.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = {}
	for _, thing in { player.Character, held } do
		table.insert(skip, thing)
	end
	params.FilterDescendantsInstances = skip
	return workspace:Raycast(ray.Origin, ray.Direction * RAY_LENGTH, params)
end

local function requestAt(hit, id)
	local onThing = Grid.thingOf(hit.Instance)
	if Config.Mode == "blocks" then
		local point = if onThing then hit.Position + hit.Normal * (Config.Cell / 2) else hit.Position
		local area = Grid.areaAt(point, player.Name)
		if not area then
			return nil
		end
		local x, z = Grid.cellAt(area, point, 1, 1)
		local k = if onThing then math.floor(area.cframe:PointToObjectSpace(point).Y / Config.Cell) else 0
		return { id = id, area = area, x = x, z = z, k = k, turn = turn }
	end
	local w, d = Grid.cellsOf(id, turn)
	local point = if onThing and not Config.Things[id].stack then onThing:GetAttribute("Spot") else hit.Position
	if Config.Where == "anywhere" then
		local nearY = if onThing then onThing:GetAttribute("Spot").Y else hit.Position.Y
		local x, z = Grid.cellAt(Grid.ground(nearY), point, w, d)
		local area = Grid.groundAt(x, z, w, d, nearY, nil)
		return area and { id = id, area = area, x = x, z = z, k = area.cframe.Y, turn = turn }
	end
	local area = Grid.areaAt(point, player.Name)
	if not area then
		return nil
	end
	local x, z = Grid.cellAt(area, point, w, d)
	return { id = id, area = area, x = x, z = z, k = 0, turn = turn }
end

local function judgePlace(request)
	local spot, reason = Grid.spotFor(request, held)
	if not spot then
		return nil, reason
	end
	if not held and not Rules.isSiteFree(player, request.id) then
		return nil, "busy"
	end
	reason = Rules.placeProblem(request.id, request.turn, spot.Position, held)
	if reason then
		return nil, reason
	end
	if not Rules.isInReach(player, spot.Position) then
		return nil, "far"
	end
	if not held and not Rules.isUnderLimit(player, request.id) then
		return nil, "limit"
	end
	if not held and not Rules.canAfford(player, request.id) then
		return nil, "price"
	end
	return spot, nil
end

local function judgeThing(thing)
	if not thing or thing:GetAttribute("BuiltBy") ~= player.Name then
		return "owner"
	end
	if Grid.isHoldingUp(thing) then
		return "under"
	end
	return if Rules.isInReach(player, thing:GetAttribute("Spot")) then nil else "far"
end

local function boxOf(thing)
	if thing:IsA("BasePart") then
		return thing.CFrame, thing.Size
	end
	return thing:GetBoundingBox()
end

local function targetOf(hit)
	local choice = player:GetAttribute("BuildChoice")
	if held and not held:IsDescendantOf(workspace) then
		held = nil
	end
	if not hit or not choice then
		return nil
	end
	if choice == "Remove" or (choice == "Move" and not held) then
		local thing = Grid.thingOf(hit.Instance) or Grid.thingAbove(hit.Position)
		if not thing then
			return nil
		end
		local box, size = boxOf(thing)
		return { thing = thing, key = thing, box = box, size = size, spot = thing:GetAttribute("Spot"), reason = judgeThing(thing) }
	end
	local request = requestAt(hit, held and held:GetAttribute("BuildThing") or choice)
	if not request then
		return nil
	end
	local spot, reason = judgePlace(request)
	local w, d = Grid.cellsOf(request.id, turn)
	local height = Grid.heightOf(request.id)
	local base = spot or Grid.spotOf(request.area, request.x, request.z, w, d, 0)
	local part = request.area.part
	return {
		request = request, reason = reason, base = base, box = base * CFrame.new(0, height / 2, 0), spot = base.Position,
		size = Vector3.new(w * Config.Cell, height, d * Config.Cell),
		key = `{if part then part:GetFullName() else ""} {request.x} {request.z} {request.k} {turn}`,
	}
end

local function refreshGhost()
	if player:GetAttribute("Building") and lastHit then
		Ghost.show(player, look, targetOf(lastHit))
	end
end
rotateEvent.Event:Connect(function()
	if not player:GetAttribute("Building") then
		return
	end
	turn = (turn + 1) % 4
	refreshGhost()
end)

local function act(target)
	if target.reason then
		return
	end
	local choice = player:GetAttribute("BuildChoice")
	if choice == "Remove" then
		Body.play(player.Character, "Remove")
		events:WaitForChild("BuildRemove"):FireServer(target.thing)
	elseif choice == "Move" and not held then
		Body.play(player.Character, "Remove")
		held = target.thing
		turn = held:GetAttribute("Turn") or 0
	else
		Body.play(player.Character, "Place")
		local request = target.request
		local part = request.area.part
		if held then
			events:WaitForChild("BuildMove"):FireServer(held, part, request.x, request.z, request.k, request.turn)
			held = nil
		else
			events:WaitForChild("BuildPlace"):FireServer(request.id, part, request.x, request.z, request.k, request.turn)
		end
	end
	lastTap = nil
end

local function onInput(input, processed)
	if processed or not player:GetAttribute("Building") then
		return
	end
	if input.KeyCode == TURN_KEY then
		turn = (turn + 1) % 4
		refreshGhost()
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		lastHit = hitUnder(input.Position, false)
		local target = targetOf(lastHit)
		if target then
			act(target)
		end
	elseif input.UserInputType == Enum.UserInputType.Touch then
		lastHit = hitUnder(input.Position, false)
		local target = targetOf(lastHit)
		Ghost.show(player, look, target)
		if target and lastTap == target.key then
			act(target)
		else
			lastTap = target and target.key
		end
	end
end

local function reset()
	held, lastTap, lastHit = nil, nil, nil
	if not player:GetAttribute("Building") then
		Ghost.clear(player)
	end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == BUILD_KEY then
		events:WaitForChild("BuildToggle"):FireServer()
		return
	end
	onInput(input, processed)
end)
RunService.RenderStepped:Connect(function()
	if player:GetAttribute("Building") and not UserInputService.TouchEnabled then
		Ghost.show(player, look, targetOf(hitUnder(UserInputService:GetMouseLocation(), true)))
	end
end)
player:GetAttributeChangedSignal("Building"):Connect(reset)
player:GetAttributeChangedSignal("BuildChoice"):Connect(reset)

local function placedBy(who, thing, byHand)
	if who ~= player and byHand ~= false then
		Body.play(who and who.Character, "Place")
	end
	if Config.Effects ~= false and byHand ~= false then
		Settle.play(thing)
	end
end

Body.start()
events:WaitForChild("BuildPlaced").OnClientEvent:Connect(function(who, thing, _, byHand)
	placedBy(who, thing, byHand)
end)
events:WaitForChild("BuildMoved").OnClientEvent:Connect(function(who, thing)
	placedBy(who, thing, true)
end)
events:WaitForChild("BuildRemoved").OnClientEvent:Connect(function(who)
	if who ~= player then
		Body.play(who and who.Character, "Remove")
	end
end)
if Config.Picker then
	Picker.build(player, events, look)
end
View.start(player, events)
