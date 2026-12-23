local build = require(game:GetService("ServerScriptService").Kits.Build.Build)
local gameplay = workspace:WaitForChild("Gameplay")
local players = game:GetService("Players")
local original = {}
-- The distant landscape meshes have bounding boxes spanning the village.
-- Meadow's separate Collision and Bounds parts provide the playable ground.
local far = workspace.Map.Meadow:FindFirstChild("Far")
for _,index in {6,7,10,11} do
	local mesh = far and far:FindFirstChild("Far"..index)
	if mesh then mesh.CanCollide = false end
end
for _,kind in {"House","Farm"} do
	original[kind] = gameplay["GP_"..kind].CFrame
end

build.Placed:Connect(function(player, body, kind)
	player:SetAttribute("Building", false)
	if not original[kind] then return end -- only House and Farm are village lots
	local spot = body:GetAttribute("Spot")
	if typeof(spot) ~= "Vector3" then return end
	-- Village supplies the frame and the completed model. Keep the kit's
	-- footprint occupied throughout delivery, including between stages.
	body:ClearAllChildren()
	if player:GetAttribute(kind) ~= "Empty" then return end
	local floor = Instance.new("Part")
	floor.Name = "Footprint"
	floor.Anchored = true
	floor.Transparency = 1
	floor.Size = Vector3.new(20, .5, 20)
	floor.Position = spot + Vector3.new(0,.25,0)
	floor.Parent = body
	local turn = tonumber(body:GetAttribute("Turn")) or 0
	gameplay["GP_"..kind].CFrame = CFrame.new(spot)*CFrame.Angles(0,turn*math.pi/2,0)
	-- Village orders the site when this attribute changes; a lot placed on the
	-- same spot as the last one would not change it, so clear it first.
	player:SetAttribute(kind.."Spot",nil)
	player:SetAttribute(kind.."Spot",spot)
end)

players.PlayerRemoving:Connect(function(player)
	for kind,position in original do
		if player:GetAttribute(kind.."Spot") then
			gameplay["GP_"..kind].CFrame = position
		end
	end
end)
