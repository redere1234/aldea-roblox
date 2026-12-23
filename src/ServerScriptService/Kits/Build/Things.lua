local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Kits.Build.Config)
local Grid = require(ReplicatedStorage.Shared.Kits.Build.Grid)
local Models = require(ReplicatedStorage.Shared.Kits.Build.Models)
local Rules = require(ReplicatedStorage.Shared.Kits.Build.Rules)
local Money = require(script.Parent.Money)

local PLAIN_COLOR = Color3.fromRGB(200, 200, 200)
local PAY_EVERY = 1

local Things = {
	Events = {},
	placed = Instance.new("BindableEvent"),
	removed = Instance.new("BindableEvent"),
	denied = Instance.new("BindableEvent"),
}
local records = {}
local counters = {}
local placedCount = 0

local function paletteColor(name, otherwise)
	local palette = workspace:FindFirstChild("GP_Palette", true)
	local color = palette and palette:GetAttribute(name)
	return if typeof(color) == "Color3" then color else otherwise
end

function Things.deny(player, id, reason)
	Things.Events.BuildDenied:FireClient(player, id, reason)
	Things.denied:Fire(player, id, reason)
	return nil
end

local deny = Things.deny

function Things.countPlaceholders()
	local missing = {}
	for _, id in Grid.order() do
		if not Models.templateOf(id) then
			table.insert(missing, `Things.{id}.template "{Models.nameOf(id)}"`)
		end
	end
	workspace:SetAttribute("BuildPlaceholders", #missing)
	workspace:SetAttribute("BuildPlaceholderList", table.concat(missing, ", "))
end

local function newBody(id)
	local template = Models.templateOf(id)
	if template then
		local body = template:Clone()
		for _, part in body:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
			end
		end
		if body:IsA("BasePart") then
			body.Anchored = true
		end
		return body
	end
	local thing = Config.Things[id]
	local part = Instance.new("Part")
	part.Anchored = true
	part.Size = thing.size
	part.Color = thing.color or paletteColor("Main", PLAIN_COLOR)
	part:SetAttribute("Placeholder", true)
	return part
end

local function standAt(body, spot, turn)
	Models.standAt(body, spot, turn)
	body:SetAttribute("Spot", spot.Position)
	body:SetAttribute("Turn", turn)
end

local function setCount(player, id)
	local count = 0
	for _, record in records do
		if record.owner == player and record.id == id then
			count += 1
		end
	end
	player:SetAttribute("Built_" .. id, count)
end

local function remember(record, request, spot)
	record.areaKey, record.x, record.z, record.turn = request.areaKey, request.x, request.z, request.turn
	record.k = if Config.Where == "anywhere" then request.area.cframe.Y else request.k
	record.level = spot.Y
end

local function create(player, request, spot, byHand)
	local id = request.id
	local body = newBody(id)
	counters[id] = (counters[id] or 0) + 1
	body.Name = id .. counters[id]
	for name, value in Config.Things[id].attributes or {} do
		body:SetAttribute(name, value)
	end
	body:SetAttribute("BuildThing", id)
	body:SetAttribute("BuiltBy", player.Name)
	standAt(body, spot, request.turn)
	placedCount += 1
	local record = { thing = body, id = id, owner = player, order = placedCount, due = os.clock() + PAY_EVERY }
	remember(record, request, spot)
	records[body] = record
	body.Parent = Grid.folder()
	CollectionService:AddTag(body, Grid.TAG)
	for _, tag in Config.Things[id].tags or {} do
		CollectionService:AddTag(body, tag)
	end
	setCount(player, id)
	Things.countPlaceholders()
	Things.Events.BuildPlaced:FireAllClients(player, body, id, byHand)
	Things.placed:Fire(player, body, id)
	return body
end

function Things.place(player, request, free)
	local id = request.id
	local spot, reason = Grid.spotFor(request, nil)
	if not spot then
		return deny(player, id, reason)
	end
	if not free and not Rules.isSiteFree(player, id) then
		return deny(player, id, "busy")
	end
	reason = Rules.placeProblem(id, request.turn, spot.Position, nil)
	if reason then
		return deny(player, id, reason)
	end
	if not free and not Rules.isInReach(player, spot.Position) then
		return deny(player, id, "far")
	end
	if not Rules.isUnderLimit(player, id) then
		return deny(player, id, "limit")
	end
	if not free and not Money.tryCharge(player, Config.Things[id].price or 0) then
		return deny(player, id, "price")
	end
	return create(player, request, spot, not free)
end

local function ownRecord(player, thing, tool)
	local record = typeof(thing) == "Instance" and records[thing]
	if not record then
		return deny(player, tool, "unknown")
	end
	if record.owner ~= player then
		return deny(player, tool, "owner")
	end
	if Grid.isHoldingUp(thing) then
		return deny(player, tool, "under")
	end
	if not Rules.isInReach(player, thing:GetAttribute("Spot")) then
		return deny(player, tool, "far")
	end
	return record
end

function Things.move(player, thing, request)
	local record = ownRecord(player, thing, "Move")
	if not record then
		return
	end
	request.id = record.id
	local spot, reason = Grid.spotFor(request, thing)
	if not spot then
		return deny(player, "Move", reason)
	end
	reason = Rules.placeProblem(record.id, request.turn, spot.Position, thing)
	if reason then
		return deny(player, "Move", reason)
	end
	if not Rules.isInReach(player, spot.Position) then
		return deny(player, "Move", "far")
	end
	standAt(thing, spot, request.turn)
	remember(record, request, spot)
	Things.Events.BuildMoved:FireAllClients(player, thing, record.id)
end

local function destroy(record)
	records[record.thing] = nil
	record.thing:Destroy()
	setCount(record.owner, record.id)
end

function Things.remove(player, thing)
	local record = ownRecord(player, thing, "Remove")
	if not record then
		return
	end
	destroy(record)
	local back = Money.refundOf(record.id)
	Money.give(player, back, nil)
	Things.Events.BuildRemoved:FireAllClients(player, record.id, back)
	Things.removed:Fire(player, record.id, back)
end

function Things.clear(player)
	for _, record in records do
		if record.owner == player then
			destroy(record)
		end
	end
end

function Things.ofPlayer(player)
	local list = {}
	for _, record in records do
		if record.owner == player then
			table.insert(list, { id = record.id, area = record.areaKey, x = record.x, z = record.z, k = record.k, turn = record.turn, level = record.level, order = record.order })
		end
	end
	table.sort(list, function(a, b)
		return if a.level == b.level then a.order < b.order else a.level < b.level
	end)
	return list
end

function Things.addPlayer(player)
	for id in Config.Things do
		player:SetAttribute("Built_" .. id, 0)
	end
end

function Things.payDue()
	local now = os.clock()
	for thing, record in records do
		local pays = Config.Things[record.id].pays
		if pays and record.owner.Parent and now >= record.due then
			record.due += PAY_EVERY
			Money.give(record.owner, pays * PAY_EVERY, thing)
		end
	end
end

return Things
