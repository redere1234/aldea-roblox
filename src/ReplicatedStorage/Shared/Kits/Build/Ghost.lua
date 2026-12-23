local Models = require(script.Parent.Models)

local BOX_TRANSPARENCY = 0.55
local BOX_OVER_MODEL = 0.82
local MODEL_SEE = 0.45

local PAD_TRANSPARENCY = 0.4
local RIM_TRANSPARENCY = 0.12

local Ghost = {}
local box = nil
local pad = nil
local rim = nil
local model = nil
local modelId = nil
local modelKey = nil

local function publish(player, target)
	player:SetAttribute("BuildAllowed", target ~= nil and target.reason == nil)
	player:SetAttribute("BuildReason", target and target.reason)
	player:SetAttribute("BuildSpot", target and target.spot)
end

local function seeThrough(copy)
	local parts = copy:GetDescendants()
	table.insert(parts, copy)
	for _, part in parts do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Transparency = MODEL_SEE + (1 - MODEL_SEE) * part.Transparency
		elseif part:IsA("ProximityPrompt") or part:IsA("LuaSourceContainer") then
			part:Destroy()
		end
	end
end

local function modelFor(id)
	if id == modelId then
		return model
	end
	if model then
		model:Destroy()
	end
	modelId, modelKey = id, nil
	local template = id and Models.templateOf(id)
	model = template and template:Clone()
	if model then
		model.Name = "Look"
		seeThrough(model)
		model.Parent = box
	end
	return model
end

local function showModel(target)
	local request = target and target.request
	local shown = modelFor(request and request.id)
	box.Transparency = if not target then 1 elseif shown then BOX_OVER_MODEL else BOX_TRANSPARENCY
	if pad then
		pad.Transparency = if target then PAD_TRANSPARENCY else 1
		rim.Transparency = if target then RIM_TRANSPARENCY else 1
	end
	if shown and target.key ~= modelKey then
		modelKey = target.key
		Models.standAt(shown, target.base, request.turn)
	end
end

local function makePad(part)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

function Ghost.show(player, look, target)
	if not box then
		box = Instance.new("Part")
		box.Name = "BuildGhost"
		box.Anchored = true
		box.CanCollide = false
		box.CanQuery = false
		box.CanTouch = false
		box.Parent = workspace
		pad = Instance.new("Part")
		pad.Name = "BuildPad"
		makePad(pad)
		pad.Transparency = PAD_TRANSPARENCY
		pad.Parent = box
		rim = Instance.new("Part")
		rim.Name = "BuildRim"
		makePad(rim)
		rim.Transparency = RIM_TRANSPARENCY
		rim.Parent = box
	end
	publish(player, target)
	if target then
		local color = if target.reason then look.warn else look.good
		local spot = target.spot
		box.Size = target.size
		box.CFrame = target.box
		box.Color = color
		pad.Color = color
		rim.Color = color
		pad.Size = Vector3.new(target.size.X, 0.25, target.size.Z)
		pad.CFrame = CFrame.new(spot + Vector3.new(0, 0.2, 0))
		rim.Size = Vector3.new(target.size.X + 0.8, 0.15, target.size.Z + 0.8)
		rim.CFrame = CFrame.new(spot + Vector3.new(0, 0.16, 0))
	end
	showModel(target)
end

function Ghost.clear(player)
	if box then
		box:Destroy()
		box, pad, rim, model, modelId, modelKey = nil, nil, nil, nil, nil, nil
		publish(player, nil)
	end
end

return Ghost
