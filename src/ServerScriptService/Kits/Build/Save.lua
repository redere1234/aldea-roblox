local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Kits.Build.Config)
local Grid = require(ReplicatedStorage.Shared.Kits.Build.Grid)
local Areas = require(script.Parent.Areas)
local Request = require(script.Parent.Request)
local Things = require(script.Parent.Things)

local Save = {}
local pending = setmetatable({}, { __mode = "k" })
local leftWith = setmetatable({}, { __mode = "k" })

local function entriesOf(player)
	local entries = {}
	for _, thing in Things.ofPlayer(player) do
		table.insert(entries, { thing.id, thing.area, thing.x, thing.z, thing.k, thing.turn })
	end
	return entries
end

function Save.saved(player)
	if leftWith[player] then
		return leftWith[player]
	end
	if player:GetAttribute("Building") == nil then
		return nil
	end
	return { Things = entriesOf(player) }
end

local function putBack(player, entry)
	if type(entry) ~= "table" then
		return
	end
	local id, key, x, z, k, turn = entry[1], entry[2], entry[3], entry[4], entry[5], entry[6]
	local request, reason = Request.read(player, id, Areas.byKey(player, key), x, z, k, turn)
	if not request then
		Things.Events.BuildDenied:FireClient(player, id, reason)
		return
	end
	Things.place(player, request, true)
end

function Save.apply(player)
	local entries = pending[player]
	if not entries or (Config.Where == "plot" and #Grid.areaParts(player.Name) == 0) then
		return
	end
	pending[player] = nil
	Things.clear(player)
	for _, entry in entries do
		putBack(player, entry)
	end
end

function Save.restore(player, data)
	pending[player] = if type(data) == "table" and type(data.Things) == "table" then data.Things else {}
	Save.apply(player)
end

function Save.leave(player)
	leftWith[player] = { Things = entriesOf(player) }
	pending[player] = nil
	Things.clear(player)
end

return Save
