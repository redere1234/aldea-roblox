return {
	name = "Chop Chip And Leaf Burst",
	kind = "burst",
	seconds = 1.2,
	camera = "close",
	caster = false,
	dummies = false,
	play = function(ctx)
		local kit = ctx.kit
		local s = ctx.scale
		local origin = ctx.cf.Position
		local floor = ctx.ground(origin + Vector3.new(0, 1 * s, 0))
		local floorY = if floor then floor.Y else origin.Y
		-- the axe lands at swing height on the trunk; its face looks toward +Z (the camera side)
		local hitPos = (ctx.cf * CFrame.new(0, 2.5 * s, 0)).Position
		local outDir = ctx.cf:VectorToWorldSpace(Vector3.new(0, 0.3, 1)).Unit
		local upDir = ctx.cf.UpVector
		local right = ctx.cf.RightVector

		local fresh = Color3.fromRGB(238, 206, 150)
		local woodLight = Color3.fromRGB(214, 164, 100)
		local woodMid = Color3.fromRGB(160, 106, 56)
		local bark = Color3.fromRGB(82, 54, 32)
		local dust = Color3.fromRGB(196, 164, 120)
		local greenLight = Color3.fromRGB(160, 222, 84)
		local green = Color3.fromRGB(86, 172, 50)
		local greenDeep = Color3.fromRGB(42, 116, 40)

		local at = ctx.anchor(kit.facing(hitPos, outDir))
		local greens = kit.cseq({ { 0, greenLight }, { 0.5, green }, { 1, greenDeep } })
		local tumble = kit.seq({ { 0, 0 }, { 0.25, 1.1 }, { 0.5, -0.9 }, { 0.75, 1.1 }, { 1, 0 } })

		-- the hit: a small warm pop and a debris flipbook on the trunk face
		ctx.burst(at, {
			Texture = kit.tex("flash"),
			Color = ColorSequence.new(Color3.fromRGB(255, 228, 176)),
			LightEmission = 0.3,
			Size = kit.seq({ { 0, 1.2 * s }, { 0.4, 2.4 * s }, { 1, 0 } }),
			Transparency = kit.seq({ { 0, 0.4 }, { 1, 1 } }),
			Lifetime = kit.range(0.08, 0.1),
			Speed = kit.range(0),
			Rotation = kit.range(0, 360),
		}, 1)
		ctx.burst(at, {
			Texture = kit.tex("jagged-debris-burst-flipbook-b0a0cb"),
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
			FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			Color = ColorSequence.new(woodMid),
			LightEmission = 0,
			Size = kit.seq({ { 0, 4 * s }, { 1, 5.5 * s } }),
			Transparency = kit.seq({ { 0, 0 }, { 0.75, 0.3 }, { 1, 1 } }),
			Lifetime = kit.range(0.35),
			Speed = kit.range(0),
			Rotation = kit.range(0, 360),
		}, 1)

		-- short splinters and tumbling wood chips flying out of the cut
		ctx.burst(at, {
			Texture = kit.tex("spark"),
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Rotation = kit.range(-90),
			Color = kit.cseq({ { 0, fresh }, { 1, woodLight } }),
			LightEmission = 0,
			Size = kit.seq({ { 0, 0.6 * s }, { 0.7, 0.5 * s }, { 1, 0 } }),
			Transparency = kit.seq({ { 0, 0 }, { 0.8, 0.1 }, { 1, 1 } }),
			Lifetime = kit.range(0.25, 0.45),
			Speed = kit.range(24 * s, 40 * s),
			SpreadAngle = Vector2.new(60, 50),
			Drag = 4,
			Acceleration = Vector3.new(0, -40 * s, 0),
		}, 14)
		ctx.burst(at, {
			Texture = kit.tex("shard"),
			Color = kit.cseq({ { 0, fresh }, { 0.4, woodLight }, { 0.75, woodMid }, { 1, bark } }),
			LightEmission = 0,
			Size = kit.seq({ { 0, 0.55 * s, 0.3 * s }, { 0.85, 0.45 * s, 0.22 * s }, { 1, 0 } }),
			Transparency = kit.seq({ { 0, 0 }, { 0.85, 0 }, { 1, 1 } }),
			Lifetime = kit.range(0.6, 0.95),
			Speed = kit.range(10 * s, 22 * s),
			SpreadAngle = Vector2.new(70, 55),
			Rotation = kit.range(0, 360),
			RotSpeed = kit.range(-600, 600),
			Drag = 1.5,
			Acceleration = Vector3.new(0, -55 * s, 0),
		}, 22)

		-- green leaf bits knocked loose by the hit, scattering out and fluttering as they fade
		ctx.burst(at, {
			Texture = kit.tex("grey-leaf-flipbook-c29826"),
			Color = greens,
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8,
			FlipbookMode = Enum.ParticleFlipbookMode.Loop,
			FlipbookFramerate = kit.range(14, 22),
			FlipbookStartRandom = true,
			LightEmission = 0.05,
			LightInfluence = 0.8,
			Size = kit.seq({ { 0, 0.75 * s }, { 0.85, 0.7 * s }, { 1, 0 } }),
			Transparency = kit.seq({ { 0, 0 }, { 0.75, 0.1 }, { 1, 1 } }),
			Squash = tumble,
			Lifetime = kit.range(0.8, 1.1),
			Speed = kit.range(12 * s, 20 * s),
			SpreadAngle = Vector2.new(80, 70),
			Drag = 3.5,
			Acceleration = Vector3.new(0, -9 * s, 0),
			Rotation = kit.range(0, 360),
			RotSpeed = kit.range(-240, 240),
		}, 16)
		ctx.burst(at, {
			Texture = kit.tex("white-leaf-blade-shape-771c58"),
			Color = kit.cseq({ { 0, green }, { 1, greenDeep } }),
			LightEmission = 0.05,
			LightInfluence = 0.8,
			Size = kit.seq({ { 0, 0.6 * s }, { 0.85, 0.55 * s }, { 1, 0 } }),
			Transparency = kit.seq({ { 0, 0 }, { 0.75, 0.1 }, { 1, 1 } }),
			Squash = tumble,
			Lifetime = kit.range(0.7, 1),
			Speed = kit.range(10 * s, 18 * s),
			SpreadAngle = Vector2.new(85, 75),
			Drag = 3,
			Acceleration = Vector3.new(0, -12 * s, 0),
			Rotation = kit.range(0, 360),
			RotSpeed = kit.range(-320, 320),
		}, 12)
		ctx.burst(at, {
			Texture = kit.tex("dots"),
			Color = kit.cseq({ { 0, greenLight }, { 1, green } }),
			LightEmission = 0,
			Size = kit.seq({ { 0, 0.8 * s }, { 1, 0.25 * s } }),
			Transparency = kit.seq({ { 0, 0.1 }, { 0.7, 0.4 }, { 1, 1 } }),
			Lifetime = kit.range(0.5, 0.8),
			Speed = kit.range(14 * s, 22 * s),
			SpreadAngle = Vector2.new(75, 65),
			Drag = 3,
			Acceleration = Vector3.new(0, -20 * s, 0),
			Rotation = kit.range(0, 360),
		}, 10)

		-- a small sawdust puff at the cut, then a thin haze that fades out
		ctx.burst(at, {
			Texture = kit.tex("brown-dust-puff-flipbook-3cf858"),
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8,
			FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			Color = ColorSequence.new(Color3.fromRGB(232, 212, 186)),
			LightEmission = 0,
			LightInfluence = 0.8,
			Size = kit.seq({ { 0, 1.5 * s }, { 1, 3.5 * s } }),
			Transparency = kit.seq({ { 0, 0.25 }, { 0.6, 0.5 }, { 1, 1 } }),
			Lifetime = kit.range(0.45, 0.6),
			Speed = kit.range(4 * s, 7 * s),
			SpreadAngle = Vector2.new(50, 50),
			Acceleration = Vector3.new(0, 1.5 * s, 0),
			Drag = 4,
			Rotation = kit.range(0, 360),
		}, 4)
		ctx.after(0.12, function()
			ctx.burst(at, {
				Texture = kit.tex("smoke"),
				Color = ColorSequence.new(Color3.fromRGB(190, 166, 128)),
				LightEmission = 0,
				Size = kit.seq({ { 0, 1.5 * s }, { 1, 3.2 * s } }),
				Transparency = kit.seq({ { 0, 0.65 }, { 0.5, 0.8 }, { 1, 1 } }),
				Lifetime = kit.range(0.6, 0.85),
				Speed = kit.range(1.5 * s, 3 * s),
				SpreadAngle = Vector2.new(70, 70),
				Rotation = kit.range(0, 360),
				RotSpeed = kit.range(-20, 20),
				Drag = 2,
				Acceleration = Vector3.new(0, 0.6 * s, 0),
			}, 3)
		end)

		-- a few solid chips that fly, tumble and land on the floor, kicking a little dust
		local ground = ctx.anchor(kit.facing(Vector3.new(hitPos.X, floorY + 0.2 * s, hitPos.Z), upDir))
		local landDust = ctx.emitter(ground, {
			Texture = kit.tex("puff"),
			Color = ColorSequence.new(dust),
			LightEmission = 0,
			Size = kit.seq({ { 0, 0.4 * s }, { 1, 1.2 * s } }),
			Transparency = kit.seq({ { 0, 0.5 }, { 1, 1 } }),
			Lifetime = kit.range(0.3, 0.5),
			Speed = kit.range(1 * s, 2.5 * s),
			SpreadAngle = Vector2.new(80, 80),
			Rotation = kit.range(0, 360),
			Drag = 4,
		})

		local rng = Random.new()
		local chips = {}
		local colours = { fresh, woodLight, woodMid, bark }
		for i = 1, 6 do
			local size = rng:NextNumber(0.7, 1.2)
			local part = ctx.shape("shard", CFrame.new(hitPos), {
				Scale = Vector3.new(0.3, 1.1, 0.2) * s * size,
				Material = Enum.Material.SmoothPlastic,
				Color = colours[(i - 1) % #colours + 1],
			})
			local dir = (outDir * rng:NextNumber(0.6, 1.0) + right * rng:NextNumber(-1, 1)
				+ upDir * rng:NextNumber(0.3, 0.8)).Unit
			table.insert(chips, {
				part = part,
				pos = hitPos,
				vel = dir * rng:NextNumber(10, 17) * s,
				rot = CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6)),
				spin = Vector3.new(rng:NextNumber(-14, 14), rng:NextNumber(-14, 14), rng:NextNumber(-14, 14)),
				landed = false,
			})
		end

		local gravity = 60 * s
		ctx.every(function(dt, t)
			for _, c in chips do
				if not c.landed then
					c.vel = c.vel * (1 - math.min(1, 0.6 * dt)) - Vector3.new(0, gravity * dt, 0)
					c.pos = c.pos + c.vel * dt
					c.rot = c.rot * CFrame.Angles(c.spin.X * dt, c.spin.Y * dt, c.spin.Z * dt)
					if c.pos.Y <= floorY + 0.12 * s and c.vel.Y < 0 then
						c.landed = true
						c.pos = Vector3.new(c.pos.X, floorY + 0.12 * s, c.pos.Z)
						local _, yaw = c.rot:ToEulerAnglesYXZ()
						c.part.CFrame = CFrame.new(c.pos) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.pi / 2, 0, 0)
						if floor then
							ground.CFrame = kit.facing(c.pos, upDir)
							landDust:Emit(2)
						end
					else
						c.part.CFrame = CFrame.new(c.pos) * c.rot
					end
				end
			end
			return t < 1.3
		end)

		ctx.after(0.75, function()
			for _, c in chips do
				ctx.tween(c.part, 0.4, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end
		end)
	end,
}
