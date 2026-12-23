-- VillagerLoads: shows a log or a stone on a villager's back while it
-- carries that resource to the town hall. The Village server sets the
-- rig's Carrying attribute ("Wood", "Stone", "Food", "Build" or "") --
-- this script reacts to it: Wood shows the log parts, Stone shows the
-- stone parts, everything else shows nothing. When a load that was
-- shown is set down, LoadDelivered is fired to clients for sound.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local events = RS:WaitForChild("GameEvents")
local ground = workspace:WaitForChild("Gameplay")

local LOG_PARTS = { "CargoLog", "LogEndA", "LogEndB", "LogStrap" }
local STONE_PARTS = { "CargoStone", "StoneChip" }

-- The village owner is the player the Village server gave a Stage to.
local function villageOwner()
	for _, player in ipairs(Players:GetPlayers()) do
		if player:GetAttribute("Stage") then
			return player
		end
	end
	return nil
end

local function fire(name, ...)
	local remote = events:FindFirstChild(name)
	if remote then
		remote:FireAllClients(...)
	end
end

local function apply(rig, kind)
	local torso = rig:FindFirstChild("UpperTorso")
	if not torso then return end
	local logShown = kind == "Wood"
	local stoneShown = kind == "Stone"
	for _, name in ipairs(LOG_PARTS) do
		local part = torso:FindFirstChild(name)
		if part then part.Transparency = logShown and 0 or 1 end
	end
	for _, name in ipairs(STONE_PARTS) do
		local part = torso:FindFirstChild(name)
		if part then part.Transparency = stoneShown and 0 or 1 end
	end
end

local function watch(rig)
	if rig:GetAttribute("LoadsWatched") then return end
	rig:SetAttribute("LoadsWatched", true)
	local last = rig:GetAttribute("Carrying") or ""
	apply(rig, last)
	rig:GetAttributeChangedSignal("Carrying"):Connect(function()
		local kind = rig:GetAttribute("Carrying") or ""
		local wasLoad = last == "Wood" or last == "Stone"
		local isLoad = kind == "Wood" or kind == "Stone"
		local previous = last
		last = kind
		apply(rig, kind)
		local owner = villageOwner()
		if not owner then return end
		if isLoad and not wasLoad then
			-- A villager just picked up a visible load.
			fire("LoadCarried", owner, rig, kind)
		elseif wasLoad and not isLoad then
			-- The load was delivered / set down.
			fire("LoadDelivered", owner, rig, previous)
		end
	end)
end

for _, rig in ipairs(ground:GetChildren()) do
	if rig:IsA("Model") and rig.Name:match("^Worker%d+$") then
		task.spawn(watch, rig)
	end
end
ground.ChildAdded:Connect(function(child)
	if child:IsA("Model") and child.Name:match("^Worker%d+$") then
		task.spawn(watch, child)
	end
end)
