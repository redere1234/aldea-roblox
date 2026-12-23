local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Kits.Build.Config)
local Grid = require(ReplicatedStorage.Shared.Kits.Build.Grid)

local DISTANCES = { 10, 12, 14, 8, 16, 18, 20 }
local NEAR_STANDS = { 4, 6, 8, 11, 14, 18, 22 }
local WAYS = 16
local MOST_STANDS = 16
local MOST_CELLS = 150
local CELL_STUDS = 4
local SKY = 4
local DEPTH = 60
local LEVEL = 1
local FLAT = 0.3
local EDGE = 0.2
local MARGIN = 0.05
local PLAYER_ROOM = Vector3.new(3, 5, 3)
local FEET_GAP = 0.5
local OVER = Vector3.new(0, 6, 0)
local SPARE = 1.5
local NEAR_SPOT = 1
local VIEW_ANGLE = 28
local PLATE = 0.1

local Staging = { SPOT = "BuildPlaytestSpot", AREA = "BuildPlaytestArea", PLATE = PLATE }

local function flat(vector)
	return vector * Vector3.new(1, 0, 1)
end

local function along(way, turn)
	return CFrame.fromAxisAngle(Vector3.yAxis, math.rad(turn)):VectorToWorldSpace(way)
end

local function params(solid)
	local skip = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(skip, player.Character)
		end
	end
	for _, name in { Staging.SPOT, Staging.AREA } do
		local part = workspace:FindFirstChild(name)
		if part then
			table.insert(skip, part)
		end
	end
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = skip
	ray.RespectCanCollide = solid
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = skip
	overlap.RespectCanCollide = solid
	return ray, overlap
end

function Staging.floorUnder(point, top)
	local ray = params(true)
	local hit = workspace:Raycast(Vector3.new(point.X, top, point.Z), Vector3.new(0, -DEPTH, 0), ray)
	return hit and Vector3.new(point.X, hit.Position.Y, point.Z)
end

local function isClear(base, size)
	local _, overlap = params(true)
	local box = base * CFrame.new(0, size.Y / 2 + MARGIN, 0)
	return #workspace:GetPartBoundsInBox(box, size - Vector3.new(2, 2, 2) * MARGIN, overlap) == 0
end

