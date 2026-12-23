local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Kits.Build.Config)
local Check = require(script.Parent.Check)

local Money = {}

local function heldBy(player)
	local held = player:GetAttribute(Config.Stat)
	if type(held) ~= "number" then
		error(`Build: {player.Name}'s attribute "{Config.Stat}" (Config.Stat) is {typeof(held)}, not a number: set it to a number`, 0)
	end
	return held
end

function Money.tryCharge(player, amount)
	if amount <= 0 then
		return true
	end
	local economy = Check.kit("Economy")
	if economy then
		return economy.trySpend(player, Config.Stat, amount)
	end
	local held = heldBy(player)
	if held < amount then
		return false
	end
	player:SetAttribute(Config.Stat, held - amount)
	return true
end

function Money.give(player, amount, from)
	if amount <= 0 then
		return
	end
	local economy = Check.kit("Economy")
	if economy then
		economy.earn(player, Config.Stat, amount, from)
		return
	end
	player:SetAttribute(Config.Stat, heldBy(player) + amount)
end

function Money.holdStat(player)
	if Config.Stat and not Check.kit("Economy") and player:GetAttribute(Config.Stat) == nil then
		player:SetAttribute(Config.Stat, 0)
	end
end

function Money.refundOf(id)
	return math.floor((Config.Things[id].price or 0) * Config.Refund + 0.5)
end

return Money
