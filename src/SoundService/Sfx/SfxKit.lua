--!strict
-- SfxKit: plays the Sounds rbx sfx puts beside it, flat, in 3D at what makes them, or looping.
-- A burst of events plays one sound at most MAX_COPIES times at once and never twice within MIN_GAP seconds, so it
-- never stacks into one loud smear.
local SoundService = game:GetService("SoundService")

local Kit = {}

local MAX_COPIES = 4
local MIN_GAP = 0.03
-- A one-shot that never reports Ended (its asset failed to load, say) is cleared after this long.
local ONE_SHOT_SECONDS = 30

export type At = BasePart | Attachment | Vector3

local playing: { [Sound]: number } = {}
local lastPlayed: { [Sound]: number } = {}

local function holder(at: At?): (Instance, Instance?)
	if at == nil then
		return SoundService, nil
	end
	if typeof(at) == "Vector3" then
		local point = Instance.new("Attachment")
		point.WorldPosition = at
		point.Parent = workspace.Terrain
		return point, point
	end
	return at, nil
end

local function start(sound: Sound, at: At?, looped: boolean): () -> ()
	local parent, temporary = holder(at)
	local copy = sound:Clone()
	copy.Looped = looped
	copy.Parent = parent
	local stopped = false
	local function stop()
		if stopped then
			return
		end
		stopped = true
		if not looped then
			playing[sound] -= 1
		end
		copy:Destroy()
		if temporary then
			temporary:Destroy()
		end
	end
	copy.Ended:Connect(stop)
	copy.Destroying:Connect(stop)
	copy:Play()
	return stop
end

-- Plays `sound` once: flat with no `at`, otherwise in 3D at the part, the Attachment or the point.
function Kit.play(sound: Sound?, at: At?)
	if not sound then
		return
	end
	local now = os.clock()
	if (playing[sound] or 0) >= MAX_COPIES or now - (lastPlayed[sound] or -math.huge) < MIN_GAP then
		return
	end
	lastPlayed[sound] = now
	playing[sound] = (playing[sound] or 0) + 1
	task.delay(ONE_SHOT_SECONDS, start(sound, at, false))
end

-- Plays `sound` over and over until the function it returns is called.
function Kit.loop(sound: Sound?, at: At?): () -> ()
	if not sound then
		return function() end
	end
	return start(sound, at, true)
end

return Kit
