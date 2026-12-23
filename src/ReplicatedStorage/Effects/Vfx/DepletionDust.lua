-- Debris Burst: chunks of the broken object fly out, tumble, bounce and settle with a dust puff.
-- Recolour to the broken material by changing MAT_COLOR / MAT_MATERIAL below.
local MAT_COLOR = Color3.fromRGB(156, 122, 92)
local MAT_MATERIAL = Enum.Material.Slate

return {
	name = "Debris Burst",
	kind = "burst",
	seconds = 2.4,
	camera = "close",
	caster = false,
	dummies = false,
	play = function(ctx)
		local kit = ctx.kit
		local s = ctx.scale
		local floorY = ctx.cf.Position.Y
		local centre = ctx.cf * CFrame.new(0, 2.5 * s, 0)
		local up = Vector3.yAxis
		local dark = MAT_COLOR:Lerp(Color3.new(0, 0, 0), 0.35)
		local light = MAT_COLOR:Lerp(Color3.new(1, 1, 1), 0.25)
		local dust = MAT_COLOR:Lerp(Color3.fromRGB(205, 198, 186), 0.55)
		local dustDark = MAT_COLOR:Lerp(Color3.fromRGB(110, 104, 98), 0.5)

		local core = ctx.anchor(kit.facing(centre.Position, up))
		local ground = ctx.anchor(kit.facing(Vector3.new(centre.X, floorY + 0.15 * s, centre.Z), up))

		-- ANTICIPATION: a crack glint and a few loose chips
		ctx.burst(core, {
			Texture = kit.tex("glint"), Color = ColorSequence.new(Color3.fromRGB(255, 245, 220)),
			LightEmission = 0.8, Size = kit.seq({ { 0, 1 * s }, { 0.5, 3 * s }, { 1, 0 } }),
			Lifetime = kit.range(0.12), Speed = kit.range(0), Rotation = kit.range(0, 360),
		}, 1)
		ctx.burst(core, {
			Texture = kit.tex("shard"), Color = ColorSequence.new(light), LightEmission = 0,
			Size = kit.seq({ { 0, 0.4 * s }, { 1, 0 } }), Lifetime = kit.range(0.3, 0.5),
			Speed = kit.range(4 * s, 8 * s), SpreadAngle = Vector2.new(180, 180),
			Acceleration = Vector3.new(0, -40 * s, 0), Rotation = kit.range(0, 360), RotSpeed = kit.range(-300, 300),
		}, 5)

		ctx.after(0.08, function()
			-- THE HIT: flash + crisp impact lines
			ctx.burst(core, {
				Texture = kit.tex("flash"), Color = ColorSequence.new(Color3.fromRGB(255, 248, 230)),
				LightEmission = 0.6, Size = kit.seq({ { 0, 3 * s }, { 1, 7 * s } }),
				Transparency = kit.seq({ { 0, 0.2 }, { 1, 1 } }), Lifetime = kit.range(0.1, 0.14), Speed = kit.range(0),
			}, 2)
			ctx.burst(core, {
				Texture = kit.tex("impactbook"), Color = ColorSequence.new(Color3.fromRGB(255, 255, 255)),
				FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
				LightEmission = 0.4, Size = kit.seq({ { 0, 6 * s }, { 1, 8 * s } }), Lifetime = kit.range(0.3),
				Speed = kit.range(0), Rotation = kit.range(0, 360), Transparency = kit.seq({ { 0, 0.1 }, { 0.7, 0.4 }, { 1, 1 } }),
			}, 1)

			-- small chips (particles) in the material colour
			ctx.burst(core, {
				Texture = kit.tex("shard"), Color = ColorSequence.new(light, dark), LightEmission = 0,
				Size = kit.seq({ { 0, 0.7 * s, 0.3 * s }, { 0.8, 0.5 * s }, { 1, 0 } }),
				Lifetime = kit.range(0.8, 1.4), Speed = kit.range(18 * s, 38 * s), SpreadAngle = Vector2.new(75, 75),
				Acceleration = Vector3.new(0, -55 * s, 0), Drag = 1, Rotation = kit.range(0, 360),
				RotSpeed = kit.range(-500, 500),
			}, 30)
			ctx.burst(core, {
				Texture = kit.tex("dirt"), Color = ColorSequence.new(MAT_COLOR, dark), LightEmission = 0,
				Size = kit.seq({ { 0, 1.4 * s }, { 0.8, 1.1 * s }, { 1, 0 } }),
				Transparency = kit.seq({ { 0, 0 }, { 0.8, 0.2 }, { 1, 1 } }),
				Lifetime = kit.range(0.6, 1), Speed = kit.range(12 * s, 26 * s), SpreadAngle = Vector2.new(90, 90),
				Acceleration = Vector3.new(0, -45 * s, 0), Drag = 1.5, Rotation = kit.range(0, 360),
				RotSpeed = kit.range(-200, 200),
			}, 12)

			-- dust puff at the break
			ctx.burst(core, {
				Texture = kit.tex("puff"), Color = ColorSequence.new(dust, dustDark), LightEmission = 0,
				Size = kit.seq({ { 0, 2 * s }, { 0.4, 5 * s }, { 1, 7 * s } }),
				Transparency = kit.seq({ { 0, 0.35 }, { 0.5, 0.6 }, { 1, 1 } }),
				Lifetime = kit.range(1, 1.8), Speed = kit.range(6 * s, 15 * s), SpreadAngle = Vector2.new(180, 180),
				Drag = 4, Acceleration = Vector3.new(0, 2 * s, 0), Rotation = kit.range(0, 360),
				RotSpeed = kit.range(-40, 40),
			}, 16)
			ctx.burst(core, {
				Texture = kit.tex("puff"), Color = ColorSequence.new(dust), LightEmission = 0,
				Size = kit.seq({ { 0, 3 * s }, { 1, 8 * s } }), Lifetime = kit.range(0.45, 0.6),
				Speed = kit.range(1 * s, 3 * s), SpreadAngle = Vector2.new(180, 180), Rotation = kit.range(0, 360),
				Transparency = kit.seq({ { 0, 0.25 }, { 1, 1 } }),
			}, 4)

			-- ground dust ring + skirt
			ctx.burst(ground, {
				Texture = kit.tex("softring"), Color = ColorSequence.new(dust),
				Orientation = Enum.ParticleOrientation.VelocityPerpendicular, Speed = kit.range(0.01),
				Size = kit.seq({ { 0, 2 * s }, { 1, 14 * s } }), Transparency = kit.seq({ { 0, 0.45 }, { 1, 1 } }),
				Lifetime = kit.range(0.6), LightEmission = 0,
			}, 1)
			ctx.burst(ground, {
				Texture = kit.tex("puff"), Color = ColorSequence.new(dust, dustDark), LightEmission = 0,
				Size = kit.seq({ { 0, 1.5 * s }, { 1, 5 * s } }), Transparency = kit.seq({ { 0, 0.5 }, { 1, 1 } }),
				Lifetime = kit.range(0.9, 1.5), Speed = kit.range(12 * s, 20 * s), SpreadAngle = Vector2.new(88, 88),
				Drag = 5, Acceleration = Vector3.new(0, 1.5 * s, 0), Rotation = kit.range(0, 360),
			}, 12)
		end)

		-- landing puffs, moved to wherever a chunk hits the floor
		local landAt = ctx.attachment(ground)
		local landing = ctx.emitter(landAt, {
			Texture = kit.tex("puff"), Color = ColorSequence.new(dust), LightEmission = 0,
			Size = kit.seq({ { 0, 0.8 * s }, { 1, 2.6 * s } }), Transparency = kit.seq({ { 0, 0.5 }, { 1, 1 } }),
			Lifetime = kit.range(0.5, 0.9), Speed = kit.range(2 * s, 5 * s), SpreadAngle = Vector2.new(80, 80),
			Drag = 4, Rotation = kit.range(0, 360),
		})

		-- the chunks: real tumbling pieces
		local rng = Random.new()
		local chunks = {}
		local gravity = -60 * s
		ctx.after(0.08, function()
			for i = 1, 14 do
				local size = rng:NextNumber(0.6, 1.5) * s
				local start = centre.Position + Vector3.new(rng:NextNumber(-0.8, 0.8), rng:NextNumber(-0.6, 0.6),
					rng:NextNumber(-0.8, 0.8)) * s
				local part
				if i % 3 == 0 then
					part = ctx.shape("rock", CFrame.new(start), {
						Scale = Vector3.one * size * 1.5, Color = i % 2 == 0 and dark or MAT_COLOR, Material = MAT_MATERIAL,
					})
				else
					part = ctx.anchor(CFrame.new(start),
						Vector3.new(size, size * rng:NextNumber(0.5, 1), size * rng:NextNumber(0.6, 1.1)))
					part.Transparency = 0
					part.Material = MAT_MATERIAL
					part.Color = MAT_COLOR:Lerp(i % 2 == 0 and dark or light, rng:NextNumber(0, 0.6))
				end
				local dir = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))
				dir = if dir.Magnitude > 0.01 then dir.Unit else Vector3.xAxis
				local vel = dir * rng:NextNumber(10, 22) * s + Vector3.new(0, rng:NextNumber(15, 28) * s, 0)
				local axis = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
				axis = if axis.Magnitude > 0.01 then axis.Unit else Vector3.yAxis
				table.insert(chunks, {
					part = part, pos = start, vel = vel, rot = CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0),
					axis = axis, spin = rng:NextNumber(8, 18), half = size * 0.4, landed = false, rest = false,
				})
			end

			ctx.every(function(dt, t)
				for _, c in chunks do
					if not c.rest then
						c.vel += Vector3.new(0, gravity * dt, 0)
						c.pos += c.vel * dt
						if c.pos.Y < floorY + c.half then
							c.pos = Vector3.new(c.pos.X, floorY + c.half, c.pos.Z)
							if not c.landed and c.vel.Y < -8 * s then
								c.landed = true
								landAt.WorldPosition = Vector3.new(c.pos.X, floorY + 0.15 * s, c.pos.Z)
								landing:Emit(3)
							end
							c.vel = Vector3.new(c.vel.X * 0.55, -c.vel.Y * 0.32, c.vel.Z * 0.55)
							c.spin *= 0.55
							if math.abs(c.vel.Y) < 2 * s and c.vel.Magnitude < 2.5 * s then
								c.rest = true
							end
						end
						c.rot = c.rot * CFrame.fromAxisAngle(c.axis, c.spin * dt)
						c.part.CFrame = CFrame.new(c.pos) * c.rot
					end
				end
				return t < 2.4
			end)
		end)

		-- follow-through: settling dust hangs low, chunks shrink and fade
		ctx.after(0.55, function()
			ctx.burst(ground, {
				Texture = kit.tex("smoke"), Color = ColorSequence.new(dust), LightEmission = 0,
				Size = kit.seq({ { 0, 3 * s }, { 1, 6.5 * s } }), Transparency = kit.seq({ { 0, 1 }, { 0.3, 0.65 }, { 1, 1 } }),
				Lifetime = kit.range(1.2, 1.8), Speed = kit.range(2 * s, 6 * s), SpreadAngle = Vector2.new(85, 85),
				Drag = 2, Acceleration = Vector3.new(0, 0.8 * s, 0), Rotation = kit.range(0, 360),
				RotSpeed = kit.range(-20, 20),
			}, 12)
		end)
		ctx.after(1.5, function()
			for _, c in chunks do
				ctx.tween(c.part, 0.8, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				local mesh = c.part:FindFirstChildOfClass("SpecialMesh")
				if mesh then
					ctx.tween(mesh, 0.8, { Scale = mesh.Scale * 0.3 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				else
					ctx.tween(c.part, 0.8, { Size = c.part.Size * 0.3 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				end
			end
		end)
	end,
}
