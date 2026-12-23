local rs=game:GetService("ReplicatedStorage")
local events=rs:WaitForChild("GameEvents")
local sounds=game:GetService("SoundService"):WaitForChild("Sfx")
local effects=rs:WaitForChild("Effects"):WaitForChild("Vfx")
local sfx=require(sounds.SfxKit)
local vfx=require(effects.VfxKit)
events:WaitForChild("WorkerAssign").OnClientEvent:Connect(function(worker,job)
	local order=sounds:FindFirstChild(tostring(job).."OrderGiven")
	-- The rig may not have streamed in on this client: play the order flat then.
	local root=typeof(worker)=="Instance" and worker:FindFirstChild("HumanoidRootPart") or nil
	if order then
		sfx.play(order,root)
	else
		sfx.play(sounds:FindFirstChild("WorkerAssign"))
	end
end)
for name,look in pairs({ResourceGathered="HarvestSpark",BuildingOrdered="SiteDust",BuildingComplete="SiteDust",VillageAdvance="VillageFestival"}) do
	events:WaitForChild(name).OnClientEvent:Connect(function(_,pos)
		if typeof(pos)~="Vector3" then return end
		if name=="BuildingOrdered" then sfx.play(sounds:FindFirstChild("BuildingOrdered"),pos) end
		vfx.play(require(effects[look]),{cf=CFrame.new(pos)})
	end)
end
