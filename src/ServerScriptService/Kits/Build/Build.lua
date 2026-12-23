local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Kits.Build.Config)
local Grid = require(ReplicatedStorage.Shared.Kits.Build.Grid)
local Areas = require(script.Parent.Areas)
local Check = require(script.Parent.Check)
local Money = require(script.Parent.Money)
local Playtest = require(script.Parent.Playtest)
local Request = require(script.Parent.Request)
local Save = require(script.Parent.Save)
local Things = require(script.Parent.Things)

local EVENT_NAMES = {
	"BuildToggle", "BuildChoose", "BuildPlace", "BuildMove", "BuildRemove",
	"BuildPlaced", "BuildMoved", "BuildRemoved", "BuildDenied", "BuildPlaytestView",
}
local MAP_WAIT = 3
local PAY_TICK = 0.1

local Build = {
	Events = Things.Events,
	Placed = Things.placed.Event,
	Removed = Things.removed.Event,
	saved = Save.saved,
	restore = Save.restore,
}

local connections = {}
local payLoop = nil
local plotWatch = {}

local function listen(signal, handler)
	table.insert(connections, signal:Connect(handler))
end

local function stop(problem)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, connection in plotWatch do
		connection:Disconnect()
	end
	table.clear(plotWatch)
	if payLoop and payLoop ~= coroutine.running() then
		task.cancel(payLoop)
	end
	for _, player in Players:GetPlayers() do
		player:SetAttribute("Building", false)
	end
	error(problem, 0)
end

local function runOrStop(work)
	local ok, problem = pcall(work)
	if not ok then
		stop(problem)
	end
end

local deny = Things.deny

local function setBuilding(player, on)
	if type(on) ~= "boolean" then
		on = not player:GetAttribute("Building")
	end
	if on and player:GetAttribute("BuildChoice") == nil then
		player:SetAttribute("BuildChoice", Grid.order()[1])
	end
	player:SetAttribute("Building", on)
end

local function choose(player, choice)
	if type(choice) ~= "string" or not (Config.Things[choice] or table.find(Grid.TOOLS, choice)) then
		deny(player, tostring(choice), "unknown")
		return
	end
	player:SetAttribute("BuildChoice", choice)
end

local function isBuilding(player, what)
	if player:GetAttribute("Building") then
		return true
	end
	deny(player, what, "mode")
	return false
end

local function place(player, id, part, x, z, k, turn)
	if not isBuilding(player, id) then
		return
	end
	local request, reason = Request.read(player, id, part, x, z, k, turn)
	if not request then
		deny(player, id, reason)
		return
	end
	Things.place(player, request, false)
end

local function move(player, thing, part, x, z, k, turn)
	if not isBuilding(player, "Move") then
		return
	end
	local id = typeof(thing) == "Instance" and thing:GetAttribute("BuildThing")
	local request, reason = Request.read(player, id, part, x, z, k, turn)
	if not request then
		deny(player, "Move", reason)
		return
	end
	Things.move(player, thing, request)
end

local function addPlayer(player)
	Things.addPlayer(player)
	Money.holdStat(player)
	player:SetAttribute("BuildChoice", nil)
	player:SetAttribute("Building", false)
	if Config.Where == "plot" then
		if plotWatch[player] then
			plotWatch[player]:Disconnect()
		end
		plotWatch[player] = player:GetAttributeChangedSignal("Plot"):Connect(function()
			Things.clear(player)
			task.defer(Save.apply, player)
		end)
	end
end

local function addEvents()
	local folder = ReplicatedStorage:FindFirstChild("GameEvents")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "GameEvents"
		folder.Parent = ReplicatedStorage
	end
	for _, name in EVENT_NAMES do
		local event = Instance.new("RemoteEvent")
		event.Name = name
		event.Parent = folder
		Things.Events[name] = event
	end
	listen(Things.Events.BuildToggle.OnServerEvent, setBuilding)
	listen(Things.Events.BuildChoose.OnServerEvent, choose)
	listen(Things.Events.BuildPlace.OnServerEvent, place)
	listen(Things.Events.BuildMove.OnServerEvent, move)
	listen(Things.Events.BuildRemove.OnServerEvent, function(player, thing)
		if isBuilding(player, "Remove") then
			Things.remove(player, thing)
		end
	end)
end

function Build.start()
	Check.config()
	local folder = Instance.new("Folder")
	folder.Name = Grid.FOLDER
	folder.Parent = workspace
	Things.countPlaceholders()
	addEvents()
	Areas.start()
	listen(Players.PlayerAdded, addPlayer)
	listen(Players.PlayerRemoving, function(player)
		Save.leave(player)
		if plotWatch[player] then
			plotWatch[player]:Disconnect()
			plotWatch[player] = nil
		end
	end)
	for _, player in Players:GetPlayers() do
		addPlayer(player)
	end
	payLoop = task.spawn(function()
		while true do
			task.wait(PAY_TICK)
			runOrStop(Things.payDue)
		end
	end)
	task.delay(MAP_WAIT, runOrStop, Areas.checkMap)
	Playtest.start(Things.Events.BuildPlaytestView)
end

return Build
