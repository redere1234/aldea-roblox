return {
	name = "Gold Blade Hit Sparks",
	kind = "burst",
	seconds = 0.6,
	camera = "close",
	caster = false,
	dummies = false,
	play = function(ctx)
		local kit = ctx.kit
		local s = ctx.scale
		local base = ctx.cf
		local hitPos = (base * CFrame.new(0, 1.5 * s, 0)).Position
		local up = base.UpVector
		local right = base.RightVector

		-- struck-steel gold palette: a white-hot core over pale gold sparks cooling to a short orange tail
		local white = Color3.fromRGB(255, 252, 238)
		local pale = Color3.fromRGB(255, 232, 150)
		local gold = Color3.fromRGB(255, 186, 50)
		local orange = Color3.fromRGB(228, 112, 24)

		local hit = ctx.anchor(kit.facing(hitPos, up))
		-- the cut throws its sparks out along the swing (up and to one side), with a smaller kick back the other way
		local fling = ctx.anchor(kit.facing(hitPos, (right + up * 0.45).Unit))
		local kick = ctx.anchor(kit.facing(hitPos, (-right + up * 0.6).Unit))

		-- the contact: a small, sharp white-gold flash
		ctx.burst(hit, {
			Texture = kit.tex("flash"),
			Color = ColorSequence.new(white, pale),
			LightEmission = 1,
			Size = kit.seq({ { 0, 1 * s }, { 0.3, 2.2 * s }, { 1, 0 } }),
			Transparency = kit.seq({ { 0, 0 }, { 0.5, 0.3 }, { 1, 1 } }),
			Lifetime = kit.range(0.07, 0.09),
			Speed = kit.range(0),
			Rotation = kit.range(0, 360),
			LockedToPart = true,
			ZOffset = 1.5,
		}, 1)

		-- a warm gold glow under the flash
		ctx.burst(hit, {
			Texture = kit.tex("glow"),
			Color = kit.cseq({ { 0, pale }, { 0.5, gold }, { 1, orange } }),
			LightEmission = 0.8,
			Size = kit.seq({ { 0, 1.8 * s }, { 0.4, 2.2 * s }, { 1, 0 } }),
			Transparency = kit.seq({ { 0, 0.3 }, { 0.5, 0.6 }, { 1, 1 } }),
			Lifetime = kit.range(0.18, 0.22),
			Speed = kit.range(0),
			LockedToPart = true,
		}, 1)

		-- a thin glint along the edge as it cuts
		ctx.burst(hit, {
			Texture = kit.tex("glint"),
			Color = ColorSequence.new(white, pale),
			LightEmission = 1,
			Size = kit.seq({ { 0, 1.2 * s }, { 0.3, 2.6 * s }, { 1, 0 } }),
			Transparency = kit.seq({ { 0, 0 }, { 1, 1 } }),
			Lifetime = kit.range(0.1, 0.13),
			Speed = kit.range(0),
			Rotation = kit.range(-20, 20),
			LockedToPart = true,
			ZOffset = 1.2,
		}, 1)

		-- short bright gold spark streaks flung out of the cut, stopping fast and dropping
		local streaks = {
			Texture = kit.tex("spark"),
			Color = kit.cseq({ { 0, white }, { 0.3, pale }, { 0.7, gold }, { 1, orange } }),
			LightEmission = 1,
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Rotation = kit.range(-90),
			Size = kit.seq({ { 0, 0.7 * s }, { 0.5, 0.5 * s }, { 1, 0 } }),
			Transparency = kit.seq({ { 0, 0 }, { 0.7, 0.15 }, { 1, 1 } }),
			Lifetime = kit.range(0.15, 0.26),
			Speed = kit.range(12 * s, 18 * s),
			SpreadAngle = Vector2.new(35, 35),
			Drag = 7,
			Acceleration = Vector3.new(0, -35 * s, 0),
		}
		ctx.burst(fling, streaks, 9)
		ctx.burst(kick, streaks, 4)

		-- a few fine fast tracers whipping out ahead of the streaks
		ctx.burst(fling, {
			Texture = kit.tex("tracer"),
			Color = kit.cseq({ { 0, white }, { 0.5, pale }, { 1, gold } }),
			LightEmission = 1,
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Rotation = kit.range(-90),
			Size = kit.seq({ { 0, 0.9 * s }, { 1, 0 } }),
			Transparency = kit.seq({ { 0, 0 }, { 1, 1 } }),
			Lifetime = kit.range(0.08, 0.13),
			Speed = kit.range(22 * s, 30 * s),
			SpreadAngle = Vector2.new(25, 25),
			Drag = 9,
			Acceleration = Vector3.new(0, -15 * s, 0),
		}, 4)

		-- tiny gold pin-points popping all round the contact
		ctx.burst(hit, {
			Texture = kit.tex("tiny-white-spark-a201ae"),
			Color = kit.cseq({ { 0, white }, { 0.5, gold }, { 1, orange } }),
			LightEmission = 1,
			Size = kit.seq({ { 0, 0.3 * s }, { 0.6, 0.22 * s }, { 1, 0 } }),
			Transparency = kit.seq({ { 0, 0 }, { 0.7, 0.3 }, { 1, 1 } }),
			Lifetime = kit.range(0.2, 0.35),
			Speed = kit.range(5 * s, 9 * s),
			SpreadAngle = Vector2.new(80, 80),
			Drag = 5,
			Acceleration = Vector3.new(0, -20 * s, 0),
		}, 6)

		-- a quick warm light
		local light = kit.make("PointLight", { Color = gold, Brightness = 3, Range = 7 * s, Shadows = false }, hit)
		ctx.tween(light, 0.15, { Brightness = 0 })

		-- follow-through: a second small glint and a few orange embers falling off the spray
		ctx.after(0.07, function()
			ctx.burst(hit, {
				Texture = kit.tex("glint"),
				Color = ColorSequence.new(pale, gold),
				LightEmission = 0.9,
				Size = kit.seq({ { 0, 1.4 * s }, { 1, 0 } }),
				Transparency = kit.seq({ { 0, 0.15 }, { 1, 1 } }),
				Lifetime = kit.range(0.09),
				Speed = kit.range(0),
				Rotation = kit.range(0, 360),
				LockedToPart = true,
			}, 1)
		end)

		ctx.after(0.1, function()
			ctx.burst(fling, {
				Texture = kit.tex("glow"),
				Color = kit.cseq({ { 0, pale }, { 0.4, gold }, { 1, orange } }),
				LightEmission = 0.9,
				Size = kit.seq({ { 0, 0.22 * s }, { 0.6, 0.16 * s }, { 1, 0 } }),
				Transparency = kit.seq({ { 0, 0.05 }, { 0.7, 0.35 }, { 1, 1 } }),
				Lifetime = kit.range(0.25, 0.4),
				Speed = kit.range(3 * s, 6 * s),
				SpreadAngle = Vector2.new(60, 60),
				Drag = 3,
				Acceleration = Vector3.new(0, -25 * s, 0),
			}, 5)
		end)
	end,
}
