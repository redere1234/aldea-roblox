local RunService = game:GetService("RunService")

local Clip = require(script.Parent.Clip)
local Clips = require(script.Parent.Clips)
local Joints = require(script.Parent.Joints)

local FADE_IN = 0.1
local FADE_OUT = 0.15

local Body = {}
local playing = {}

local function weightOf(action)
	local clip = Clips[action.name]
	local weight = math.clamp(math.min(action.t / FADE_IN, (clip.length - action.t) / FADE_OUT), 0, 1)
	return if action.cut then math.min(weight, action.cut) else weight
end

function Body.play(character, name)
	if not Clips[name] then
		error(`Build clips: there is no clip named {name}`, 2)
	end
	if not character then
		return
	end
	local list = playing[character] or {}
	for _, action in list do
		action.cut = math.min(action.cut or 1, weightOf(action))
	end
	table.insert(list, { name = name, t = 0 })
	playing[character] = list
end

local function advance(list, dt)
	local kept = {}
	for _, action in list do
		action.t += dt
		if action.cut then
			action.cut -= dt / FADE_IN
		end
		if action.t < Clips[action.name].length and (action.cut == nil or action.cut > 0) then
			table.insert(kept, action)
		end
	end
	return kept
end

local function pose(character, dt)
	local list = advance(playing[character], dt)
	local layered = {}
	for _, action in list do
		local clip = Clips[action.name]
		Clip.layer(layered, Joints.fold(character, Clip.sample(clip, action.t), clip.fold or 1), weightOf(action))
	end
	Joints.write(character, layered)
	playing[character] = if #list > 0 then list else nil
end

function Body.states(character)
	local list = playing[character]
	local newest = list and list[#list]
	return { action = newest and newest.name, weight = if newest then weightOf(newest) else 0 }
end

function Body.start()
	for name, clip in Clips do
		Clip.compile(clip, `Clips.{name}`, Joints.NAMES)
	end
	RunService.Stepped:Connect(function(_, dt)
		for character in playing do
			if character:IsDescendantOf(game) then
				pose(character, dt)
			else
				playing[character] = nil
			end
		end
		Joints.prune()
	end)
end

return Body
