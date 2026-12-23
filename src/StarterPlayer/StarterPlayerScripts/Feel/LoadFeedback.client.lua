-- Load feedback: when a villager picks up a visible load (a log for Wood,
-- a stone for Stone) the server fires LoadCarried with the rig and kind.
-- Play the pickup sound at the villager, and the delivery sound when the
-- load is set down at the town hall (ResourceGathered already fires there
-- from GameUI; this client only covers the pickup moment + stone attach).
local rs = game:GetService("ReplicatedStorage")
local events = rs:WaitForChild("GameEvents")
local sounds = game:GetService("SoundService"):WaitForChild("Sfx")
local sfx = require(sounds.SfxKit)

local loadEvent = events:WaitForChild("LoadCarried", 10)
if loadEvent then
	loadEvent.OnClientEvent:Connect(function(_owner, rig, kind)
		if typeof(rig) ~= "Instance" or not rig:IsA("Model") then return end
		local root = rig:FindFirstChild("HumanoidRootPart")
		if kind == "Stone" then
			sfx.play(sounds:FindFirstChild("StoneLoadAttach") or sounds:FindFirstChild("LoadPickup"), root)
		elseif kind == "Wood" then
			sfx.play(sounds:FindFirstChild("LoadPickup"), root)
		end
	end)
end

-- Delivery: the server fires ResourceGathered on every delivery; play the
-- load-delivered sound there too (at the town hall home point).
local gathered = events:WaitForChild("ResourceGathered", 10)
if gathered then
	gathered.OnClientEvent:Connect(function(_owner, pos, kind, rig)
		if kind == "Wood" or kind == "Stone" then
			local at = typeof(rig) == "Instance" and rig:FindFirstChild("HumanoidRootPart") or pos
			sfx.play(sounds:FindFirstChild("LoadDelivered"), at)
		end
	end)
end
