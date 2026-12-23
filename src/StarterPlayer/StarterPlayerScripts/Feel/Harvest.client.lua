local rs=game:GetService("ReplicatedStorage")
local sounds=game:GetService("SoundService"):WaitForChild("Sfx")
local effects=rs:WaitForChild("Effects"):WaitForChild("Vfx")
local sound=require(sounds.SfxKit)
local vfx=require(effects.VfxKit)
local frames = game:GetService("RunService").RenderStepped
local feedback = workspace:FindFirstChild("Feedback") or Instance.new("Folder")
feedback.Name = "Feedback"
feedback.Parent = workspace
local meadow = workspace:WaitForChild("Map"):WaitForChild("Meadow")
local trees = {}
local function prepare(part)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
end

-- HarvestNode arrives after the server removes the standing model.
local function cache(tree)
	if tree:IsA("Model") and tree.Name:match("^Grove%d+$") then
		local pivot = tree:GetPivot().Position
		trees[tree.Name] = {base = Vector3.new(pivot.X,0,pivot.Z), model = tree:Clone()}
	end
end
for _,tree in meadow:GetChildren() do cache(tree) end
meadow.ChildAdded:Connect(cache)

local function animate(duration, draw)
	local elapsed = 0
	draw(0)
	while elapsed < duration do
		elapsed += frames:Wait()
		draw(math.min(1,elapsed/duration))
	end
end

local function fell(pos)
	local target
	for _,entry in trees do
		if (entry.base - Vector3.new(pos.X,0,pos.Z)).Magnitude < 1 then
			target = entry
			break
		end
	end
	if not target then return end
	-- The cached copy is used up here; it is cached again when the server puts the tree back.
	for name,entry in trees do
		if entry == target then trees[name] = nil break end
	end
	local tree = target.model
	local base = CFrame.new(target.base)
	local offset = base:ToObjectSpace(tree:GetPivot())
	for _,part in tree:GetDescendants() do
		if part:IsA("BasePart") then prepare(part) end
	end
	tree.Name = "Fallen"..tree.Name
	tree.Parent = feedback
	local impact = false
	local leaves = require(effects.FellingLeaves)
	animate(.96,function(t)
		local u = math.min(t/.85,1)
		local bounce = math.sin(math.max(0,t-.85)*math.pi/.15)
		local angle = 1.48*(.18*u + .82*u*u) - .065*bounce
		local hinge = base*CFrame.new(0,math.sin(angle)*1.15,0)*CFrame.Angles(0,.28,0)*CFrame.Angles(0,0,-angle)*CFrame.Angles(0,-.28,0)
		tree:PivotTo(hinge*offset)
		if not impact and u >= .93 then
			impact = true
			sound.play(sounds:FindFirstChild("TreeFall"),pos)
			for _,height in {9,16,21} do
				vfx.play(leaves,{cf=hinge*CFrame.new(0,height,0),scale=2.4})
			end
		end
	end)
	feedback:SetAttribute("LastMoment","TreeFall")
	-- The felled tree lies for a moment, then is cleared away.
	task.wait(1.2)
	animate(.5,function(t)
		for _,part in tree:GetDescendants() do
			if part:IsA("BasePart") then part.Transparency = t end
		end
	end)
	tree:Destroy()
end

local function crumble(pos)
	local pile = rs.Assets.Models.Quarry:Clone()
	pile.Name = "Pebbles"
	local chips = {}
	local base = Vector3.new(pos.X,0,pos.Z)
	for _,part in pile:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		prepare(part)
		local i = #chips+1
		local a = i*2.4
		local r = 1.3 + (i%5)*.88
		local size = .55 + (i%4)*.21
		local final = Vector3.new(size,size*.62,size*.84)
		table.insert(chips,{part=part,start=base+part.Position*1.4,full=part.Size*1.4,
			finish=base+Vector3.new(math.cos(a)*r,final.Y/2,math.sin(a)*r*.76),
			size=final,angle=a,delay=(i%4)*.05})
	end
	pile.Parent = feedback
	animate(.88,function(t)
		for _,chip in chips do
			local u = math.clamp((t-chip.delay)/.85,0,1)
			local s = math.min(1,u*1.25)
			local p = chip.start:Lerp(chip.finish,s)
			local y = chip.start.Y*(1-s*s)+chip.finish.Y*s*s+math.sin(s*math.pi)*1.35
				+ .38*math.sin(math.max(0,u-.8)*5*math.pi)
			chip.part.Size = chip.full:Lerp(chip.size,math.min(1,s*1.6))
			chip.part.CFrame = CFrame.new(p.X,y,p.Z)*CFrame.Angles(math.pi*2*s,chip.angle*s,0)
		end
	end)
	feedback:SetAttribute("LastMoment","StoneCrumble")
end

rs:WaitForChild("GameEvents"):WaitForChild("HarvestNode").OnClientEvent:Connect(function(_,pos,k)
	if typeof(pos) ~= "Vector3" then return end
	sound.play(sounds:FindFirstChild("Harvest"..tostring(k)),pos)
	if k=="Wood" then fell(pos) return end
	if k=="Stone" then sound.play(sounds:FindFirstChild("ResourceDepleted"),pos) end
	vfx.play(require(k=="Food" and effects.HarvestSpark or effects.DepletionDust),{cf=CFrame.new(pos)})
	if k=="Stone" then crumble(pos) end
end)
