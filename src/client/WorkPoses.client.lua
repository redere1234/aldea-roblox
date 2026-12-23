local rs = game:GetService("ReplicatedStorage")
local tags = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local models = rs.Assets.Models
local fx = rs.Effects.Vfx
local play = require(fx.VfxKit).play
local sparks, chips = require(fx.QuarrySparks), require(fx.ChopBits)
local sounds = game:GetService("SoundService").Sfx
local sound = require(sounds.SfxKit).play
local Motion = require(rs:WaitForChild("RebirthMotion"))

-- Tool the villager holds for each work action (foraging berries is bare-handed).
local tools = {Chop="StoneAxe", Mine="StoneHammer", Build="StoneHammer"}
-- Seconds one swing / loop of each work pose takes.
local PERIOD = {Chop=0.55, Mine=0.62, Build=0.62, Forage=0.55, Plant=0.9, Harvest=0.8}
-- Point in the loop (0..1) where the tool lands: the strike follows the arm.
-- Actions not listed here make no impact (no chips while planting or picking).
local IMPACT = {Chop=0.58, Mine=0.58, Build=0.58}
-- How the tool sits in the hand, in the hand's own space.
local GRIP = CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.rad(-25), 0, 0)
local FX_RANGE = 160 -- skip sparks and sounds for villagers this far from the camera
local BIND_RETRY = 2

-- Work poses (RebirthMotion clips): the arms and body actually move while working.
local PLANS = {
	Chop = {
		{t=0, right="pull", left="ribs", body={8}},
		{t=.3, right="up", left="ribs", body={-8}},
		{t=.45, right="up", left="ribs", body={-10}},
		{t=.58, right="lowFront", left="ribs", body={14}},
		{t=.8, right="lowFront", left="ribs", body={10}},
		{t=1, right="pull", left="ribs", body={8}},
	},
	Mine = {
		{t=0, right="pull", left="pull", body={10}},
		{t=.3, right="up", left="up", body={-10}},
		{t=.45, right="up", left="up", body={-12}},
		{t=.58, right="lowFront", left="lowFront", body={16}},
		{t=.8, right="lowFront", left="lowFront", body={12}},
		{t=1, right="pull", left="pull", body={10}},
	},
	Build = {
		{t=0, right="pull", left="ribs", body={10}},
		{t=.3, right="up", left="ribs", body={-8}},
		{t=.45, right="up", left="ribs", body={-10}},
		{t=.58, right="lowFront", left="ribs", body={16}},
		{t=.8, right="lowFront", left="ribs", body={12}},
		{t=1, right="pull", left="ribs", body={10}},
	},
	Forage = {
		{t=0, right="front", left="front", body={22}},
		{t=.4, right="lowFront", left="ribs", body={34}},
		{t=.7, right="carry", left="ribs", body={18}},
		{t=1, right="front", left="front", body={22}},
	},
	Plant = {
		{t=0, right="lowFront", left="lowFront", body={45}},
		{t=.5, right="rest", left="rest", body={65}},
		{t=.75, right="lowFront", left="lowFront", body={52}},
		{t=1, right="lowFront", left="lowFront", body={45}},
	},
	Harvest = {
		{t=0, right="lowFront", left="lowFront", body={48}},
		{t=.35, right="rest", left="rest", body={68}},
		{t=.6, right="carry", left="carry", body={30}},
		{t=1, right="lowFront", left="lowFront", body={48}},
	},
}

local states = {} -- rig -> {action, handle, model, swingStart, struck}
local clips = {} -- rig -> {set, complete, retryAt}

-- Bind the poses once per rig. If a limb hasn't streamed in yet the bind
-- fails; retry later instead of caching an empty set forever.
local function clipsFor(rig, now)
	local entry = clips[rig]
	if entry and (entry.complete or now < entry.retryAt) then
		return entry.set
	end
	local set = entry and entry.set or {}
	local complete = true
	for name, plan in pairs(PLANS) do
		if not set[name] then
			local ok, clip = pcall(Motion.bind, rig, plan)
			if ok and clip then
				set[name] = clip
			else
				complete = false
			end
		end
	end
	clips[rig] = {set = set, complete = complete, retryAt = now + BIND_RETRY}
	return set
end

