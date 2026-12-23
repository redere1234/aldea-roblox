-- Structures: dibuja con piezas (Parts) los edificios nuevos de la aldea, sus
-- andamios, las ruinas de una casa quemada y los lobos. No usa modelos del
-- place: todo se construye aquí, así funciona sin assets nuevos.
-- Cada función devuelve un Model "Visual" cuyo origen es el centro del suelo
-- del edificio (cf), girado como el edificio.
local Structures = {}

local V = Vector3.new
local rgb = Color3.fromRGB
local M = Enum.Material

local WOOD = rgb(132, 92, 54)
local DARK_WOOD = rgb(96, 64, 38)
local STONE = rgb(140, 140, 146)
local DARK_STONE = rgb(96, 96, 104)
local ROOF = rgb(150, 60, 48)
local THATCH = rgb(196, 160, 86)

local function part(model, size, cf, color, material, shape)
	local p = Instance.new(if shape == "Wedge" then "WedgePart" else "Part")
	if shape == "Cylinder" then
		p.Shape = Enum.PartType.Cylinder
	elseif shape == "Ball" then
		p.Shape = Enum.PartType.Ball
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or M.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

-- A vertical cylinder (Roblox cylinders lie along X).
local function post(model, cf, height, width, color, material)
	return part(model, V(height, width, width), cf * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), color, material or M.Wood, "Cylinder")
end

-- Two wedges making a pitched roof of width w (along X) and depth d (along Z).
local function roof(model, cf, w, d, h, color, material)
	local half = w / 2
	part(model, V(d, h, half), cf * CFrame.new(-half / 2, h / 2, 0) * CFrame.Angles(0, math.pi / 2, 0), color, material or M.Slate, "Wedge")
	part(model, V(d, h, half), cf * CFrame.new(half / 2, h / 2, 0) * CFrame.Angles(0, -math.pi / 2, 0), color, material or M.Slate, "Wedge")
end

local function box(model, cf, size, color, material)
	return part(model, size, cf * CFrame.new(0, size.Y / 2, 0), color, material)
end

local function newModel()
	local model = Instance.new("Model")
	model.Name = "Visual"
	return model
end

local builders = {}

builders.Well = function(model, cf)
	-- Stone ring, water, two posts, a beam with a bucket and a little roof.
	for i = 0, 3 do
		local turn = CFrame.Angles(0, i * math.pi / 2, 0)
		box(model, cf * turn * CFrame.new(0, 0, 2.6), V(6.2, 2.6, 1), STONE, M.Cobblestone)
	end
	box(model, cf, V(4.2, 2.2, 4.2), rgb(60, 130, 200), M.Glass).Transparency = 0.25
	post(model, cf * CFrame.new(-2.9, 0, 0), 6.5, 0.6, DARK_WOOD)
	post(model, cf * CFrame.new(2.9, 0, 0), 6.5, 0.6, DARK_WOOD)
	part(model, V(6.6, 0.5, 0.5), cf * CFrame.new(0, 5.6, 0), DARK_WOOD, M.Wood)
	box(model, cf * CFrame.new(0, 3.6, 0), V(1, 1, 1), WOOD, M.WoodPlanks)
	roof(model, cf * CFrame.new(0, 6.5, 0), 7.6, 4.4, 2, ROOF)
end

builders.Warehouse = function(model, cf)
	box(model, cf, V(14, 7, 10), WOOD, M.WoodPlanks)
	box(model, cf * CFrame.new(0, 0, 5.05), V(4, 5, 0.2), DARK_WOOD, M.Wood)
	roof(model, cf * CFrame.new(0, 7, 0), 15, 11, 3.5, THATCH, M.Fabric)
	for i, x in { -5, -3.2, 5.4 } do
		box(model, cf * CFrame.new(x, 0, 6.2) * CFrame.Angles(0, i * 0.4, 0), V(1.6, 1.6, 1.6), rgb(170, 120, 70), M.WoodPlanks)
	end
end

builders.Wall = function(model, cf)
	-- A palisade of sharpened logs along X.
	local n = 14
	for i = 0, n - 1 do
		local x = -11.2 + i * (22.4 / (n - 1))
		local h = 6.2 + (i % 3) * 0.5
		post(model, cf * CFrame.new(x, 0, 0), h, 1.5, if i % 2 == 0 then WOOD else DARK_WOOD)
		part(model, V(1.1, 1.1, 1.1), cf * CFrame.new(x, h + 0.3, 0) * CFrame.Angles(math.pi / 4, 0, math.pi / 4), DARK_WOOD, M.Wood)
	end
	part(model, V(23, 0.5, 0.6), cf * CFrame.new(0, 4.5, 0.8), DARK_WOOD, M.Wood)
	part(model, V(23, 0.5, 0.6), cf * CFrame.new(0, 2, 0.8), DARK_WOOD, M.Wood)
end

