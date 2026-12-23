-- Keep the generated spawn point, with the meadow itself underfoot.
local spawnPoint = game:GetService("Workspace"):WaitForChild("Map"):WaitForChild("Meadow"):WaitForChild("SpawnLocation")
local function clearPad(item)
	if item:IsA("BasePart") then
		item.Transparency = 1
		item.CanCollide = false
		item.CanQuery = false
		item.CastShadow = false
	elseif item:IsA("SurfaceGui") then
		item.Enabled = false
	end
end

clearPad(spawnPoint)
for _, item in spawnPoint:GetDescendants() do
	clearPad(item)
end
