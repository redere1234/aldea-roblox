local RunService = game:GetService("RunService")

local DROP = 1.4
local FALL = 0.16
local BOUNCE = 0.14
local LIFT = 0.2
local SAME = 1e-3

local Settle = {}
local moving = {}
local connection = nil

local function heightAt(t)
	if t < FALL then
		local a = t / FALL
		return DROP * (1 - a * a)
	end
	return LIFT * math.sin(math.pi * math.clamp((t - FALL) / BOUNCE, 0, 1))
end

local function step(dt)
	for thing, state in moving do
		state.t += dt
		local done = state.t >= FALL + BOUNCE
		if thing.Parent then
			state.shown = if done then state.rest else state.rest + Vector3.new(0, heightAt(state.t), 0)
			thing:PivotTo(state.shown)
		end
		if done or not thing.Parent then
			moving[thing] = nil
		end
	end
	if next(moving) == nil then
		connection:Disconnect()
		connection = nil
	end
end

function Settle.play(thing)
	if typeof(thing) ~= "Instance" or not thing:IsA("PVInstance") then
		return
	end
	local old = moving[thing]
	local now = thing:GetPivot()
	local rest = if old and (now.Position - old.shown.Position).Magnitude < SAME then old.rest else now
	local state = { rest = rest, t = 0, shown = rest + Vector3.new(0, DROP, 0) }
	moving[thing] = state
	thing:PivotTo(state.shown)
	if not connection then
		connection = RunService.RenderStepped:Connect(step)
	end
end

return Settle