local function isFlat(base, width, depth)
	for _, corner in { Vector3.new(1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(-1, 0, -1) } do
		local at = base * CFrame.new(corner * Vector3.new(width / 2 - EDGE, 0, depth / 2 - EDGE))
		local floor = Staging.floorUnder(at.Position, base.Y + LEVEL)
		if not floor or math.abs(floor.Y - base.Y) > FLAT then
			return false
		end
	end
	return true
end

local function footing(floor)
	return isFlat(CFrame.new(floor), PLAYER_ROOM.X, PLAYER_ROOM.Z) and isClear(CFrame.new(floor + Vector3.new(0, FEET_GAP, 0)), PLAYER_ROOM)
end

function Staging.blocker(from, to)
	local ray = params(false)
	local hit = workspace:Raycast(from, to - from, ray)
	return hit and hit.Instance
end

function Staging.seen(camera, look, spot)
	local to = spot - camera
	if to.Magnitude < 1 or math.deg(math.acos(math.clamp(to.Unit:Dot(look), -1, 1))) > VIEW_ANGLE then
		return false, nil
	end
	local ray = params(false)
	local hit = workspace:Raycast(camera, to * 1.05, ray)
	if hit and (hit.Position - spot).Magnitude > NEAR_SPOT then
		return false, hit.Instance:GetFullName()
	end
	return true, nil
end

local function seenFrom(stand, view, spot)
	local eye = stand + Vector3.new(0, view.over, 0)
	local camera = eye + view.offset
	if (spot - eye).Magnitude > Config.Reach - SPARE or Staging.blocker(eye, camera) then
		return false, nil
	end
	return Staging.seen(camera, view.cameraLook, spot)
end

local function standFor(spot, view, nearest)
	local blocker = nil
	for _, distance in DISTANCES do
		local floor = distance >= nearest and Staging.floorUnder(spot - view.look * distance, spot.Y + SKY)
		if floor and math.abs(floor.Y - spot.Y) <= LEVEL and footing(floor) then
			local ok, seenBlocker = seenFrom(floor, view, spot)
			if ok then
				return floor, nil
			end
			blocker = blocker or seenBlocker
		end
	end
	return nil, blocker
end

local function cellsOf(parts, root, w, d)
	local cells = {}
	local stride = math.max(1, math.ceil(CELL_STUDS / Config.Cell))
	for _, part in parts do
		local area = Grid.area(part)
		for x = 0, math.floor(area.width / Config.Cell + MARGIN) - w, stride do
			for z = 0, math.floor(area.depth / Config.Cell + MARGIN) - d, stride do
				local spot = Grid.spotOf(area, x, z, w, d, 0)
				table.insert(cells, { area = area, x = x, z = z, spot = spot, far = flat(spot.Position - root.Position).Magnitude })
			end
		end
	end
	table.sort(cells, function(a, b)
		return a.far < b.far
	end)
	return cells
end

function Staging.onAreas(id, view, root, parts)
	local w, d = Grid.cellsOf(id, 0)
	local nearest = math.sqrt((w * Config.Cell) ^ 2 + (d * Config.Cell) ^ 2) / 2 + SPARE
	local cells = cellsOf(parts, root, w, d)
	local blocker = nil
	for index = 1, math.min(#cells, MOST_CELLS) do
		local cell = cells[index]
		if Grid.spotFor({ id = id, area = cell.area, x = cell.x, z = cell.z, k = 0, turn = 0 }, nil) then
			local stand, seenBlocker = standFor(cell.spot.Position, view, nearest)
			if stand then
				return { stand = stand, spot = cell.spot.Position, rotation = cell.area.cframe.Rotation }, nil
			end
			blocker = blocker or seenBlocker
		end
	end
	return nil, blocker
end

function Staging.stands(root)
	local here = Staging.floorUnder(root.Position, root.Position.Y)
	local list = { here }
	for _, out in NEAR_STANDS do
		for n = 0, WAYS - 1 do
			local floor = Staging.floorUnder(root.Position + along(Vector3.zAxis, 360 / WAYS * n) * out, root.Position.Y + 3)
			if #list < MOST_STANDS and floor and footing(floor) and not Staging.blocker(root.Position + OVER, floor + OVER) then
				table.insert(list, floor)
			end
		end
	end
	return list, here
end

local function groundSpot(id, floor, w, d)
	local x, z = Grid.cellAt(Grid.ground(floor.Y), floor, w, d)
	local area = Grid.groundAt(x, z, w, d, floor.Y, nil)
	if not area or not Grid.spotFor({ id = id, area = area, x = x, z = z, k = 0, turn = 0 }, nil) then
		return nil
	end
	local spot = Grid.spotOf(area, x, z, w, d, 0)
	return if isFlat(spot, w * Config.Cell, d * Config.Cell) then spot.Position else nil
end

local function patchSpot(id, floor, rotation, size)
	local base = CFrame.new(floor) * rotation
	if isFlat(base, size.X, size.Y) and isClear(base, Vector3.new(size.X, Grid.heightOf(id), size.Y)) then
		return floor + Vector3.new(0, PLATE, 0)
	end
	return nil
end

function Staging.onGround(id, view, root, make)
	local w, d = Grid.cellsOf(id, 0)
	local rotation = CFrame.lookAt(Vector3.zero, view.look)
	local size = if make then Vector2.new((w + 2) * Config.Cell, (d + 2) * Config.Cell) else Vector2.new(w * Config.Cell, d * Config.Cell)
	local nearest = size.Magnitude / 2 + SPARE
	local blocker = nil
	for _, stand in (Staging.stands(root)) do
		for _, distance in DISTANCES do
			local floor = distance >= nearest and Staging.floorUnder(stand + view.look * distance, stand.Y + SKY)
			local spot = floor and floor.Y <= stand.Y + LEVEL and (if make then patchSpot(id, floor, rotation, size) else groundSpot(id, floor, w, d))
			local ok, seenBlocker = false, nil
			if spot then
				ok, seenBlocker = seenFrom(stand, view, spot)
			end
			if ok then
				return { stand = stand, spot = spot, rotation = if make then rotation else CFrame.identity, size = size, make = make }, nil
			end
			blocker = blocker or seenBlocker
		end
	end
	return nil, blocker
end

function Staging.noRoom(root, id, parts, blocker)
	local by = if blocker then ` ({blocker} is in the way)` else ""
	if #parts > 0 then
		local names = {}
		for _, part in parts do
			table.insert(names, part:GetFullName())
		end
		return `no free spot for {id} on {table.concat(names, ", ")} that the camera sees from open floor beside it{by}: clear part of the build area`
	end
	local at = root.Position
	return `no open floor by the player (at {string.format("%.0f, %.0f, %.0f", at.X, at.Y, at.Z)}) with room for {id} straight ahead of the camera{by}: stand the spawn on open floor`
end

function Staging.part(name, cframe, size, query)
	local part = workspace:FindFirstChild(name) or Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = query
	part.CanTouch = false
	part.Size = size
	part.CFrame = cframe
	part.Parent = workspace
	return part
end

return Staging
