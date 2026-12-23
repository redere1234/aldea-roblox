local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Kits.Build.Config)
local Grid = require(ReplicatedStorage.Shared.Kits.Build.Grid)
local Areas = require(script.Parent.Areas)

local FAR_CELLS = 1e6

local Request = {}

local function isWhole(value)
	return type(value) == "number" and value % 1 == 0 and math.abs(value) < FAR_CELLS
end

local function isNumber(value)
	return type(value) == "number" and value == value and math.abs(value) < FAR_CELLS
end

function Request.read(player, id, part, x, z, k, turn)
	if type(id) ~= "string" or not Config.Things[id] then
		return nil, "unknown"
	end
	if not (isWhole(x) and isWhole(z) and isWhole(turn) and turn >= 0 and turn <= 3) then
		return nil, "unknown"
	end
	local request = { id = id, x = x, z = z, k = 0, turn = turn }
	if Config.Where == "anywhere" then
		if not isNumber(k) then
			return nil, "unknown"
		end
		local w, d = Grid.cellsOf(id, turn)
		request.area = Grid.groundAt(x, z, w, d, k, nil)
		request.areaKey = ""
		if not request.area then
			return nil, "outside"
		end
		return request
	end
	request.area = Areas.forPlayer(player, part)
	if not request.area then
		return nil, "area"
	end
	request.areaKey = Areas.keyOf(request.area)
	if Config.Mode == "blocks" then
		if not (isWhole(k) and k >= 0) then
			return nil, "unknown"
		end
		request.k = k
	end
	return request
end

return Request
