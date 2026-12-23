-- Installed by the Merge Desk in every save that holds one of 3D Models' templates. When the game runs:
-- - Each copy of a library model Map placed (a Model under Workspace.Map with Library = "<slug>") wears what
--   3D Models' template expanding it adds (its root's Expands = "<slug>", that model its child): the rest of
--   the template, as the copy's child <Name>, carried by a part both have, so it stands, turns and scales as the copy.
-- - Map's marks (a part under Workspace.Map with the attribute Template) get a copy of the saved
--   template, in Workspace.Map.Placed.<Name>.<mark>: its drawn bottom rests on the ground under the
--   mark (or on the mark's bottom face when nothing solid is there), centred on the mark and turned
--   as it is about Y, whatever the template's size or pivot. Scale on a mark scales its copy.
-- - What Features' scripts spawn for one (a part elsewhere in Workspace, not in a Model, with
--   Template = "<Name>" or a tag naming the template, its name or its plural) is dressed: a copy, the
--   part's child <Name>, centred on it, follows it and shows while it does. The part keeps its
--   scripts, tags, attributes and touches; it reads Transparency 0.999 while shown. A template with a
--   Humanoid moves itself, so Features clones it instead.
-- - A rig walks as a Roblox character does: each Humanoid in Workspace no player owns, on an unanchored
--   root and with no Animate of its own, plays Roblox's default idle, and its walk while Running reports a
--   speed, scaled to it as Animate scales a player's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")

local ATTR = "Template"
local EXPANDS = "Expands"
local LIBRARY = "Library"
local LOOK = "PlaceTemplatesLook"
local SCALE = "Scale"
local REACH = 2
-- A dressed part's own Transparency while shown: drawn as nothing, yet a script's write of 1 still
-- changes it, so a hide is seen.
local SHOWN = 0.999

local folders = {}
local assets = ReplicatedStorage:FindFirstChild("Assets")
local models = assets and assets:FindFirstChild("Models")
if models then
	table.insert(folders, models)
end
local serverModels = ServerStorage:FindFirstChild("Models")
if serverModels then
	table.insert(folders, serverModels)
end
if #folders == 0 then
	return
end

-- A Folder groups templates; a part inside a template is never one.
local function findIn(folder, name)
	for _, child in folder:GetChildren() do
		if child.Name == name and child:IsA("PVInstance") then
			return child
		end
		if child:IsA("Folder") then
			local found = findIn(child, name)
			if found then
				return found
			end
		end
	end
	return nil
end

local known = {}
local function templateNamed(name)
	if known[name] == nil then
		local template = false
		for _, folder in folders do
			template = findIn(folder, name) or false
			if template then
				break
			end
		end
		known[name] = template
	end
	return known[name] or nil
end

local rigged = {}
local function isRig(template)
	if rigged[template.Name] == nil then
		rigged[template.Name] = false
		for _, inst in template:GetDescendants() do
			if inst:IsA("Humanoid") then
				rigged[template.Name] = true
				break
			end
		end
	end
	return rigged[template.Name]
end

