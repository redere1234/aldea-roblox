local function turn(pitch, yaw, roll)
	return CFrame.fromEulerAnglesYXZ(math.rad(pitch), math.rad(yaw or 0), math.rad(roll or 0))
end

local function left(pitch, yaw, roll)
	return turn(pitch, -(yaw or 0), -(roll or 0))
end

local REST = CFrame.identity

local function rested(names)
	local out = {}
	for _, name in names do
		out[name] = REST
	end
	return out
end

local ARMS = { "Waist", "Neck", "RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "LeftWrist" }

local HOLD = {
	Waist = turn(-6), Neck = turn(-8),
	RightShoulder = turn(68, 0, 8), RightElbow = turn(38), RightWrist = turn(-10),
	LeftShoulder = left(68, 0, 8), LeftElbow = turn(38), LeftWrist = turn(-10),
}
local SET_DOWN = {
	Waist = turn(-26), Neck = turn(-18),
	RightShoulder = turn(52, 0, 6), RightElbow = turn(10), RightWrist = turn(-22),
	LeftShoulder = left(52, 0, 6), LeftElbow = turn(10), LeftWrist = turn(-22),
}
local REACH = {
	Waist = turn(-18), Neck = turn(-12),
	RightShoulder = turn(64, 0, 6), RightElbow = turn(8), RightWrist = turn(-8),
	LeftShoulder = left(64, 0, 6), LeftElbow = turn(8), LeftWrist = turn(-8),
}

local Clips = {
	Place = {
		length = 0.62,
		fold = 0.4,
		keys = {
			{ time = 0, joints = rested(ARMS) },
			{ time = 0.14, ease = "Sine", direction = "Out", joints = HOLD },
			{ time = 0.34, ease = "Quad", direction = "InOut", joints = SET_DOWN },
			{ time = 0.42, joints = { RightWrist = turn(-4), LeftWrist = turn(-4) } },
			{ time = 0.62, ease = "Sine", direction = "InOut", joints = rested(ARMS) },
		},
	},
	Remove = {
		length = 0.7,
		fold = 0.4,
		keys = {
			{ time = 0, joints = rested(ARMS) },
			{ time = 0.18, ease = "Sine", direction = "Out", joints = REACH },
			{ time = 0.28, joints = { RightElbow = turn(22), LeftElbow = turn(22) } },
			{ time = 0.46, ease = "Back", direction = "Out", joints = { Waist = turn(4), Neck = turn(-4), RightShoulder = turn(40, 0, 10), RightElbow = turn(85), LeftShoulder = left(40, 0, 10), LeftElbow = turn(85) } },
			{ time = 0.7, ease = "Sine", direction = "InOut", joints = rested(ARMS) },
		},
	},
}

return Clips
