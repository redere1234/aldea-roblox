local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Config = require(script.Parent.Config)
local Models = require(script.Parent.Models)

local MARGIN = 0.05
local COLUMN = 400
local AREA_BELOW = 2
local FLOOR_REACH = 3

local Grid = {
	FOLDER = "Built",
	TAG = "Built",
	AREA_TAG = "BuildArea",
	TOOLS = { "Move", "Remove" },
}

function Grid.order()
	local ids = {}
	for id in Config.Things do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		local pa, pb = Config.Things[a].price or 0, Config.Things[b].price or 0
		return if pa == pb then a < b else pa < pb
	end)
	return ids
end

function Grid.folder()
	return workspace:FindFirstChild(Grid.FOLDER)
end

local function topOf(part)
	return part.CFrame * CFrame.new(0, part.Size.Y / 2, 0)
end

local function floorOfPlot(plot)
	return if plot:IsA("BasePart") then plot else plot.PrimaryPart
end

function Grid.areaParts(playerName)
	local parts = {}
	if Config.Where == "areas" then
		for _, part in CollectionService:GetTagged(Grid.AREA_TAG) do
			if part:IsDescendantOf(workspace) then
				table.insert(parts, part)
			end
		end
	elseif Config.Where == "plot" then
		for _, plot in CollectionService:GetTagged("Plot") do
			if plot:GetAttribute("Owner") == playerName and plot:IsDescendantOf(workspace) then
				table.insert(parts, floorOfPlot(plot))
			end
		end
	end
	return parts
end

function Grid.area(part)
	return { part = part, cframe = topOf(part), width = part.Size.X, depth = part.Size.Z }
end

function Grid.ground(y)
	return { cframe = CFrame.new(0, y, 0) }
end

function Grid.areaAt(point, playerName)
	local best = nil
	for _, part in Grid.areaParts(playerName) do
		local area = Grid.area(part)
		local at = area.cframe:PointToObjectSpace(point)
		local isOver = math.abs(at.X) <= area.width / 2 and math.abs(at.Z) <= area.depth / 2 and at.Y >= -AREA_BELOW
		if isOver and (not best or area.cframe.Y > best.cframe.Y) then
			best = area
		end
	end
	return best
end

local function characters()
	local list = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	return list
end

function Grid.floorAt(point, ignore)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = characters()
	table.insert(skip, Grid.folder())
	for _, thing in ignore or {} do
		table.insert(skip, thing)
	end
	params.FilterDescendantsInstances = skip
	params.RespectCanCollide = true
	local hit = workspace:Raycast(point + Vector3.new(0, FLOOR_REACH, 0), Vector3.new(0, -2 * FLOOR_REACH, 0), params)
	return hit and hit.Position.Y
end

function Grid.heightOf(id)
	return Models.sizeOf(id).Y
end

function Grid.cellsOf(id, turn)
	local thing = Config.Things[id]
	local w, d
	if thing.footprint then
		w, d = thing.footprint[1], thing.footprint[2]
	else
		local size = Models.sizeOf(id)
		w = math.max(1, math.ceil(size.X / Config.Cell - MARGIN))
		d = math.max(1, math.ceil(size.Z / Config.Cell - MARGIN))
	end
	if turn % 2 == 1 then
		return d, w
	end
	return w, d
end

local function originOf(area)
	if area.width then
		return -area.width / 2, -area.depth / 2
	end
	return 0, 0
end

function Grid.cellAt(area, point, w, d)
	local at = area.cframe:PointToObjectSpace(point)
	local ox, oz = originOf(area)
	return math.floor((at.X - ox) / Config.Cell - w / 2 + 0.5), math.floor((at.Z - oz) / Config.Cell - d / 2 + 0.5)
end

function Grid.spotOf(area, x, z, w, d, level)
	local ox, oz = originOf(area)
	return area.cframe * CFrame.new(ox + (x + w / 2) * Config.Cell, level, oz + (z + d / 2) * Config.Cell)
end

function Grid.groundAt(x, z, w, d, nearY, ignore)
	local spot = Grid.spotOf(Grid.ground(nearY), x, z, w, d, 0)
	local y = Grid.floorAt(spot.Position, ignore)
	return y and Grid.ground(y)
end