-- The tool is welded to the hand, so it moves with the arm in the same frame
-- (no one-frame lag or jitter from re-pivoting it every frame).
local function attachTool(hand, name)
	local source = models:FindFirstChild(name)
	if not source then return nil end
	local model = source:Clone()
	local handle = model:FindFirstChild("Handle")
	if not handle then
		model:Destroy()
		return nil
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
			if part ~= handle then
				local wc = Instance.new("WeldConstraint")
				wc.Part0 = handle
				wc.Part1 = part
				wc.Parent = part
			end
		end
	end
	local weld = Instance.new("Weld")
	weld.Part0 = hand
	weld.Part1 = handle
	weld.C0 = GRIP
	weld.Parent = handle
	model.Parent = hand
	return model
end

local function nearCamera(pos)
	local cam = workspace.CurrentCamera
	return not cam or (cam.CFrame.Position - pos).Magnitude <= FX_RANGE
end

local function hit(rig, stone, point)
	if not nearCamera(point) then return end
	play(stone and sparks or chips, {cf = CFrame.new(point), scale = 0.8})
	sound(stone and sounds.StoneHammerStrike or sounds.StoneAxeSwing, point)
	if not stone then sound(sounds.WoodChipBurst, point) end
	local feedback = workspace:FindFirstChild("Feedback")
	if not feedback then
		feedback = Instance.new("Folder")
		feedback.Name = "Feedback"
		feedback.Parent = workspace
	end
	local moment = stone and "QuarrySparks" or "ChopBits"
	feedback:SetAttribute("LastMoment", moment)
	rig:SetAttribute("LastToolImpact", moment)
end

-- Where the tool lands: just short of the thing being worked (WorkAt),
-- else in front of the hand.
local function impactPoint(rig, hand, root)
	local at = rig:GetAttribute("WorkAt")
	if typeof(at) == "Vector3" then
		local target = Vector3.new(at.X, hand.Position.Y - 1, at.Z)
		local toward = target - hand.Position
		if toward.Magnitude > 2 then
			return hand.Position + toward.Unit * 1.6
		end
		return target
	end
	return hand.Position + root.CFrame.LookVector * 1.4
end

local function stopPose(state)
	if state.handle then
		state.handle:stop()
		state.handle = nil
	end
	state.action = nil
	state.swingStart = nil
	state.struck = nil
end

local function update(rig, now)
	local hand = rig:FindFirstChild("RightHand")
	local root = rig:FindFirstChild("HumanoidRootPart")
	if not hand or not root then return end
	local load = rig:GetAttribute("Carrying") or ""
	local action = rig:GetAttribute("Action") or ""
	-- A wood/stone/food load keeps the hands busy; the builder carries his crate
	-- on the back, so his Build action still plays.
	if (load ~= "" and load ~= "Build") or rig:GetAttribute("GatherProgress") == nil then
		action = ""
	end
	local state = states[rig]
	if not state then
		state = {}
		states[rig] = state
	end

	-- Work pose.
	local clip = clipsFor(rig, now)[action]
	if clip then
		if state.action ~= action then
			stopPose(state)
			local period = PERIOD[action] or 0.6
			state.handle = clip:play(period, {looped = true, fade = 0.12})
			state.action = action
			-- The swing clock starts with the clip, so strikes line up with it.
			state.swingStart = now
			state.struck = -1
		end
	elseif state.action then
		stopPose(state)
	end

	-- Tool in the hand.
	local name = clip and tools[action] or nil
	if state.model and (state.model.Name ~= (name or "") or state.model.Parent ~= hand) then
		state.model:Destroy()
		state.model = nil
	end
	if name and not state.model then
		state.model = attachTool(hand, name)
	end

	-- One impact per swing, when the tool comes down.
	local impactAt = clip and IMPACT[action]
	if impactAt and state.swingStart then
		local period = PERIOD[action] or 0.6
		local loops = (now - state.swingStart) / period
		local cycle = math.floor(loops)
		if loops - cycle >= impactAt and cycle ~= state.struck then
			state.struck = cycle
			local stone = action == "Mine" or action == "Build"
			hit(rig, stone, impactPoint(rig, hand, root))
		end
	end
end

local function cleanup(rig)
	local state = states[rig]
	if state then
		stopPose(state)
		if state.model then state.model:Destroy() end
		states[rig] = nil
	end
	local entry = clips[rig]
	if entry then
		for _, clip in pairs(entry.set) do
			if type(clip) == "table" and clip.destroy then
				pcall(clip.destroy, clip)
			end
		end
		clips[rig] = nil
	end
end

tags:GetInstanceRemovedSignal("Worker"):Connect(cleanup)

RunService.RenderStepped:Connect(function()
	local now = time()
	for _, rig in tags:GetTagged("Worker") do
		if rig:IsDescendantOf(workspace) then
			local ok, err = pcall(update, rig, now)
			if not ok then warn("[WorkPose]", rig.Name, err) end
		end
	end
end)
