local Joints = {}

local ALIASES = {
	RightShoulder = { "RightShoulder", "Right Shoulder" },
	RightElbow = { "RightElbow" },
	RightWrist = { "RightWrist" },
	LeftShoulder = { "LeftShoulder", "Left Shoulder" },
	LeftElbow = { "LeftElbow" },
	LeftWrist = { "LeftWrist" },
	RightHip = { "RightHip", "Right Hip" },
	RightKnee = { "RightKnee" },
	LeftHip = { "LeftHip", "Left Hip" },
	LeftKnee = { "LeftKnee" },
	Waist = { "Waist", "RootJoint" },
	Neck = { "Neck" },
}
local FOLDS = {
	{ "RightElbow", "RightShoulder" },
	{ "RightWrist", "RightShoulder" },
	{ "LeftElbow", "LeftShoulder" },
	{ "LeftWrist", "LeftShoulder" },
	{ "RightKnee", "RightHip" },
	{ "LeftKnee", "LeftHip" },
}
local SAME = 1e-3

Joints.NAMES = {
	"RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "LeftWrist",
	"RightHip", "RightKnee", "LeftHip", "LeftKnee", "Waist", "Neck",
}

local rigs = {}

local function rigOf(character)
	local rig = rigs[character]
	if not rig then
		rig = { found = {}, wrote = {} }
		rigs[character] = rig
		rig.added = character.DescendantAdded:Connect(function(added)
			if added:IsA("Motor6D") then
				rig.found = {}
			end
		end)
	end
	return rig
end

local function jointOf(rig, character, name)
	local joint = rig.found[name]
	if joint == false then
		return nil
	end
	if joint and joint.Parent then
		return joint
	end
	for _, alias in ALIASES[name] do
		local found = character:FindFirstChild(alias, true)
		if found and found:IsA("Motor6D") then
			rig.found[name] = found
			return found
		end
	end
	rig.found[name] = false
	return nil
end

local function same(a, b)
	return (a.Position - b.Position).Magnitude < SAME and a.LookVector:Dot(b.LookVector) > 1 - SAME and a.UpVector:Dot(b.UpVector) > 1 - SAME
end

function Joints.fold(character, pose, share)
	local rig = rigOf(character)
	for _, pair in FOLDS do
		local child, parent = pair[1], pair[2]
		local value = pose[child]
		if value and not jointOf(rig, character, child) then
			pose[parent] = (pose[parent] or CFrame.identity) * CFrame.identity:Lerp(value, share)
			pose[child] = nil
		end
	end
	return pose
end

local function letGo(rig, keep)
	for joint, value in rig.wrote do
		if not keep[joint] then
			if joint.Parent and same(joint.Transform, value) then
				joint.Transform = CFrame.identity
			end
			rig.wrote[joint] = nil
		end
	end
end

function Joints.write(character, pose)
	local rig = rigOf(character)
	local now = {}
	for name, held in pose do
		local joint = jointOf(rig, character, name)
		if joint then
			local last = rig.wrote[joint]
			local under = if last and same(joint.Transform, last) then CFrame.identity else joint.Transform
			local rest = joint.C0.Rotation
			local value = under:Lerp(rest:Inverse() * held.value * rest, held.cover)
			joint.Transform = value
			rig.wrote[joint] = value
			now[joint] = true
		end
	end
	letGo(rig, now)
end

function Joints.release(character)
	local rig = rigs[character]
	if rig then
		letGo(rig, {})
	end
end

function Joints.prune()
	for character, rig in rigs do
		if not character:IsDescendantOf(game) then
			rig.added:Disconnect()
			rigs[character] = nil
		end
	end
end

return Joints