local function isInside(area, x, z, w, d)
	if not area.width then
		return true
	end
	return x >= 0 and z >= 0 and (x + w) * Config.Cell <= area.width + MARGIN and (z + d) * Config.Cell <= area.depth + MARGIN
end

local function partsIn(cframe, size, onlyBuilt, ignore)
	local params = OverlapParams.new()
	if onlyBuilt then
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { Grid.folder() }
	else
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = characters()
		params.RespectCanCollide = true
	end
	local found = {}
	for _, part in workspace:GetPartBoundsInBox(cframe, size, params) do
		if not (ignore and (part == ignore or part:IsDescendantOf(ignore))) then
			table.insert(found, part)
		end
	end
	return found
end

local function topOfPart(part)
	local c, s = part.CFrame, part.Size
	return c.Position.Y + (math.abs(c.RightVector.Y) * s.X + math.abs(c.UpVector.Y) * s.Y + math.abs(c.LookVector.Y) * s.Z) / 2
end

local function boxOf(w, d, height)
	return Vector3.new(w * Config.Cell - 2 * MARGIN, height - 2 * MARGIN, d * Config.Cell - 2 * MARGIN)
end

local function restingLevel(area, x, z, w, d, ignore)
	local spot = Grid.spotOf(area, x, z, w, d, 0)
	local level = 0
	for _, part in partsIn(spot * CFrame.new(0, COLUMN / 2 + MARGIN, 0), boxOf(w, d, COLUMN), true, ignore) do
		level = math.max(level, topOfPart(part) - area.cframe.Y)
	end
	return level
end

local function hasNeighbour(spot, ignore)
	local middle = spot * CFrame.new(0, Config.Cell / 2, 0)
	local long, short = Config.Cell + 2 * MARGIN, Config.Cell - 2 * MARGIN
	for _, size in { Vector3.new(long, short, short), Vector3.new(short, long, short), Vector3.new(short, short, long) } do
		if #partsIn(middle, size, true, ignore) > 0 then
			return true
		end
	end
	return false
end

function Grid.spotFor(candidate, ignore)
	local id, area, x, z = candidate.id, candidate.area, candidate.x, candidate.z
	local w, d = Grid.cellsOf(id, candidate.turn)
	if not isInside(area, x, z, w, d) then
		return nil, "outside"
	end
	local level = 0
	if Config.Mode == "blocks" then
		level = candidate.k * Config.Cell
	elseif Config.Things[id].stack then
		level = restingLevel(area, x, z, w, d, ignore)
	end
	local spot = Grid.spotOf(area, x, z, w, d, level)
	local height = Grid.heightOf(id)
	if #partsIn(spot * CFrame.new(0, height / 2, 0), boxOf(w, d, height), false, ignore) > 0 then
		return nil, "blocked"
	end
	if Config.Mode == "blocks" and candidate.k > 0 and not hasNeighbour(spot, ignore) then
		return nil, "loose"
	end
	return spot, nil
end

function Grid.thingOf(instance)
	local folder = Grid.folder()
	if not folder then
		return nil
	end
	while instance and instance.Parent ~= folder do
		instance = instance.Parent
	end
	return instance
end

function Grid.thingAbove(point)
	local best, top = nil, -math.huge
	for _, part in partsIn(CFrame.new(point + Vector3.new(0, COLUMN / 2, 0)), Vector3.new(4 * MARGIN, COLUMN, 4 * MARGIN), true, nil) do
		if topOfPart(part) > top then
			best, top = Grid.thingOf(part), topOfPart(part)
		end
	end
	return best
end

local function partsOf(thing)
	local parts = if thing:IsA("BasePart") then { thing } else {}
	for _, part in thing:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(parts, part)
		end
	end
	return parts
end

function Grid.isHoldingUp(thing)
	if Config.Mode == "blocks" then
		return false
	end
	local top = -math.huge
	for _, part in partsOf(thing) do
		top = math.max(top, topOfPart(part))
	end
	local w, d = Grid.cellsOf(thing:GetAttribute("BuildThing"), 0)
	local spot = thing:GetAttribute("Spot")
	local frame = CFrame.new(spot.X, top + MARGIN, spot.Z) * thing:GetPivot().Rotation
	return #partsIn(frame, boxOf(w, d, 4 * MARGIN), true, thing) > 0
end

return Grid
