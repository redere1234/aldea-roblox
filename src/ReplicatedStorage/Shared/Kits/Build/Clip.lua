local Clip = {}

local EASES = {
	Linear = function(a)
		return a
	end,
	Sine = function(a)
		return 1 - math.cos(a * math.pi / 2)
	end,
	Quad = function(a)
		return a * a
	end,
	Cubic = function(a)
		return a * a * a
	end,
	Back = function(a)
		return a * a * (2.70158 * a - 1.70158)
	end,
}

local DIRECTIONS = {
	In = function(ease, a)
		return ease(a)
	end,
	Out = function(ease, a)
		return 1 - ease(1 - a)
	end,
	InOut = function(ease, a)
		return if a < 0.5 then ease(2 * a) / 2 else 1 - ease(2 - 2 * a) / 2
	end,
}

local compiled = setmetatable({}, { __mode = "k" })

local function checkKey(key, index, length, at, joints)
	local where = `{at} key {index}`
	if type(key) ~= "table" or type(key.time) ~= "number" or key.time < 0 or key.time > length then
		error(`Build clips: {where} needs a time from 0 to the clip's length {length}`, 0)
	end
	if key.ease ~= nil and not EASES[key.ease] then
		error(`Build clips: {where} has ease "{key.ease}", which is not one of Linear, Sine, Quad, Cubic, Back`, 0)
	end
	if key.direction ~= nil and not DIRECTIONS[key.direction] then
		error(`Build clips: {where} has direction "{key.direction}", which is not In, Out or InOut`, 0)
	end
	if type(key.joints) ~= "table" then
		error(`Build clips: {where} needs joints, a table of joint name to CFrame`, 0)
	end
	for joint, value in key.joints do
		if not table.find(joints, joint) then
			error(`Build clips: {where} names the joint {joint}, which is not one of {table.concat(joints, ", ")}`, 0)
		end
		if typeof(value) ~= "CFrame" then
			error(`Build clips: {where} joint {joint} is not a CFrame`, 0)
		end
	end
end

function Clip.compile(clip, at, joints)
	if type(clip) ~= "table" or type(clip.length) ~= "number" or clip.length <= 0 or type(clip.keys) ~= "table" then
		error(`Build clips: {at} needs a length above 0 and a list of keys`, 0)
	end
	if clip.fold ~= nil and (type(clip.fold) ~= "number" or clip.fold < 0 or clip.fold > 1) then
		error(`Build clips: {at} fold is a share from 0 to 1`, 0)
	end
	local tracks = {}
	local last = -1
	for index, key in clip.keys do
		checkKey(key, index, clip.length, at, joints)
		if key.time < last then
			error(`Build clips: {at} key {index} comes before the key ahead of it`, 0)
		end
		last = key.time
		for joint, value in key.joints do
			tracks[joint] = tracks[joint] or {}
			table.insert(tracks[joint], {
				time = key.time,
				value = value,
				ease = EASES[key.ease or "Linear"],
				direction = DIRECTIONS[key.direction or "In"],
			})
		end
	end
	compiled[clip] = tracks
	return tracks
end

local function sampleTrack(track, t)
	if t <= track[1].time then
		return track[1].value
	end
	for index = 1, #track - 1 do
		local from, to = track[index], track[index + 1]
		if t < to.time then
			local alpha = (t - from.time) / (to.time - from.time)
			return from.value:Lerp(to.value, from.direction(from.ease, alpha))
		end
	end
	return track[#track].value
end

function Clip.sample(clip, t)
	local tracks = compiled[clip]
	t = if clip.loop then t % clip.length else math.clamp(t, 0, clip.length)
	local pose = {}
	for joint, track in tracks do
		pose[joint] = sampleTrack(track, t)
	end
	return pose
end

function Clip.layer(into, pose, share)
	if share <= 0 then
		return into
	end
	for joint, value in pose do
		local held = into[joint]
		if held then
			local cover = held.cover + (1 - held.cover) * share
			held.value = held.value:Lerp(value, share / cover)
			held.cover = cover
		else
			into[joint] = { value = value, cover = share }
		end
	end
	return into
end

return Clip
