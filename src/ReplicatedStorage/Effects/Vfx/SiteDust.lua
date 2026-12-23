return {
	name = "Dust Puff",
	kind = "burst",
	seconds = 2.2,
	camera = "close",
	caster = true,
	dummies = false,
	play = function(ctx)
		local kit = ctx.kit
		local s = ctx.scale
		local up = ctx.cf.UpVector
		local centre = (ctx.cf * CFrame.new(0, 0.25 * s, 0)).Position

		local dustLight = Color3.fromRGB(222, 208, 184)
		local dustMid = Color3.fromRGB(178, 160, 132)
		local dustDark = Color3.fromRGB(112, 100, 84)

		local floor = ctx.anchor(kit.facing(centre, up))

		ctx.after(0.03, function()
			-- contact puff: quick low blob at the point of impact
			ctx.burst(floor, {
				Texture = kit.tex("soft-smoke-puff-eed26d"),
				Color = kit.cseq({ { 0, dustLight }, { 1, dustMid } }),
				LightEmission = 0.1,
				LightInfluence = 0.7,
				Size = kit.seq({ { 0, 1.5 * s }, { 0.2, 3.5 * s }, { 1, 4.5 * s } }),
				Transparency = kit.seq({ { 0, 0.45 }, { 0.4, 0.65 }, { 1, 1 } }),
				Lifetime = kit.range(0.35, 0.55),
				Speed = kit.range(0.5 * s, 1.5 * s),
				SpreadAngle = Vector2.new(40, 40),
				Drag = 5,
				Rotation = kit.range(0, 360),
				RotSpeed = kit.range(-30, 30),
			}, 2)

			-- flat soft wave rolling along the ground
			ctx.burst(floor, {
				Texture = kit.tex("softring"),
				Color = ColorSequence.new(dustLight),
				LightEmission = 0.05,
				LightInfluence = 0.8,
				Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
				Size = kit.seq({ { 0, 1.5 * s }, { 1, 13 * s } }),
				Transparency = kit.seq({ { 0, 0.5 }, { 0.6, 0.8 }, { 1, 1 } }),
				Lifetime = kit.range(0.7),
				Speed = kit.range(0.01),
			}, 1)

			-- ring of low rolling puffs pushed outward along the floor
			local count = 12
			for i = 1, count do
				local a = (i / count) * math.pi * 2 + math.random() * 0.35
				local dir = ctx.cf:VectorToWorldSpace(Vector3.new(math.cos(a), 0.06, math.sin(a))).Unit
				local at = ctx.anchor(kit.facing(centre + dir * 0.6 * s, dir))
				ctx.burst(at, {
					Texture = kit.tex("white-puff-cloud-roll-df0637"),
					FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
					FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
					Color = kit.cseq({ { 0, dustLight }, { 0.6, dustMid }, { 1, dustDark } }),
					LightEmission = 0.05,
					LightInfluence = 0.8,
					Size = kit.seq({ { 0, 1.2 * s }, { 0.35, 2.8 * s }, { 1, 3.6 * s } }),
					Transparency = kit.seq({ { 0, 0.35 }, { 0.6, 0.6 }, { 1, 1 } }),
					Lifetime = kit.range(1.0, 1.4),
					Speed = kit.range(14 * s, 20 * s),
					SpreadAngle = Vector2.new(12, 4),
					Drag = 3,
					Acceleration = Vector3.new(0, 0.6 * s, 0),
					Rotation = kit.range(0, 360),
					RotSpeed = kit.range(-50, 50),
				}, 2)
			end

			-- dark ground skirt: low desaturated dust under the light puffs
			for i = 1, 8 do
				local a = (i / 8) * math.pi * 2 + math.random() * 0.5
				local dir = ctx.cf:VectorToWorldSpace(Vector3.new(math.cos(a), 0, math.sin(a)))
				local at = ctx.anchor(kit.facing(centre - up * 0.1 * s, dir))
				ctx.burst(at, {
					Texture = kit.tex("puff"),
					Color = kit.cseq({ { 0, dustMid }, { 1, dustDark } }),
					LightEmission = 0,
					LightInfluence = 1,
					Size = kit.seq({ { 0, 1 * s }, { 0.4, 2.2 * s }, { 1, 2.8 * s } }),
					Transparency = kit.seq({ { 0, 0.5 }, { 0.6, 0.75 }, { 1, 1 } }),
					Lifetime = kit.range(0.8, 1.1),
					Speed = kit.range(10 * s, 14 * s),
					SpreadAngle = Vector2.new(15, 2),
					Drag = 3.5,
					Rotation = kit.range(0, 360),
					RotSpeed = kit.range(-40, 40),
				}, 1)
			end

			-- dirt chips kicked up and falling back
			ctx.burst(floor, {
				Texture = kit.tex("dirt"),
				Color = ColorSequence.new(dustDark),
				LightEmission = 0,
				LightInfluence = 1,
				Size = kit.seq({ { 0, 0.7 * s }, { 1, 0.25 * s } }),
				Transparency = kit.seq({ { 0, 0 }, { 0.8, 0.2 }, { 1, 1 } }),
				Lifetime = kit.range(0.45, 0.7),
				Speed = kit.range(8 * s, 13 * s),
				SpreadAngle = Vector2.new(65, 65),
				Drag = 2,
				Acceleration = Vector3.new(0, -45 * s, 0),
				Rotation = kit.range(0, 360),
				RotSpeed = kit.range(-200, 200),
			}, 8)
		end)

		-- follow-through: slow low billow settling and thinning out
		ctx.after(0.25, function()
			local mid = ctx.anchor(kit.facing(centre + up * 0.4 * s, up), Vector3.new(8 * s, 0.2, 8 * s))
			ctx.burst(mid, {
				Texture = kit.tex("puff-dissipate-flipbook-2220a3"),
				FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
				FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
				Shape = Enum.ParticleEmitterShape.Box,
				Color = kit.cseq({ { 0, dustLight }, { 1, dustMid } }),
				LightEmission = 0.05,
				LightInfluence = 0.8,
				Size = kit.seq({ { 0, 3 * s }, { 0.5, 4.5 * s }, { 1, 5.5 * s } }),
				Transparency = kit.seq({ { 0, 0.55 }, { 0.5, 0.75 }, { 1, 1 } }),
				Lifetime = kit.range(1.5, 1.9),
				Speed = kit.range(0.5 * s, 1.5 * s),
				SpreadAngle = Vector2.new(50, 50),
				Drag = 2,
				Acceleration = Vector3.new(0, 0.5 * s, 0),
				Rotation = kit.range(0, 360),
				RotSpeed = kit.range(-15, 15),
			}, 5)
			ctx.burst(mid, {
				Texture = kit.tex("speckle-dust-4x4-flipbook-d99d61"),
				FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
				FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
				Shape = Enum.ParticleEmitterShape.Box,
				Color = ColorSequence.new(dustMid),
				LightEmission = 0,
				LightInfluence = 1,
				Size = kit.seq({ { 0, 2.5 * s }, { 1, 4 * s } }),
				Transparency = kit.seq({ { 0, 0.55 }, { 0.7, 0.8 }, { 1, 1 } }),
				Lifetime = kit.range(1.4, 1.9),
				Speed = kit.range(0.5 * s, 1.5 * s),
				SpreadAngle = Vector2.new(70, 70),
				Drag = 1.5,
				Acceleration = Vector3.new(0, 0.4 * s, 0),
				Rotation = kit.range(0, 360),
			}, 3)
		end)
	end,
}
