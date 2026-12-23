local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Kits.Build.Config)
local Grid = require(ReplicatedStorage.Shared.Kits.Build.Grid)

local MODES = { "grid", "blocks" }
local PLACES = { "areas", "plot", "anywhere" }
local ATTRIBUTE_KINDS = { "string", "number", "boolean", "Color3", "Vector3" }

local Check = {}

local function fail(message)
	error("Build Config: " .. message, 0)
end

local function isNumber(value)
	return type(value) == "number" and value == value
end

function Check.kit(name)
	local kits = ServerScriptService:FindFirstChild("Kits")
	local folder = kits and kits:FindFirstChild(name)
	local module = folder and folder:FindFirstChild(name)
	return module and require(module)
end

local function checkKey(setting, key)
	if type(key) ~= "string" or key == "E" or not pcall(function()
		return Enum.KeyCode[key]
	end) then
		fail(`Keys.{setting} "{tostring(key)}" is not a key name (E is the prompt key)`)
	end
	local held = ReplicatedStorage:GetAttribute("Key_" .. key)
	if held then
		fail(`Keys.{setting} "{key}" is the key of {held} too: give one of them another key`)
	end
	ReplicatedStorage:SetAttribute("Key_" .. key, "Build Keys." .. setting)
end

local function checkLooks(id, thing)
	if typeof(thing.size) ~= "Vector3" then
		fail(`Things.{id}.size must be a Vector3: the plain part the kit builds when no model has its name`)
	end
	if thing.color ~= nil and typeof(thing.color) ~= "Color3" then
		fail(`Things.{id}.color must be a Color3 or left out`)
	end
	if thing.template ~= nil and type(thing.template) ~= "string" then
		fail(`Things.{id}.template must be a model's name or left out`)
	end
	local footprint = thing.footprint
	if footprint ~= nil and (type(footprint) ~= "table" or #footprint ~= 2 or footprint[1] % 1 ~= 0 or footprint[2] % 1 ~= 0 or footprint[1] < 1 or footprint[2] < 1) then
		fail(`Things.{id}.footprint must be two whole numbers of cells (x, then z)`)
	end
	if Config.Mode == "blocks" and thing.size ~= Vector3.new(Config.Cell, Config.Cell, Config.Cell) then
		fail(`Things.{id}.size must be Cell x Cell x Cell ({Config.Cell}) in blocks mode`)
	end
end

local function checkCopies(id, thing)
	for _, tag in thing.tags or {} do
		if type(tag) ~= "string" then
			fail(`Things.{id}.tags must be a list of tag names`)
		end
	end
	for name, value in thing.attributes or {} do
		if type(name) ~= "string" or not table.find(ATTRIBUTE_KINDS, typeof(value)) then
			fail(`Things.{id}.attributes.{tostring(name)} must be a string, number, boolean, Color3 or Vector3`)
		end
	end
end

local function checkThing(id, thing)
	if table.find(Grid.TOOLS, id) then
		fail(`Things.{id}: "{id}" is the name of a picker tool: call the thing something else`)
	end
	checkLooks(id, thing)
	checkCopies(id, thing)
	for _, name in { "price", "limit", "pays" } do
		local value = thing[name]
		if value ~= nil and (not isNumber(value) or value < 0) then
			fail(`Things.{id}.{name} must be a number of 0 or more, or left out`)
		end
	end
	if (thing.price or thing.pays) and not Config.Stat then
		fail(`Things.{id} has a price or pays, but Stat is nil: name the stat it is paid in`)
	end
	if thing.stack ~= nil and type(thing.stack) ~= "boolean" then
		fail(`Things.{id}.stack must be true, false or left out`)
	end
end

local function checkStat()
	if Config.Stat == nil then
		return
	end
	if type(Config.Stat) ~= "string" then
		fail("Stat must be a stat name or nil")
	end
	if Check.kit("Economy") and not require(ReplicatedStorage.Shared.Kits.Economy.Config).Stats[Config.Stat] then
		fail(`Stat "{Config.Stat}" is not in the Economy kit's Stats`)
	end
end

function Check.config()
	if not table.find(MODES, Config.Mode) then
		fail(`Mode is "{tostring(Config.Mode)}": use "grid" or "blocks"`)
	end
	if not table.find(PLACES, Config.Where) then
		fail(`Where is "{tostring(Config.Where)}": use "areas", "plot" or "anywhere"`)
	end
	if Config.Where == "plot" and not Check.kit("Bases") then
		fail(`Where is "plot", but the Bases kit is not in the game: add it, or use "areas"`)
	end
	if Config.Mode == "blocks" and Config.Where == "anywhere" then
		fail(`Mode "blocks" needs Where "areas" or "plot": blocks stand on an area's floor`)
	end
	for _, name in { "Cell", "Reach", "Refund" } do
		if not isNumber(Config[name]) or Config[name] < 0 or (name ~= "Refund" and Config[name] == 0) then
			fail(`{name} must be a number above 0`)
		end
	end
	if type(Config.Picker) ~= "boolean" then
		fail("Picker must be true or false")
	end
	if Config.Effects ~= nil and type(Config.Effects) ~= "boolean" then
		fail("Effects must be true, false or left out")
	end
	checkStat()
	if type(Config.Things) ~= "table" or next(Config.Things) == nil then
		fail("Things must name at least one thing to place")
	end
	for id, thing in Config.Things do
		checkThing(id, thing)
	end
	if type(Config.Keys) ~= "table" then
		fail('Keys must be a table of two key names: { build = "Y", turn = "U" }')
	end
	checkKey("build", Config.Keys.build)
	checkKey("turn", Config.Keys.turn)
end

return Check
