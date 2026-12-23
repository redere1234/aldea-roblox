-- VillageHallPassable: the town hall's dressed copy traps villagers.
--
-- The hall stands on the Storehouse mark (0,-45), right between the camp
-- and the Stone quarry, and its template parts are collidable, so the
-- Stone worker walks into the hall's walls and gets stuck there (Stone
-- stayed 0 while Wood and Food arrived). VillagerNav only routes around
-- Template parts under Gameplay, and its grid smoothing can still cut
-- corners across the hall, so routing alone never guaranteed arrival.
-- This script makes the hall's and the quarry rocks' dressed copies
-- non-collidable: villagers walk through the hall's open frame instead of
-- being stopped by its walls and piers, which is what the direct routes
-- need. The buildings still render exactly as before.
local map = workspace:WaitForChild("Map")

local function calm(copy)
	if copy:IsA("BasePart") then
		copy.CanCollide = false
	end
	for _, d in ipairs(copy:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false
		end
	end
end

local function watch(folder)
	for _, copy in ipairs(folder:GetChildren()) do
		calm(copy)
	end
	folder.ChildAdded:Connect(calm)
end

local WATCHED = { CouncilHall = true, Quarry = true }
local watched = {}

local function watchOnce(folder)
	if WATCHED[folder.Name] and not watched[folder] then
		watched[folder] = true
		watch(folder)
	end
end

local function ready(placed)
	-- The hall and quarry folders can be added after Placed itself.
	for _, folder in ipairs(placed:GetChildren()) do
		watchOnce(folder)
	end
	placed.ChildAdded:Connect(watchOnce)
end

local placed = map:FindFirstChild("Placed")
if placed then
	ready(placed)
else
	local added
	added = map.ChildAdded:Connect(function(child)
		if child.Name == "Placed" then
			added:Disconnect()
			task.defer(ready, child)
		end
	end)
end
