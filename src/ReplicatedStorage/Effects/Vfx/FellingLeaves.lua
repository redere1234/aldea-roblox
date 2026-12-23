return {
	name = "Pluck Leaf Flutter",
	kind = "burst",
	seconds = 1.0,
	camera = "close",
	caster = true,
	dummies = false,
	play = function(ctx)
		local kit = ctx.kit
		local s = ctx.scale
		local up = Vector3.yAxis

		local WHITE = Color3.new(1, 1, 1)
		local PALE = Color3.fromRGB(226, 255, 214)
		local MINT = Color3.fromRGB(165, 240, 140)
		local GREEN = Color3.fromRGB(95, 215, 70)
		local LEAF = Color3.fromRGB(55, 170, 50)
		local DEEP = Color3.fromRGB(30, 120, 40)

		-- the pluck happens at hand / branch height: on the floor it lifts to hand height, in the air (a fruit on a
		-- branch) it plays right where it is
		local spot = ctx.cf.Position
		local floor = ctx.ground(spot + up * 0.5 * s)
		local onFloor = floor ~= nil and math.abs(floor.Y - spot.Y) < 1 * s
		local at = if onFloor then spot + up * 3.2 * s else spot
		local look = ctx.cf.LookVector
		local fwd = Vector3.new(look.X, 0, look.Z)
		fwd = if fwd.Magnitude > 1e-3 then fwd.Unit else -Vector3.zAxis
		local right = fwd:Cross(up)

		local core = ctx.anchor(kit.facing(at, up), Vector3.one * 0.2)

		-- PEAK: a small soft green snap and a pale glint where the fruit came away
		ctx.burst(core, {
			Texture = kit.tex("glow"), Color = ColorSequence.new(PALE, GREEN), LightEmission = 0.6,
			Size = kit.seq({ { 0, 0.6 * s }, { 0.3, 2.2 * s }, { 1, 1.6 * s } }),
			Transparency = kit.seq({ { 0, 0.45 }, { 0.5, 0.65 }, { 1, 1 } }), Lifetime = kit.range(0.25),
			Speed = kit.range(0), ZOffset = 0.5,
		}, 1)
		ctx.burst(core, {
			Texture = kit.tex("four-point-glint-star-fe3610"), Color = ColorSequence.new(WHITE, PALE),
			LightEmission = 0.9, Size = kit.seq({ { 0, 0.4 * s }, { 0.25, 1.6 * s }, { 1, 0 } }),
			Transparency = kit.seq({ { 0, 0.1 }, { 1, 1 } }), Lifetime = kit.range(0.18),
			Speed = kit.range(0), Rotation = kit.range(-10, 10), RotSpeed = kit.range(60), ZOffset = 0.8,
		}, 1)

		-- a little pale green puff of shaken foliage
		ctx.burst(core, {
			Texture = kit.tex("white-puff-burst-flipbook-af9d28"),
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			Color = ColorSequence.new(PALE, MINT), LightEmission = 0.25,
			Size = kit.seq({ { 0, 1 * s }, { 0.5, 2.2 * s }, { 1, 2.6 * s } }),
			Transparency = kit.seq({ { 0, 0.45 }, { 0.6, 0.65 }, { 1, 1 } }), Lifetime = kit.range(0.35, 0.45),
			Speed = kit.range(0.5 * s, 1.2 * s), SpreadAngle = Vector2.new(40, 40),
			Rotation = kit.range(0, 360), RotSpeed = kit.range(-40, 40),
		}, 2)

		-- leaves snapped loose: flicked out and a touch up, tumbling as they slow and fall
		local flick = ctx.anchor(kit.facing(at, up), Vector3.one * 0.2)
		local leaves = ctx.emitter(flick, {
			Texture = kit.tex("white-leaf-blade-shape-771c58"), Color = kit.cseq({ { 0, GREEN }, { 0.5, LEAF }, { 1, DEEP } }),
			LightEmission = 0.15,
			Size = kit.seq({ { 0, 0.15 * s }, { 0.12, 0.6 * s }, { 0.8, 0.5 * s }, { 1, 0 } }),
			Transparency = kit.seq({ { 0, 0 }, { 0.8, 0.1 }, { 1, 1 } }), Lifetime = kit.range(0.7, 0.95),
			Speed = kit.range(5 * s, 8 * s), SpreadAngle = Vector2.new(12, 12), Drag = 4,
			Acceleration = Vector3.new(0, -7 * s, 0), Rotation = kit.range(0, 360), RotSpeed = kit.range(-320, 320),
			ZOffset = 0.3,
		})
		local N = 7
		for i = 1, N do
			local a = (i - 0.5 + math.random() * 0.5) / N * math.pi * 2
			local out = right * math.cos(a) + fwd * math.sin(a)
			flick.CFrame = kit.facing(at + out * 0.3 * s, (out + up * 0.5).Unit)
			leaves:Emit(1)
		end

		-- a moment later a few more leaves shake free and flutter down, rocking side to side
		local driftAt = ctx.anchor(kit.facing(at + up * 0.3 * s, up), Vector3.new(1.6 * s, 0.4 * s, 1.6 * s))
		local flutter = ctx.emitter(driftAt, {
			Texture = kit.tex("white-petal-flutter-flipbook-4fdc9a"),
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Loop,
			Color = kit.cseq({ { 0, MINT }, { 0.5, GREEN }, { 1, LEAF } }), LightEmission = 0.15,
			Size = kit.seq({ { 0, 0.2 * s }, { 0.15, 0.6 * s }, { 0.8, 0.55 * s }, { 1, 0 } }),
			Transparency = kit.seq({ { 0, 0 }, { 0.8, 0.15 }, { 1, 1 } }), Lifetime = kit.range(0.85, 1.1),
			Speed = kit.range(1.5 * s, 3 * s), SpreadAngle = Vector2.new(60, 60), Drag = 3,
			Acceleration = Vector3.new(0, -4 * s, 0), Rotation = kit.range(0, 360), RotSpeed = kit.range(-140, 140),
			ZOffset = 0.2,
		})
		flutter:Emit(3)
		ctx.after(0.12, function()
			flutter:Emit(3)
		end)

		-- FOLLOW-THROUGH: a few pale green twinkles and motes wink away round the spot
		local sparkAt = ctx.anchor(kit.facing(at, up), Vector3.new(1.4 * s, 0.6 * s, 1.4 * s))
		ctx.burst(sparkAt, {
			Texture = kit.tex("twinkle"), Color = kit.cseq({ { 0, WHITE }, { 0.5, PALE }, { 1, GREEN } }),
			LightEmission = 1,
			Size = kit.seq({ { 0, 0 }, { 0.2, 0.6 * s }, { 0.6, 0.4 * s }, { 1, 0 } }),
			Transparency = kit.seq({ { 0, 0 }, { 0.7, 0.2 }, { 1, 1 } }), Lifetime = kit.range(0.35, 0.55),
			Speed = kit.range(1.5 * s, 3 * s), SpreadAngle = Vector2.new(50, 50), Drag = 2,
			Acceleration = Vector3.new(0, 1.5 * s, 0), Rotation = kit.range(0, 90), RotSpeed = kit.range(-90, 90),
			ZOffset = 0.5,
		}, 4)
		ctx.burst(sparkAt, {
			Texture = kit.tex("glow"), Color = ColorSequence.new(PALE, MINT), LightEmission = 1,
			Size = kit.seq({ { 0, 0.22 * s }, { 1, 0 } }),
			Transparency = kit.seq({ { 0, 0.2 }, { 1, 1 } }), Lifetime = kit.range(0.4, 0.65),
			Speed = kit.range(1 * s, 2.5 * s), SpreadAngle = Vector2.new(60, 60), Drag = 1.5,
			Acceleration = Vector3.new(0, 1 * s, 0),
		}, 6)
	end,
}
