local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(script.Parent.Config)

local QUARTER = math.pi / 2

local Models = {}
local sizes = {}

function Models.nameOf(id)
	return Config.Things[id].template or id
end

function Models.templateOf(id)
	local name = Models.nameOf(id)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local shown = assets and assets:FindFirstChild("Models")
	local kept = ServerStorage:FindFirstChild("Models")
	return (shown and shown:FindFirstChild(name)) or (kept and kept:FindFirstChild(name))
end

function Models.boxOf(thing)
	if thing:IsA("BasePart") then
		return thing.CFrame, thing.Size
	end
	return thing:GetBoundingBox()
end

function Models.sizeOf(id)
	if sizes[id] then
		return sizes[id]
	end
	local template = Models.templateOf(id)
	local size = Config.Things[id].size
	if template then
		local _, box = Models.boxOf(template)
		size = box
	end
	sizes[id] = size
	return size
end

function Models.turned(spot, turn)
	return spot * CFrame.Angles(0, turn * QUARTER, 0)
end

function Models.standAt(body, spot, turn)
	body:PivotTo(Models.turned(spot, turn))
	local box, size = Models.boxOf(body)
	local foot = (box * CFrame.new(0, -size.Y / 2, 0)).Position
	body:PivotTo(body:GetPivot() + (spot.Position - foot))
end

return Models