builders.Watchtower = function(model, cf)
	for _, x in { -2.8, 2.8 } do
		for _, z in { -2.8, 2.8 } do
			post(model, cf * CFrame.new(x, 0, z), 12, 0.8, DARK_WOOD)
		end
	end
	box(model, cf * CFrame.new(0, 12, 0), V(7.5, 0.6, 7.5), WOOD, M.WoodPlanks)
	for i = 0, 3 do
		local turn = CFrame.Angles(0, i * math.pi / 2, 0)
		box(model, cf * turn * CFrame.new(0, 12.6, 3.5), V(7.5, 1.4, 0.4), WOOD, M.WoodPlanks)
	end
	for _, x in { -3.3, 3.3 } do
		for _, z in { -3.3, 3.3 } do
			post(model, cf * CFrame.new(x, 12.6, z), 3.4, 0.4, DARK_WOOD)
		end
	end
	roof(model, cf * CFrame.new(0, 16, 0), 8.6, 8.6, 2.4, THATCH, M.Fabric)
	-- A ladder and a torch.
	for y = 1, 11, 1.5 do
		part(model, V(1.6, 0.25, 0.25), cf * CFrame.new(0, y, 3.6), WOOD, M.Wood)
	end
	local torch = box(model, cf * CFrame.new(3.3, 14, 3.3), V(0.5, 0.8, 0.5), rgb(255, 170, 60), M.Neon)
	local light = Instance.new("PointLight")
	light.Color = rgb(255, 170, 80)
	light.Range = 22
	light.Brightness = 1.4
	light.Parent = torch
end

builders.Healer = function(model, cf)
	box(model, cf, V(9, 6, 8), rgb(220, 205, 170), M.Plaster)
	box(model, cf * CFrame.new(0, 0, 4.05), V(2.4, 4, 0.2), DARK_WOOD, M.Wood)
	roof(model, cf * CFrame.new(0, 6, 0), 10, 9, 3, rgb(80, 140, 70), M.Fabric)
	-- Herb garden in front.
	for i = 0, 2 do
		box(model, cf * CFrame.new(-3 + i * 3, 0, -5.2), V(2.4, 0.5, 1.6), rgb(90, 70, 50), M.Ground)
		box(model, cf * CFrame.new(-3 + i * 3, 0.5, -5.2), V(1.8, 0.8, 1.1), rgb(70, 170, 80), M.Grass)
	end
end

builders.Forge = function(model, cf)
	box(model, cf, V(10, 5.5, 9), STONE, M.Cobblestone)
	roof(model, cf * CFrame.new(0, 5.5, 0), 11, 10, 2.6, DARK_STONE, M.Slate)
	box(model, cf * CFrame.new(3, 0, -2), V(2.2, 11, 2.2), DARK_STONE, M.Brick)
	local glow = box(model, cf * CFrame.new(3, 11, -2), V(1.4, 0.4, 1.4), rgb(255, 120, 30), M.Neon)
	local smoke = Instance.new("Smoke")
	smoke.Color = rgb(90, 90, 90)
	smoke.Opacity = 0.15
	smoke.RiseVelocity = 4
	smoke.Size = 2
	smoke.Parent = glow
	-- Anvil outside.
	box(model, cf * CFrame.new(-2.5, 0, 5.6), V(1.2, 1.2, 1.2), DARK_WOOD, M.Wood)
	box(model, cf * CFrame.new(-2.5, 1.2, 5.6), V(2, 0.7, 1), rgb(50, 50, 56), M.Metal)
	local light = Instance.new("PointLight")
	light.Color = rgb(255, 140, 60)
	light.Range = 16
	light.Brightness = 1.2
	light.Parent = glow
end

builders.Mine = function(model, cf)
	-- A rocky mound with a timber entrance and rusty ore.
	box(model, cf, V(11, 5, 9), DARK_STONE, M.Rock)
	box(model, cf * CFrame.new(-1.5, 5, 0.5), V(7, 2.5, 6), STONE, M.Rock)
	box(model, cf * CFrame.new(0, 0, 4.4), V(3.6, 3.8, 0.4), rgb(25, 22, 20), M.SmoothPlastic)
	post(model, cf * CFrame.new(-2.1, 0, 4.7), 4.2, 0.6, DARK_WOOD)
	post(model, cf * CFrame.new(2.1, 0, 4.7), 4.2, 0.6, DARK_WOOD)
	part(model, V(5, 0.6, 0.6), cf * CFrame.new(0, 4.2, 4.7), DARK_WOOD, M.Wood)
	for i, x in { -4, -2.6, 3.4, 4.4 } do
		box(model, cf * CFrame.new(x, 0, 5.4 + (i % 2) * 0.6), V(1.2, 0.9, 1.2), rgb(150, 85, 55), M.Slate)
	end
end

