local RunService = game:GetService("RunService")

local Config = require(script.Parent.Config)
local Grid = require(script.Parent.Grid)

local PLAY_LIMIT = 150
local CACHE_TTL = 0.2
local cachedRects, cachedAt = nil, -math.huge
-- Only the client caches (it asks every frame); the server must judge each request on fresh footprints.
local CACHES = not RunService:IsServer()
local Rules = {}

function Rules.canAfford(player, id)
	local price = Config.Things[id].price or 0
	if price == 0 then
		return true
	end
	local held = player:GetAttribute(Config.Stat)
	return type(held) == "number" and held - (player:GetAttribute("Bonus_" .. Config.Stat) or 0) >= price
end

function Rules.isUnderLimit(player, id)
	local limit = Config.Things[id].limit
	return limit == nil or (player:GetAttribute("Built_" .. id) or 0) < limit
end

function Rules.isInReach(player, point)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and (root.Position - point).Magnitude <= Config.Reach
end

function Rules.isSiteFree(player, id)
	local state = player:GetAttribute(id)
	return state == nil or state == "Empty"
end

local function rectOf(rects, source, cframe, size)
	local right, look = cframe.RightVector, cframe.LookVector
	local hx = (math.abs(right.X) * size.X + math.abs(look.X) * size.Z) / 2
	local hz = (math.abs(right.Z) * size.X + math.abs(look.Z) * size.Z) / 2
	local p = cframe.Position
	table.insert(rects, { x1 = p.X - hx, x2 = p.X + hx, z1 = p.Z - hz, z2 = p.Z + hz, source = source })
end

-- Footprints of everything already standing on the meadow: village buildings and
-- site frames (Gameplay), placed kit bodies (Built), and the map's own trees,
-- rocks, fields, town hall, square and spawn pad.
local function obstacleRects()
	local now = os.clock()
	if CACHES and cachedRects and now - cachedAt < CACHE_TTL then
		return cachedRects
	end
	local rects = {}
	local gameplay = workspace:FindFirstChild("Gameplay")
	if gameplay then
		for _, part in gameplay:GetDescendants() do
			if part:IsA("BasePart") and (part:GetAttribute("Template") or part.Name == "Footprint") then
				rectOf(rects, part, part.CFrame, part.Size)
			end
		end
	end
	local built = workspace:FindFirstChild(Grid.FOLDER)
	if built then
		for _, part in built:GetDescendants() do
			if part:IsA("BasePart") and part.Name == "Footprint" then
				rectOf(rects, part, part.CFrame, part.Size)
			end
		end
	end
	local map = workspace:FindFirstChild("Map")
	local meadow = map and map:FindFirstChild("Meadow")
	if meadow then
		for _, child in meadow:GetChildren() do
			if child.Name:match("^Grove%d+$") or child.Name:match("^Ore%d+$") or child.Name:match("^Patch%d+$") then
				if child:IsA("Model") then
					local cframe, size = child:GetBoundingBox()
					rectOf(rects, child, cframe, size)
				elseif child:IsA("BasePart") then
					rectOf(rects, child, child.CFrame, child.Size)
				end
			elseif child.Name == "Storehouse" or child.Name == "Common" or child.Name == "Apron" or child.Name == "SpawnLocation" then
				if child:IsA("BasePart") then
					rectOf(rects, child, child.CFrame, child.Size)
				end
			end
		end
	end
	cachedRects, cachedAt = rects, now
	return rects
end

function Rules.placeProblem(id, turn, centre, ignore)
	local w, d = Grid.cellsOf(id, turn)
	local hx, hz = w * Config.Cell / 2, d * Config.Cell / 2
	local x1, x2, z1, z2 = centre.X - hx, centre.X + hx, centre.Z - hz, centre.Z + hz
	if x1 < -PLAY_LIMIT or x2 > PLAY_LIMIT or z1 < -PLAY_LIMIT or z2 > PLAY_LIMIT then
		return "outside"
	end
	for _, rect in obstacleRects() do
		local source = rect.source
		local own = ignore ~= nil and typeof(source) == "Instance" and (source == ignore or source:IsDescendantOf(ignore))
		if not own and x1 < rect.x2 and x2 > rect.x1 and z1 < rect.z2 and z2 > rect.z1 then
			return "blocked"
		end
	end
	return nil
end

return Rules