-- A tag's thing, as the Director names models: Lamps → Lamp, Boxes → Box, Berries → Berry (Pies → Pie
-- is tried too).
local function singular(tag)
	if tag:sub(-3) == "ies" then
		return tag:sub(1, -4) .. "y"
	end
	for _, ending in { "xes", "ches", "shes", "sses" } do
		if tag:sub(-#ending) == ending then
			return tag:sub(1, -3)
		end
	end
	if tag:sub(-1) == "s" and tag:sub(-2, -2) ~= "s" then
		return tag:sub(1, -2)
	end
	return tag
end

-- A part's world-axis box.
local function extentsOf(part)
	local cf, half = part.CFrame, part.Size / 2
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local function axis(a, b, c)
		return math.abs(a) * half.X + math.abs(b) * half.Y + math.abs(c) * half.Z
	end
	local e = Vector3.new(axis(r.X, u.X, l.X), axis(r.Y, u.Y, l.Y), axis(r.Z, u.Z, l.Z))
	return cf.Position - e, cf.Position + e
end

-- What a copy draws, as one world-axis box: its parts that show (all of them when none does), so an
-- invisible hitbox or footing never lifts or sinks it. The pivot plays no part: a Model saved
-- without one pivots at its box's centre.
local function boundsOf(inst)
	local parts = if inst:IsA("BasePart") then { inst } else {}
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	local shown = {}
	for _, part in parts do
		if part.Transparency < 1 then
			table.insert(shown, part)
		end
	end
	if #shown == 0 then
		shown = parts
	end
	local lo, hi
	for _, part in shown do
		local a, b = extentsOf(part)
		lo = if lo then Vector3.new(math.min(lo.X, a.X), math.min(lo.Y, a.Y), math.min(lo.Z, a.Z)) else a
		hi = if hi then Vector3.new(math.max(hi.X, b.X), math.max(hi.Y, b.Y), math.max(hi.Z, b.Z)) else b
	end
	return lo, hi
end

-- Moves a copy so the point `from` of it (in the template's own frame) lands on `to`, turned only
-- as `facing` is about Y.
local function stand(copy, from, to, facing)
	local _, yaw = facing:ToOrientation()
	local move = CFrame.new(to) * CFrame.Angles(0, yaw, 0) * CFrame.new(-from)
	copy:PivotTo(move * copy:GetPivot())
end

-- The ground under a mark: the first solid surface straight down from its top, past its bottom by
-- REACH at most, or its bottom face. Marks and placed copies are no ground.
local function groundUnder(mark, ignore)
	local lo, hi = extentsOf(mark)
	local at = mark.CFrame.Position
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local hit = workspace:Raycast(Vector3.new(at.X, hi.Y, at.Z), Vector3.new(0, lo.Y - hi.Y - REACH, 0), params)
	return Vector3.new(at.X, if hit then hit.Position.Y else lo.Y, at.Z)
end

local map = workspace:FindFirstChild("Map")

-- 3D Models' expansions of the library models Map placed, the first template by name for each slug. Runs before Map's
-- marks are filled, so a copy of an expansion standing on a mark is never dressed again.
local function expansions()
	local found = {}
	local function collect(folder)
		for _, child in folder:GetChildren() do
			if child:IsA("Folder") then
				collect(child)
			elseif child:IsA("Model") then
				table.insert(found, child)
			end
		end
	end
	for _, folder in folders do
		collect(folder)
	end
	table.sort(found, function(a, b)
		return a.Name < b.Name
	end)
	local byslug = {}
	for _, template in found do
		local slug = template:GetAttribute(EXPANDS)
		if type(slug) == "string" and not byslug[slug] then
			for _, child in template:GetChildren() do
				if child:IsA("Model") and child:GetAttribute(LIBRARY) == slug then
					byslug[slug] = { template = template, base = child }
					break
				end
			end
		end
	end
	return byslug
end

-- Map's copy carries the rest of the template by a part it shares with the template's library model, by name: Map's
-- copy has no pivot of its own to go by, and a library model's part names are unique within it.
local function expand(copy, e)
	local anchor, there
	for _, part in e.base:GetDescendants() do
		local found = part:IsA("BasePart") and copy:FindFirstChild(part.Name, true)
		if found and found:IsA("BasePart") then
			anchor, there = part, found
			break
		end
	end
	if not anchor then
		return false
	end
	-- layout() scales a copy whole, so any part's size gives its scale.
	local scale = there.Size.Magnitude / anchor.Size.Magnitude
	local added = Instance.new("Model")
	added.Name = e.template.Name
	for _, child in e.template:GetChildren() do
		if child ~= e.base then
			child:Clone().Parent = added
		end
	end
	for _, inst in added:GetDescendants() do
		for _, tag in inst:GetTags() do
			inst:RemoveTag(tag)
		end
		inst:SetAttribute(ATTR, nil)
		if inst:IsA("BasePart") then
			local rel = anchor.CFrame:ToObjectSpace(inst.CFrame)
			inst.CFrame = there.CFrame * CFrame.new(rel.Position * scale) * (rel - rel.Position)
			inst.Size *= scale
			inst.Anchored = true
		elseif
			inst:IsA("JointInstance")
			or inst:IsA("Constraint")
			or inst:IsA("WeldConstraint")
			or inst:IsA("NoCollisionConstraint")
			or inst:IsA("LuaSourceContainer")
		then
			inst:Destroy()
		end
	end
	added:SetAttribute(LOOK, 0)
	added.Parent = copy
	return true
end

local byslug = if map then expansions() else {}
if map and next(byslug) then
	local worn = {}
	for _, copy in map:GetDescendants() do
		local slug = copy:IsA("Model") and copy:GetAttribute(LIBRARY)
		local e = type(slug) == "string" and byslug[slug]
		if e and expand(copy, e) and not worn[slug] then
			worn[slug] = true
			print(("PlaceTemplates: %s wears %s, as does each copy of the library model %s"):format(copy:GetFullName(), e.template.Name, slug))
		end
	end
end

-- Map's marks.
if map then
	local placed = Instance.new("Folder")
	placed.Name = "Placed"
	local marks = {}
	local ignore = { placed }
	for _, mark in map:GetDescendants() do
		if mark:IsA("BasePart") and type(mark:GetAttribute(ATTR)) == "string" then
			table.insert(marks, mark)
			table.insert(ignore, mark)
		end
	end
	local missing = {}
	for _, mark in marks do
		local name = mark:GetAttribute(ATTR)
		local template = templateNamed(name)
		local copy = template and template:Clone()
		if copy then
			local group = placed:FindFirstChild(name)
			if not group then
				group = Instance.new("Folder")
				group.Name = name
				group.Parent = placed
			end
			copy.Name = mark.Name
			local scale = mark:GetAttribute(SCALE)
			if type(scale) == "number" and scale > 0 and scale ~= 1 then
				if copy:IsA("Model") then
					copy:ScaleTo(copy:GetScale() * scale)
				elseif copy:IsA("BasePart") then
					copy.Size *= scale
				end
			end
			local lo, hi = boundsOf(copy)
			-- A mark's front is its +Z, a rig's its root's LookVector (-Z), as on every Roblox character.
			local facing = if isRig(template) then mark.CFrame * CFrame.Angles(0, math.pi, 0) else mark.CFrame
			if lo then
				stand(copy, Vector3.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2), groundUnder(mark, ignore), facing)
			else
				copy:PivotTo(mark.CFrame)
			end
			copy.Parent = group
		elseif not missing[name] then
			missing[name] = true
			warn(("PlaceTemplates: no saved template %s for Map's marks"):format(name))
		end
	end
	if #placed:GetChildren() > 0 then
		placed.Parent = map
	end
end

-- What Features' scripts spawn.
local function templateFor(part)
	local names = {}
	local named = part:GetAttribute(ATTR)
	if type(named) == "string" then
		names = { named }
	else
		for _, tag in part:GetTags() do
			table.insert(names, tag)
			table.insert(names, singular(tag))
			if tag:sub(-3) == "ies" then
				table.insert(names, tag:sub(1, -2))
			end
		end
	end
	for _, name in names do
		local template = templateNamed(name)
		if template and not isRig(template) then
			return template
		end
	end
	return nil
end

local function wanted(part)
	if not part:IsA("BasePart") or part:IsA("Terrain") or part:GetAttribute(LOOK) ~= nil then
		return false
	end
	local node = part.Parent
	while node and node ~= workspace do
		if node:IsA("Model") or node:GetAttribute(LOOK) ~= nil then
			return false
		end
		if node.Parent == workspace and (node.Name == "Map" or node.Name == "ModelShowcase") then
			return false
		end
		node = node.Parent
	end
	return node ~= nil
end

-- Keyed by the copy's LOOK number, not the part: a copy of a dressed part brings a copy along.
local dressed = {}
local byLook = {}
local looks = 0
local announced = {}

local function sync(entry, value)
	for _, look in entry.parts do
		look.part.Transparency = 1 - (1 - look.own) * (1 - value)
	end
	if value < 1 then
		entry.part.Transparency = SHOWN
	end
end

local function dress(part)
	if not wanted(part) then
		return
	end
	for _, child in part:GetChildren() do
		local id = child:GetAttribute(LOOK)
		if id ~= nil then
			local entry = byLook[id]
			if entry and entry.part == part then
				return
			end
			child:Destroy()
		end
	end
	local template = templateFor(part)
	if not template then
		return
	end
	local copy = template:Clone()
	copy.Name = template.Name
	looks += 1
	copy:SetAttribute(LOOK, looks)
	local entry = { id = looks, part = part, copy = copy, parts = {} }
	local insts = copy:GetDescendants()
	table.insert(insts, copy)
	for _, inst in insts do
		for _, tag in inst:GetTags() do
			inst:RemoveTag(tag)
		end
		inst:SetAttribute(ATTR, nil)
		if inst:IsA("BasePart") then
			inst.Anchored = true
			inst.CanCollide = false
			inst.CanTouch = false
			inst.CanQuery = false
			table.insert(entry.parts, { part = inst, own = inst.Transparency, color = inst.Color })
		elseif
			inst:IsA("JointInstance")
			or inst:IsA("Constraint")
			or inst:IsA("WeldConstraint")
			or inst:IsA("NoCollisionConstraint")
			or inst:IsA("LuaSourceContainer")
		then
			inst:Destroy()
		end
	end
	-- Centred on the part, upright, turned only as it is about Y: a Cylinder part lies on its side.
	local at = part.CFrame
	local lo, hi = boundsOf(copy)
	stand(copy, if lo then (lo + hi) / 2 else copy:GetPivot().Position, at.Position, at)
	entry.offset = at:ToObjectSpace(copy:GetPivot())
	entry.seen = at
	local value = part.Transparency
	sync(entry, if math.abs(value - SHOWN) < 1e-4 then 0 else value)
	copy.Parent = part
	byLook[looks] = entry
	table.insert(dressed, entry)
	entry.changed = part:GetPropertyChangedSignal("Transparency"):Connect(function()
		local now = part.Transparency
		-- Our own write, read back as a float.
		if math.abs(now - SHOWN) >= 1e-4 then
			sync(entry, now)
		end
	end)
	local first = part.Color
	entry.recolored = part:GetPropertyChangedSignal("Color"):Connect(function()
		local now = part.Color
		for _, look in entry.parts do
			look.part.Color = if now == first then look.color else now
		end
	end)
	if not announced[template.Name] then
		announced[template.Name] = true
		print(("PlaceTemplates: %s wears the saved %s, as does each part like it"):format(part:GetFullName(), template.Name))
	end
end

for _, inst in workspace:GetDescendants() do
	dress(inst)
end
-- Deferred: a script tags a part or names its template just after parenting it.
workspace.DescendantAdded:Connect(function(inst)
	if inst:IsA("BasePart") then
		task.defer(dress, inst)
	end
end)
RunService.Heartbeat:Connect(function()
	for i = #dressed, 1, -1 do
		local entry = dressed[i]
		if entry.copy.Parent ~= entry.part then
			-- The copy was taken off: the part shows itself again.
			table.remove(dressed, i)
			byLook[entry.id] = nil
			entry.changed:Disconnect()
			entry.recolored:Disconnect()
			if math.abs(entry.part.Transparency - SHOWN) < 1e-4 then
				entry.part.Transparency = 0
			end
		elseif entry.part.CFrame ~= entry.seen then
			entry.seen = entry.part.CFrame
			entry.copy:PivotTo(entry.seen * entry.offset)
		end
	end
end)

-- Rigs walk: Roblox's default idle and walk by rig type (an R15 at walking speed runs), and the speed at
-- which the walk plays at 1, as the default Animate scripts set it.
local Players = game:GetService("Players")
local WALKS = {
	R6 = { idle = "rbxassetid://180435571", walk = "rbxassetid://180426354", speed = 14.5 },
	R15 = { idle = "rbxassetid://507766666", walk = "rbxassetid://507767714", speed = 16 },
}
-- A rig moved within Workspace is added again, and keeps the tracks it has.
local animated = setmetatable({}, { __mode = "k" })
local function animate(humanoid)
	local rig = humanoid.Parent
	if animated[humanoid] or not (rig and rig:IsA("Model")) or rig:FindFirstChild("Animate") then
		return
	end
	local root = rig:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) or root.Anchored or Players:GetPlayerFromCharacter(rig) then
		return
	end
	animated[humanoid] = true
	local walks = WALKS[humanoid.RigType.Name]
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local function track(id)
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		return animator:LoadAnimation(animation)
	end
	local idle, walk = track(walks.idle), track(walks.walk)
	idle:Play()
	humanoid.Running:Connect(function(speed)
		if speed > 0.5 then
			if not walk.IsPlaying then
				idle:Stop(0.1)
				walk:Play(0.1)
			end
			walk:AdjustSpeed(speed / walks.speed)
		elseif walk.IsPlaying then
			walk:Stop(0.1)
			idle:Play(0.1)
		end
	end)
end
for _, inst in workspace:GetDescendants() do
	if inst:IsA("Humanoid") then
		task.defer(animate, inst)
	end
end
-- Deferred: Features' script places and names a rig just after parenting it, and a player's character
-- is its Character only once it is in Workspace.
workspace.DescendantAdded:Connect(function(inst)
	if inst:IsA("Humanoid") then
		task.defer(animate, inst)
	end
end)