builders.Tavern = function(model, cf)
	box(model, cf, V(14, 7, 11), rgb(225, 200, 160), M.Plaster)
	for _, x in { -6.9, 6.9 } do
		box(model, cf * CFrame.new(x, 0, 0), V(0.4, 7, 11.2), DARK_WOOD, M.Wood)
	end
	box(model, cf * CFrame.new(0, 0, 5.55), V(2.6, 4.5, 0.2), DARK_WOOD, M.Wood)
	roof(model, cf * CFrame.new(0, 7, 0), 15.5, 12.5, 4, ROOF)
	box(model, cf * CFrame.new(3.5, 4.5, 6.1), V(3, 1.4, 0.3), rgb(230, 190, 60), M.WoodPlanks)
	for i, x in { -5, -3.5 } do
		part(model, V(2, 1.6, 1.6), cf * CFrame.new(x, 1, 6.6 + i * 0.1) * CFrame.Angles(0, 0, math.pi / 2), rgb(150, 100, 60), M.Wood, "Cylinder")
	end
	local lamp = box(model, cf * CFrame.new(-1.8, 4.5, 6), V(0.5, 0.7, 0.5), rgb(255, 210, 120), M.Neon)
	local light = Instance.new("PointLight")
	light.Color = rgb(255, 200, 120)
	light.Range = 18
	light.Parent = lamp
end

-- The finished building drawn at cf (the centre of its floor).
function Structures.building(kind, cf)
	local model = newModel()
	local builder = builders[kind]
	if builder then
		builder(model, cf)
	end
	return model
end

-- A scaffold of posts and beams the size of the footprint, rising while it is built.
function Structures.scaffold(size, cf)
	local model = newModel()
	local hx, hz = size.X / 2 - 0.6, size.Z / 2 - 0.6
	local h = math.clamp(size.Y * 0.7, 4, 12)
	for _, x in { -hx, hx } do
		for _, z in { -hz, hz } do
			post(model, cf * CFrame.new(x, 0, z), h, 0.5, WOOD)
		end
	end
	for _, y in { h * 0.45, h - 0.3 } do
		part(model, V(size.X - 0.8, 0.4, 0.4), cf * CFrame.new(0, y, hz), WOOD, M.Wood)
		part(model, V(size.X - 0.8, 0.4, 0.4), cf * CFrame.new(0, y, -hz), WOOD, M.Wood)
		part(model, V(0.4, 0.4, size.Z - 0.8), cf * CFrame.new(hx, y, 0), WOOD, M.Wood)
		part(model, V(0.4, 0.4, size.Z - 0.8), cf * CFrame.new(-hx, y, 0), WOOD, M.Wood)
	end
	box(model, cf, V(size.X - 1, 0.3, size.Z - 1), rgb(150, 120, 80), M.WoodPlanks)
	return model
end

-- What is left of a burnt house.
function Structures.ruins(size, cf)
	local model = newModel()
	local rng = Random.new()
	box(model, cf, V(size.X * 0.8, 0.4, size.Z * 0.8), rgb(40, 36, 34), M.Slate)
	for _ = 1, 9 do
		local x = rng:NextNumber(-size.X * 0.35, size.X * 0.35)
		local z = rng:NextNumber(-size.Z * 0.35, size.Z * 0.35)
		local h = rng:NextNumber(0.6, 4)
		part(model, V(rng:NextNumber(1, 3), h, rng:NextNumber(0.5, 1.2)),
			cf * CFrame.new(x, h / 2 + 0.3, z) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 3), rng:NextNumber(-0.4, 0.4)),
			rgb(30, 26, 24), M.Wood)
	end
	return model
end

-- A small grey wolf, its front facing -Z (LookVector) of cf.
function Structures.wolf(cf)
	local model = Instance.new("Model")
	model.Name = "Lobo"
	local fur, darker = rgb(110, 110, 118), rgb(70, 70, 78)
	local body = part(model, V(1.4, 1.3, 3), cf * CFrame.new(0, 1.9, 0), fur, M.Fabric)
	model.PrimaryPart = body
	part(model, V(1.1, 1, 1.2), cf * CFrame.new(0, 2.5, -1.9), fur, M.Fabric)
	part(model, V(0.6, 0.5, 0.8), cf * CFrame.new(0, 2.3, -2.8), darker, M.Fabric)
	part(model, V(0.3, 0.5, 0.2), cf * CFrame.new(-0.35, 3.2, -1.8), darker, M.Fabric)
	part(model, V(0.3, 0.5, 0.2), cf * CFrame.new(0.35, 3.2, -1.8), darker, M.Fabric)
	part(model, V(0.2, 0.2, 0.1), cf * CFrame.new(-0.3, 2.7, -2.5), rgb(255, 220, 60), M.Neon)
	part(model, V(0.2, 0.2, 0.1), cf * CFrame.new(0.3, 2.7, -2.5), rgb(255, 220, 60), M.Neon)
	for _, x in { -0.5, 0.5 } do
		for _, z in { -1.1, 1.1 } do
			part(model, V(0.35, 1.3, 0.35), cf * CFrame.new(x, 0.65, z), darker, M.Fabric)
		end
	end
	part(model, V(0.35, 0.35, 1.4), cf * CFrame.new(0, 2.3, 1.9) * CFrame.Angles(0.5, 0, 0), darker, M.Fabric)
	return model
end

return Structures
