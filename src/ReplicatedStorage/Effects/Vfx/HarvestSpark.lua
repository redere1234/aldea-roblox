return {
	name = "Pickup sparkle",
	kind = "burst",
	seconds = 1.2,
	camera = "near",
	caster = false,
	dummies = false,
	play = function(ctx)
		local kit = ctx.kit
		local s = ctx.scale
		local centre = ctx.cf * CFrame.new(0, 2.5 * s, 0)
		local pos = centre.Position

		local WHITE = Color3.fromRGB(255, 255, 255)
		local HOT = Color3.fromRGB(255, 248, 215)
		local WHITEGOLD = Color3.fromRGB(255, 236, 170)
		local GOLD = Color3.fromRGB(255, 205, 70)
		local COIN = Color3.fromRGB(255, 190, 45)
		local AMBER = Color3.fromRGB(255, 150, 35)

		local function sz(points)
			local out = {}
			for i, p in points do
				out[i] = { p[1], p[2] * s, (p[3] or 0) * s }
			end
			return kit.seq(out)
		end

		local at = ctx.anchor(kit.facing(pos, Vector3.yAxis))

		-- brief light pop
		local light = kit.make("PointLight", { Color = GOLD, Brightness = 4, Range = 8 * s, Shadows = false }, at)
		ctx.tween(light, 0.35, { Brightness = 0 })

		-- the hit: crisp white flash
		ctx.burst(at, {
			Texture = kit.tex("flash"),
			Color = ColorSequence.new(WHITE),
			LightEmission = 1,
			Size = sz({ { 0, 1.2 }, { 0.4, 2.4 }, { 1, 0 } }),
			Transparency = kit.seq({ { 0, 0 }, { 1, 1 } }),
			Lifetime = kit.range(0.12),
			Speed = kit.range(0),
			ZOffset = 1,
		}, 1)

		-- white-hot starburst core: 3.5 studs, held bright for 0.12 s, then gone
		ctx.burst(at, {
			Texture = kit.tex("starburst"),
			Color = kit.cseq({ { 0, WHITE }, { 0.6, WHITEGOLD }, { 1, GOLD } }),
			LightEmission = 1,
			Size = sz({ { 0, 2.4 }, { 0.15, 3.5 }, { 0.6, 3.5 }, { 1, 0 } }),
			Transparency = kit.seq({ { 0, 0 }, { 0.6, 0 }, { 1, 1 } }),
			Lifetime = kit.range(0.2),
			Speed = kit.range(0),
			Rotation = kit.range(0, 360),
			RotSpeed = kit.range(-120, 120),
			ZOffset = 0.8,
		}, 2)

		-- starpop flipbook over the core
		ctx.burst(at, {
			Texture = kit.tex("starpop"),
			Color = ColorSequence.new(WHITE),
			LightEmission = 0.6,
			Size = sz({ { 0, 4 }, { 1, 4 } }),
			Transparency = kit.seq({ { 0, 0 }, { 0.75, 0.1 }, { 1, 1 } }),
			Lifetime = kit.range(0.35),
			Speed = kit.range(0),
			Rotation = kit.range(0, 360),
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
			FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			ZOffset = 1.2,
		}, 1)

		-- starring: a quick flare 1.5 -> 4 studs over 0.25 s, fading from 0.1 s
		ctx.burst(at, {
			Texture = kit.tex("starring"),
			Color = kit.cseq({ { 0, HOT }, { 0.5, GOLD }, { 1, AMBER } }),
			LightEmission = 1,
			Size = sz({ { 0, 1.5 }, { 1, 4 } }),
			Transparency = kit.seq({ { 0, 0.1 }, { 0.4, 0.15 }, { 1, 1 } }),
			Lifetime = kit.range(0.25),
			Speed = kit.range(0),
			Rotation = kit.range(0, 360),
			RotSpeed = kit.range(-90, 90),
			ZOffset = 0.5,
		}, 1)

		-- glints bursting outward, then drifting up and twinkling out
		local twinkleSize = {
			{ 0, 0.2 }, { 0.08, 0.75 }, { 0.35, 0.5 }, { 0.5, 0.8 }, { 0.65, 0.35 }, { 0.8, 0.6 }, { 1, 0 },
		}
		ctx.burst(at, {
			Texture = kit.tex("glint"),
			Color = kit.cseq({ { 0, WHITE }, { 0.3, HOT }, { 1, GOLD } }),
			LightEmission = 1,
			Size = sz(twinkleSize),
			Transparency = kit.seq({ { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } }),
			Lifetime = kit.range(0.7, 1.1),
			Speed = kit.range(9 * s, 13 * s),
			SpreadAngle = Vector2.new(180, 180),
			Drag = 5,
			Acceleration = Vector3.new(0, 4 * s, 0),
			Rotation = kit.range(-20, 20),
			RotSpeed = kit.range(-90, 90),
			ZOffset = 1,
		}, 9)

		ctx.burst(at, {
			Texture = kit.tex("twinkle"),
			Color = kit.cseq({ { 0, HOT }, { 0.4, GOLD }, { 1, AMBER } }),
			LightEmission = 1,
			Size = sz({ { 0, 0.3 }, { 0.1, 0.9 }, { 0.4, 0.55 }, { 0.6, 0.85 }, { 1, 0 } }),
			Transparency = kit.seq({ { 0, 0 }, { 0.7, 0.15 }, { 1, 1 } }),
			Lifetime = kit.range(0.75, 1.05),
			Speed = kit.range(7 * s, 11 * s),
			SpreadAngle = Vector2.new(180, 180),
			Drag = 5,
			Acceleration = Vector3.new(0, 4.5 * s, 0),
			Rotation = kit.range(0, 360),
			RotSpeed = kit.range(-140, 140),
			ZOffset = 0.9,
		}, 6)

		-- coin-gold motes popping out and falling slightly
		ctx.burst(at, {
			Texture = kit.tex("glow"),
			Color = kit.cseq({ { 0, WHITEGOLD }, { 0.3, COIN }, { 1, AMBER } }),
			LightEmission = 0.8,
			Size = sz({ { 0, 0 }, { 0.1, 0.45 }, { 0.6, 0.35 }, { 1, 0 } }),
			Transparency = kit.seq({ { 0, 0 }, { 0.6, 0.15 }, { 1, 1 } }),
			Lifetime = kit.range(0.6, 0.9),
			Speed = kit.range(6 * s, 9 * s),
			SpreadAngle = Vector2.new(75, 75),
			Drag = 4,
			Acceleration = Vector3.new(0, -7 * s, 0),
			ZOffset = 0.7,
		}, 6)

		-- a few tiny dots rising after the pop
		ctx.after(0.1, function()
			ctx.burst(at, {
				Texture = kit.tex("glow"),
				Color = kit.cseq({ { 0, HOT }, { 1, GOLD } }),
				LightEmission = 1,
				Size = sz({ { 0, 0 }, { 0.15, 0.25 }, { 0.7, 0.18 }, { 1, 0 } }),
				Transparency = kit.seq({ { 0, 0 }, { 0.6, 0.2 }, { 1, 1 } }),
				Lifetime = kit.range(0.8, 1.1),
				Speed = kit.range(1 * s, 2.5 * s),
				SpreadAngle = Vector2.new(40, 40),
				Drag = 1.5,
				Acceleration = Vector3.new(0, 3 * s, 0),
				ZOffset = 0.6,
			}, 7)
		end)
	end,
}
