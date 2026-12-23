local players=game:GetService("Players")
local function sky(character)
	local humanoid=character:WaitForChild("Humanoid",10)
	if not humanoid then return end
	humanoid.RequiresNeck=false
	humanoid.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
	humanoid.JumpPower=0
	humanoid.JumpHeight=0
	local function strip(obj)
		if obj:IsA("BasePart") then
			-- Preserve normal rig movement and ground contact under the sky camera.
			obj.CanTouch=false
			if not obj.CanCollide then obj.CanQuery=false end
			obj.Transparency=1
		elseif obj:IsA("Decal") then obj.Transparency=1 end
	end
	character.DescendantAdded:Connect(strip)
	for _,obj in character:GetDescendants() do strip(obj) end
end
local function join(player)
	player.CharacterAdded:Connect(sky)
	if player.Character then sky(player.Character) end
end
players.PlayerAdded:Connect(join)
for _,player in players:GetPlayers() do task.spawn(join,player) end
