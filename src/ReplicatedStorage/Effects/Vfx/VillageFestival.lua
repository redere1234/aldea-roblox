return {
	name = "Confetti Burst",
	kind = "burst",
	seconds = 3.5,
	camera = "close",
	caster = true,
	dummies = true,
	play = function(ctx)
		local kit = ctx.kit
		local s = ctx.scale
		local origin = (ctx.cf * CFrame.new(0, 1.5 * s, 0)).Position
		local up = ctx.anchor(kit.facing(origin, Vector3.yAxis))

		local colours = {
			Color3.fromRGB(255, 70, 110),
			Color3.fromRGB(255, 215, 60),
			Color3.fromRGB(60, 195, 255),
			Color3.fromRGB(90, 230, 120),
			Color3.fromRGB(190, 110, 255),
			Color3.fromRGB(255, 140, 50),
		}

		-- paper flip: squash swings between wide and thin so pieces look like tumbling paper
		local flip = kit.seq({
			{ 0, 0 }, { 0.07, 1.2 }, { 0.15, -0.9 }, { 0.24, 1.2 }, { 0.33, -0.9 }, { 0.42, 1.2 },
			{ 0.51, -0.9 }, { 0.6, 1.2 }, { 0.69, -0.9 }, { 0.78, 1.2 }, { 0.87, -0.9 }, { 1, 0 },
		})

		-- anticipation: a warm gather that tightens before the pop
		ctx.burst(up, {
			Texture = kit.tex("glow"),
			Color = ColorSequence.new(Color3.fromRGB(255, 235, 180)),
			LightEmission = 1,
			Size = kit.seq({ { 0, 4 * s }, { 1, 0.8 * s } }),
			Transparency = kit.seq({ { 0, 0.7 }, { 0.8, 0.15 }, { 1, 1 } }),
			Lifetime = kit.range(0.14),
			Speed = kit.range(0),
		}, 2)
		ctx.burst(up, {
			Texture = kit.tex("glint"),
			Color = ColorSequence.new(Color3.fromRGB(255, 245, 210)),
			LightEmission = 1,
			Size = kit.seq({ { 0, 0.3 * s }, { 0.7, 2.5 * s }, { 1, 0 } }),
			Lifetime = kit.range(0.14),
			Speed = kit.range(0),
			Rotation = kit.range(0, 90),
		}, 1)

		local function pop(power, amount)
			-- flash
			ctx.burst(up, {
				Texture = kit.tex("starburst"),
				Color = ColorSequence.new(Color3.fromRGB(255, 252, 230), Color3.fromRGB(255, 190, 90)),
				LightEmission = 1,
				Size = kit.seq({ { 0, 2 * s * power }, { 0.25, 8 * s * power }, { 1, 0 } }),
				Transparency = kit.seq({ { 0, 0 }, { 0.5, 0.25 }, { 1, 1 } }),
				Lifetime = kit.range(0.22),
				Speed = kit.range(0),
				Rotation = kit.range(0, 360),
			}, 2)
			ctx.burst(up, {
				Texture = kit.tex("ring"),
				Color = ColorSequence.new(Color3.fromRGB(255, 240, 200)),
				LightEmission = 0.8,
				Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
				Size = kit.seq({ { 0, 1 * s }, { 1, 11 * s * power } }),
				Transparency = kit.seq({ { 0, 0.1 }, { 1, 1 } }),
				Lifetime = kit.range(0.35),
				Speed = kit.range(0.01),
			}, 1)

			for _, c in colours do
				-- round paper dots
				ctx.burst(up, {
					Texture = kit.tex("flash"),
					Color = ColorSequence.new(c),
					LightEmission = 0.3,
					LightInfluence = 0.4,
					Size = kit.seq({ { 0, 0.42 * s }, { 0.88, 0.32 * s }, { 1, 0 } }),
					Squash = flip,
					Transparency = kit.seq({ { 0, 0 }, { 0.88, 0 }, { 1, 1 } }),
					Lifetime = kit.range(2.6, 4),
					Speed = kit.range(16 * s * power, 30 * s * power),
					SpreadAngle = Vector2.new(55, 55),
					Drag = 3,
					Acceleration = Vector3.new(0, -14 * s, 0),
					Rotation = kit.range(0, 360),
					RotSpeed = kit.range(-260, 260),
				}, math.round(18 * amount))
				-- short paper strips
				ctx.burst(up, {
					Texture = kit.tex("tracer"),
					Color = ColorSequence.new(c),
					LightEmission = 0.3,
					LightInfluence = 0.4,
					Size = kit.seq({ { 0, 0.55 * s }, { 0.88, 0.45 * s }, { 1, 0 } }),
					Squash = flip,
					Transparency = kit.seq({ { 0, 0 }, { 0.88, 0 }, { 1, 1 } }),
					Lifetime = kit.range(2.6, 4),
					Speed = kit.range(14 * s * power, 26 * s * power),
					SpreadAngle = Vector2.new(70, 70),
					Drag = 3,
					Acceleration = Vector3.new(0, -13 * s, 0),
					Rotation = kit.range(0, 360),
					RotSpeed = kit.range(-360, 360),
				}, math.round(10 * amount))
			end

			-- glints
			ctx.burst(up, {
				Texture = kit.tex("twinkle"),
				Color = ColorSequence.new(Color3.fromRGB(255, 250, 225), Color3.fromRGB(255, 215, 120)),
				LightEmission = 1,
				Size = kit.seq({ { 0, 1 * s }, { 1, 0 } }),
				Lifetime = kit.range(0.5, 1),
				Speed = kit.range(14 * s * power, 26 * s * power),
				SpreadAngle = Vector2.new(60, 60),
				Drag = 4,
				Rotation = kit.range(0, 360),
				RotSpeed = kit.range(-180, 180),
			}, math.round(18 * amount))

			-- popper puff
			ctx.burst(up, {
				Texture = kit.tex("puff"),
				Color = ColorSequence.new(Color3.fromRGB(255, 250, 240)),
				LightEmission = 0.15,
				Size = kit.seq({ { 0, 1.5 * s }, { 1, 5 * s * power } }),
				Transparency = kit.seq({ { 0, 0.6 }, { 1, 1 } }),
				Lifetime = kit.range(0.7, 1.1),
				Speed = kit.range(5 * s, 10 * s),
				SpreadAngle = Vector2.new(50, 50),
				Drag = 5,
				Acceleration = Vector3.new(0, 2 * s, 0),
				Rotation = kit.range(0, 360),
				RotSpeed = kit.range(-40, 40),
			}, math.round(6 * amount))
		end

		local function streamers(count, power)
			for i = 1, count do
				local a = (i / count) * math.pi * 2 + math.random() * 0.6
				local h = 0.35 + math.random() * 0.4
				local vel = Vector3.new(math.cos(a) * h, 1, math.sin(a) * h).Unit * (24 + math.random() * 10) * s * power
				local side = Vector3.new(-math.sin(a), 0, math.cos(a))
				local phase = math.random() * math.pi * 2
				local pos = origin
				local part = ctx.anchor(CFrame.new(pos), Vector3.new(0.2, 0.2, 0.2))
				local a0 = ctx.attachment(part, CFrame.new(-0.35 * s, 0, 0))
				local a1 = ctx.attachment(part, CFrame.new(0.35 * s, 0, 0))
				local colour = colours[(i - 1) % #colours + 1]
				local trail = kit.make("Trail", {
					Attachment0 = a0,
					Attachment1 = a1,
					Texture = kit.tex("trail"),
					Color = ColorSequence.new(colour),
					LightEmission = 0.4,
					LightInfluence = 0.4,
					Lifetime = 0.8,
					FaceCamera = true,
					MinLength = 0.05,
					Transparency = kit.seq({ { 0, 0 }, { 0.6, 0.25 }, { 1, 1 } }),
					WidthScale = kit.seq({ { 0, 1 }, { 1, 0.3 } }),
				}, part)
				ctx.every(function(dt, t)
					vel = vel * math.max(0, 1 - 2.6 * dt) + Vector3.new(0, -12 * s, 0) * dt
					local wiggle = side * math.sin(t * 6 + phase) * 5 * s
					pos += (vel + wiggle) * dt
					part.CFrame = CFrame.new(pos) * CFrame.Angles(0, t * 5 + phase, math.sin(t * 4) * 0.6)
					if t > 2.6 or pos.Y < ctx.cf.Position.Y + 0.3 * s then
						trail.Enabled = false
						return false
					end
					return true
				end)
			end
		end

		ctx.after(0.12, function()
			pop(1, 1)
			streamers(10, 1)
		end)
		ctx.after(0.5, function()
			pop(0.75, 0.45)
			streamers(4, 0.8)
		end)
	end,
}
