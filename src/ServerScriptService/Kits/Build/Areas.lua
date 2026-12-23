local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Kits.Build.Config)
local Grid = require(ReplicatedStorage.Shared.Kits.Build.Grid)

local ROLE = "build-area"
local FLOOR_NAME = "BuildFloor"
local FLOOR_THICKNESS = 0.1
local FLOOR_TRANSPARENCY = 0.5
local FLOOR_COLOR = Color3.fromRGB(225, 230, 240)
local PROBE = 0.1
local MARGIN = 0.05
local PLOT_KEY = "Plot"

local Areas = {}
local named = {}

local function paletteColor(name, otherwise)
	local palette = workspace:FindFirstChild("GP_Palette", true)
	local color = palette and palette:GetAttribute(name)
	return if typeof(color) == "Color3" then color else otherwise
end

local function nameOf(part)
	return if part.Name == FLOOR_NAME and part.Parent then part.Parent.Name else part.Name
end

local function adopt(part)
	if not part:IsDescendantOf(workspace) then
		return
	end
	if not part:IsA("BasePart") then
		error(`Build: {part:GetFullName()} is tagged {Grid.AREA_TAG}: the tag goes on a part whose top face is the area`, 0)
	end
	if Config.Where ~= "areas" then
		error(`Build: {part:GetFullName()} is a build area, but Config.Where is "{Config.Where}", not "areas"`, 0)
	end
	local other = named[nameOf(part)]
	if other and other ~= part and other:IsDescendantOf(workspace) then
		error(`Build: {part:GetFullName()} and {other:GetFullName()} are build areas with one name: give each its own`, 0)
	end
	named[nameOf(part)] = part
end

function Areas.lay(name, top, width, depth, parent)
	local floor = Instance.new("Part")
	floor.Name = name
	floor.Anchored = true
	floor.Size = Vector3.new(width, FLOOR_THICKNESS, depth)
	floor.CFrame = top * CFrame.new(0, -FLOOR_THICKNESS / 2, 0)
	floor.Color = paletteColor("Light", FLOOR_COLOR)
	floor.Transparency = FLOOR_TRANSPARENCY
	floor.Parent = parent
	CollectionService:AddTag(floor, Grid.AREA_TAG)
	return floor
end

local function bindAnchor(anchor)
	if not (anchor:IsA("BasePart") and string.sub(anchor.Name, 1, 3) == "GP_" and anchor:GetAttribute("Role") == ROLE) or anchor:FindFirstChild(FLOOR_NAME) then
		return
	end
	Areas.lay(FLOOR_NAME, anchor.CFrame * CFrame.new(0, anchor.Size.Y / 2 + FLOOR_THICKNESS, 0), anchor.Size.X, anchor.Size.Z, anchor)
end

local function bottomOf(part)
	local c, s = part.CFrame, part.Size
	return c.Position.Y - (math.abs(c.RightVector.Y) * s.X + math.abs(c.UpVector.Y) * s.Y + math.abs(c.LookVector.Y) * s.Z) / 2
end

local function checkAbove(part)
	local top = Grid.area(part).cframe
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = { part, Grid.folder() }
	if part.Name == FLOOR_NAME then
		table.insert(skip, part.Parent)
	end
	for _, player in Players:GetPlayers() do
		table.insert(skip, player.Character)
	end
	params.FilterDescendantsInstances = skip
	params.RespectCanCollide = true
	for _, other in workspace:GetPartBoundsInBox(top * CFrame.new(0, PROBE / 2 + MARGIN, 0), Vector3.new(PROBE, PROBE, PROBE), params) do
		if bottomOf(other) < top.Y - MARGIN then
			error(`Build: the build area {nameOf(part)} lies under {other:GetFullName()}: raise its anchor so its top is on the ground`, 0)
		end
	end
end

function Areas.checkMap()
	if Config.Where ~= "areas" then
		return
	end
	local parts = Grid.areaParts(nil)
	if #parts == 0 and not workspace:GetAttribute("BuildPlaytest") then
		error(`Build: Config.Where is "areas", but the map has no build area: add an anchor with Role "{ROLE}" or tag a floor part {Grid.AREA_TAG}`, 0)
	end
	for _, part in parts do
		checkAbove(part)
	end
end

function Areas.forPlayer(player, part)
	if Config.Where == "anywhere" then
		return nil
	end
	if typeof(part) ~= "Instance" or not table.find(Grid.areaParts(player.Name), part) then
		return nil
	end
	return Grid.area(part)
end

function Areas.keyOf(area)
	if not area then
		return ""
	end
	return if Config.Where == "plot" then PLOT_KEY else nameOf(area.part)
end

function Areas.byKey(player, key)
	if Config.Where == "anywhere" then
		return nil
	end
	for _, part in Grid.areaParts(player.Name) do
		if Config.Where == "plot" or nameOf(part) == key then
			return part
		end
	end
	return nil
end

function Areas.start()
	CollectionService:GetInstanceAddedSignal(Grid.AREA_TAG):Connect(adopt)
	for _, part in CollectionService:GetTagged(Grid.AREA_TAG) do
		adopt(part)
	end
	workspace.DescendantAdded:Connect(bindAnchor)
	for _, anchor in workspace:GetDescendants() do
		bindAnchor(anchor)
	end
end

return Areas
