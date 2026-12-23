local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local events = RS:WaitForChild("GameEvents")
local models = RS:WaitForChild("Assets"):WaitForChild("Models")
local ground = workspace:WaitForChild("Gameplay")
local V = Vector3.new
local Lighting = game:GetService("Lighting")
-- Every tuning number lives in ReplicatedStorage/Shared/Balance (Spanish comments there).
local Balance = require(RS:WaitForChild("Shared"):WaitForChild("Balance"))
local Structures = require(script.Parent:WaitForChild("Aldea"):WaitForChild("Structures"))

local DAY_SECONDS = Balance.Tiempo.DuracionDia -- a full day and night
local colors = {
	Wood = 0xb76a2c, Stone = 0x8796af, Food = 0xe54158, Build = 0xffbd34,
	Water = 0x4fa3e0, Iron = 0x9a6a4f, Herbs = 0x5cb85c, Tools = 0x707884,
	Guard = 0x6b7a8f, Heal = 0x5cb85c, Smith = 0x555a66,
}
-- Every job a villager can be given (Idle included), from Balance.
local JOB_OK = {}
for _, job in ipairs(Balance.OrdenTrabajos) do JOB_OK[job] = true end
-- Limited resources: every trip brings back only a few (the map spots regrow slowly).
local yields = Balance.Recursos.Rendimiento
-- Work takes time: chopping, mining, planting and picking hold the villager there a while.
local workTimes = Balance.Recursos.TiempoTrabajo
local BUILDINGS = Balance.Edificios
local KINDS = Balance.OrdenEdificios
local LOT = {House = true, Farm = true} -- the two kinds that use the GP_ lots and saved models
local GROW_TIME = Balance.Recursos.TiempoCultivo -- seconds a planted crop takes to ripen on a farm
local MEAL_EVERY = Balance.Necesidades.ComidaCada
local GROW_EVERY = Balance.Poblacion.NuevoAldeanoCada -- a new villager arrives this often when there is food and a free bed
local GROW_COST = Balance.Poblacion.CostoNuevoAldeano
local NEEDS = Balance.Necesidades
local DANGER = Balance.Peligros
local HAPPY = Balance.Felicidad
local NAMES = Balance.Nombres
local SEASON_NAMES = NAMES.Estaciones
local MAX_SLOTS = 80 -- worker slot attributes cleared on every (re)start

-- New remotes, created once (the place's own GameEvents keep their names).
local function remote(name)
	local r = events:FindFirstChild(name)
	if not r then
		r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = events
	end
	return r
end
local alertRemote = remote("VillageAlert") -- server -> client: (text, level)
local restartRemote = remote("RestartVillage") -- client -> server: no arguments

-- Wolves, graves and other passing things live here, outside Gameplay (no obstacles).
local dangerFolder = workspace:FindFirstChild("Peligros")
if not dangerFolder then
	dangerFolder = Instance.new("Folder")
	dangerFolder.Name = "Peligros"
	dangerFolder.Parent = workspace
end

local function point(key)
	return ground["GP_"..key].Position
end

local function hex(color)
	return Color3.fromHex(string.format("%06x", color))
end

local function flat(v)
	return V(v.X, 0, v.Z)
end

local function place(key, template, height, width, color)
	local part = Instance.new("Part")
	part.Name = key
	part.Anchored = true
	part.CanCollide = false
	part.Size = V(width, height, width)
	part.CFrame = ground["GP_"..key].CFrame * CFrame.new(0, height/2, 0)
	part.Color = hex(color)
	part:SetAttribute("Template", template)
	part:AddTag(template)
	part.Parent = ground["GP_"..key]
	return part
end

-- The invisible footprint of a new building (its look is a "Visual" model inside).
-- Template marks it as an obstacle for placement and villager paths.
local function base(name, template, cf, size)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = size
	part.CFrame = cf * CFrame.new(0, size.Y / 2, 0)
	part:SetAttribute("Template", template)
	part.Parent = ground
	return part
end

local function getThings()
	local ok, things = pcall(function()
		return require(script.Parent:WaitForChild("Kits", 5):WaitForChild("Build", 5):WaitForChild("Things", 5))
	end)
	return if ok then things else nil
end

local owner
local function start(p)
	if owner then return end
	owner = p
	local function set(k, v) p:SetAttribute(k, v) end
	local function get(k) return p:GetAttribute(k) end
	local function num(k) return tonumber(p:GetAttribute(k)) or 0 end

	-- -------- Starting state --------
	local initial = {Stage="Camp", Population=Balance.Poblacion.Inicial, PopulationLimit=Balance.Poblacion.CamasCampamento,
		CanAdvance=false, GameOver=false, GameOverReason="", Day=1, Season=SEASON_NAMES[1], SeasonIndex=1, Year=1,
		IsNight=false, Happiness=HAPPY.Inicial, AvgHealth=100, AvgHunger=100, Sick=0, Cold=0, Homeless=0,
		Alerts="", Defense=0, Guards=0, HeatNeed=0, MealIn=MEAL_EVERY, DaysSurvived=1, Deaths=0,
		Capacity=Balance.Recursos.CapacidadBase}
	for k, v in pairs(Balance.Recursos.Inicio) do initial[k] = v end
	for k, v in pairs(initial) do set(k, v) end
	local stageIndex = Balance.indiceEtapa
	for _, kind in ipairs(KINDS) do
		set(kind, if stageIndex(BUILDINGS[kind].desbloqueo) <= 1 then "Empty" else "Locked")
		set(kind.."s", 0)
	end
	for i = 1, MAX_SLOTS do
		for _, suffix in ipairs({"Job", "Name", "Health", "Status"}) do set("Worker"..i..suffix, nil) end
	end
	if get("RecordPopulation") == nil then set("RecordPopulation", 0) end
	if get("RecordDays") == nil then set("RecordDays", 0) end

	-- Storage: every capped resource stops at the village's capacity.
	local capped = {}
	for _, k in ipairs(Balance.Recursos.ConLimite) do capped[k] = true end
	local function capacity()
		return Balance.Recursos.CapacidadBase + num("Warehouses") * Balance.Recursos.CapacidadPorAlmacen
	end
	local function add(k, v)
		local current = num(k)
		local value = current + v
		if capped[k] and v > 0 then value = math.min(value, math.max(current, capacity())) end
		set(k, math.max(0, value))
	end
	local function canPay(cost)
		for k, n in pairs(cost) do
			if num(k) < n then return false end
		end
		return true
	end
	local function pay(cost)
		for k, n in pairs(cost) do add(k, -n) end
	end
	local function refund(cost)
		for k, n in pairs(cost) do add(k, n) end
	end

	-- Remember what this session changes in the world, so it can be put back.
	local lotOrigin = {House=ground.GP_House.CFrame, Farm=ground.GP_Farm.CFrame}
	local baseClock = Lighting.ClockTime
	local baseBrightness = Lighting.Brightness
	local baseAmbient = Lighting.Ambient
	local baseOutdoor = Lighting.OutdoorAmbient

	local connections = {}
	local camp = place("Camp", "Camp", 4.6, 6, 0xff872d)
	local nodes, sites, workers, built = {}, {}, {}, {}
	local structures = {} -- kind -> finished building parts
	for _, kind in ipairs(KINDS) do structures[kind] = {} end
	local claims = {} -- farm plot -> worker tending it, so two never work one field
	local plotNext = {} -- farm plot -> next time its sprouts are redrawn
	local plotLast = {} -- farm plot -> last growth update
	local gameOver = false
	local restartRequested = false

	-- Shared clock state (updated by updateSky).
	local clock = {hour = baseClock, day = 1, season = 1, night = false}

	local function alert(text, level)
		alertRemote:FireClient(p, text, level or "info")
	end

	for k, data in pairs({Wood={"Timber",5.2}, Stone={"Quarry",3.8}, Food={"Berries",5.1}}) do
		local part = place(k, data[1], data[2], 6, colors[k])
		part:AddTag("ResourceSpot")
		part:SetAttribute("Remaining", 3)
		part:SetAttribute("Sunk", 0)
		nodes[k] = part
		-- When the resource manager refills the spot (next node), raise it back up
		-- so it doesn't sink a bit lower with every node forever.
		local last = 3
		table.insert(connections, part:GetAttributeChangedSignal("Remaining"):Connect(function()
			local r = part:GetAttribute("Remaining") or 0
			if r > last then
				local sunk = part:GetAttribute("Sunk") or 0
				if sunk > 0 then
					part.Position += V(0, sunk, 0)
					part:SetAttribute("Sunk", 0)
				end
			end
			last = r
		end))
	end

	local function harvest(k)
		local part = nodes[k]
		-- Each pick takes 1 remaining. The resource manager (Resources.server)
		-- watches Remaining to advance to the next node and regrows used ones.
		local left = (part:GetAttribute("Remaining") or 0) - 1
		if left < 0 then
			return false
		end
		part:SetAttribute("Remaining", left)
		local drop = part.Size.Y * .29
		part.Position -= V(0, drop, 0)
		part:SetAttribute("Sunk", (part:GetAttribute("Sunk") or 0) + drop)
		return true
	end
	local function spotEmpty(k)
		return nodes[k] and (nodes[k]:GetAttribute("Remaining") or 0) <= 0
	end

	-- Each chapter of the settlement: what it takes to reach the next stage (Balance.Etapas).
	local chapters = Balance.Etapas
	local function ready()
		if gameOver then return false end
		local goal = chapters[get("Stage")]
		if not goal then return false end
		for k, target in pairs(goal) do
			if k ~= "stage" and num(k) < target then return false end
		end
		return true
	end

	-- -------- Season helpers --------
	local function seasonInfo()
		return Balance.Estaciones[clock.season] or Balance.Estaciones[1]
	end
	local plagueUntil = 0
	local function foodYield(base)
		local mult = seasonInfo().cosecha
		if time() < plagueUntil then mult *= DANGER.Plaga.Cosecha end
		return math.max(1, math.floor(base * mult + 0.5))
	end
	local function heatNeed()
		return math.ceil(#structures.House * Balance.Frio.LenaPorCasa) + Balance.Frio.LenaCampamento
	end
	-- Tools make every job faster (a share of the time is saved).
	local function speed()
		local share = math.min(1, num("Tools") / math.max(1, #workers))
		return 1 - Balance.Herramientas.Bonus * share
	end
	local function maxTools()
		return math.max(1, math.ceil(#workers * Balance.Herramientas.MaxPorAldeano))
	end
	-- Ánimo derivado del bienestar del aldeano (sed/hambre/salud/estado).
	local function animoDe(w, avgHealth)
		local a = HAPPY.Inicial
		if w.hunger >= NEEDS.SaciedadMax * 0.6 then a += 25 end
		if w.health <= 0 then return 0 end
		if w.health >= 80 then a += 20 end
		if w.cold or w.sick or w.hunger <= 0 then a -= 40 end
		if avgHealth >= 80 then a += 10 end
		return math.clamp(a, 0, 100)
	end
	-- Multiplicador de tiempo de un trabajo para un aldeano concreto (>= 1).
	local function efectoVillager(w, jobKey)
		local mult = 1
		if w.trait and w.trait.trabajo == jobKey then mult *= w.trait.mult end
		if w.ability and w.ability.trabajo == jobKey then mult *= w.ability.mult end
		mult *= 1 + Balance.Heridas.TrabajoLento * (w.wounds or 0)
		if w.mood < HAPPY.Bajo then mult *= HAPPY.Lento end
		return mult
	end
	-- Replica el carácter del aldeano para la interfaz.
	local function pubPerfil(i)
		local w = workers[i]
		if not w then return end
		set("Worker"..i.."Trait", w.trait and w.trait.nombre or "")
		set("Worker"..i.."Ability", w.ability and w.ability.nombre or "")
		set("Worker"..i.."Mood", math.floor(w.mood + 0.5))
		set("Worker"..i.."Wounds", w.wounds or 0)
	end

	-- -------- Workers: slots, names, identity --------
	local nextId = 0
	local function publishSlot(i)
		local w = workers[i]
		if w then
			set("Worker"..i.."Job", w.job)
			set("Worker"..i.."Name", w.name)
			set("Worker"..i.."Health", math.floor(w.health + 0.5))
			set("Worker"..i.."Status", w.status or "")
			pubPerfil(i)
		else
			for _, suffix in ipairs({"Job", "Name", "Health", "Status", "Trait", "Ability", "Mood", "Wounds"}) do set("Worker"..i..suffix, nil) end
		end
	end
	local function lane(i)
		return (i % 5) - 2
	end
	local function homeFor(i)
		local campPos = point("Camp")
		if i <= 3 then return campPos + V((i-2)*5, 0, 5) end
		local a = i * 2.4
		local r = 8 + (i % 3) * 3
		return campPos + V(math.cos(a) * r, 0, 5 + math.sin(a) * r)
	end

	local function assign(i, k, byPlayer)
		i = tonumber(i)
		-- Remote input: only whole worker numbers and job names (strings) get through.
		if not i or i ~= i or i % 1 ~= 0 or type(k) ~= "string" then return end
		if i == 0 then i = 1 end
		local w = workers[i]
		if not w or not JOB_OK[k] then return end
		if byPlayer then w.auto = false end
		if w.job == k then return end
		w.job = k
		w.auto = not byPlayer
		w.plot = nil
		if not w.load then
			w.route = nil
			w.rig:SetAttribute("GatherProgress", 0)
		end
		w.since = nil
		w.rig:SetAttribute("Job", k)
		set("Worker"..i.."Job", k)
		events.WorkerAssign:FireClient(p, w.rig, k)
	end
	local function listen(remoteEvent, fn)
		table.insert(connections, remoteEvent.OnServerEvent:Connect(function(sender, ...)
			if sender == p then fn(...) end
		end))
	end

	-- -------- Ordering buildings (the Build kit places, VillagePlacement sets <Kind>Spot) --------
	local function order(k)
		local info = BUILDINGS[k]
		if gameOver or not info or get(k) ~= "Empty" then return end
		local at
		if LOT[k] then
			sites[k] = place(k, k.."Frame", k == "House" and 7.1 or 2.8, 16, 0xbc783f)
			at = point(k)
		else
			local spot = get(k.."Spot")
			if typeof(spot) ~= "Vector3" then return end
			local turn = tonumber(get(k.."Turn")) or 0
			local cf = CFrame.new(spot) * CFrame.Angles(0, (turn % 4) * math.pi / 2, 0)
			sites[k] = base(k, k.."Frame", cf, info.size)
			Structures.scaffold(info.size, cf).Parent = sites[k]
			at = spot
		end
		sites[k]:AddTag("ConstructionSite")
		set(k, "Ordered")
		events.BuildingOrdered:FireAllClients(p, at, k)
	end
	listen(events.OrderBuilding, function(k)
		if type(k) == "string" then order(k) end
	end)
	for _, kind in ipairs(KINDS) do
		table.insert(connections, p:GetAttributeChangedSignal(kind.."Spot"):Connect(function()
			order(kind)
		end))
	end
	listen(events.AdvanceVillage, function()
		local goal = chapters[get("Stage")]
		if not goal or not ready() then return end
		set("Stage", goal.stage)
		set("CanAdvance", false)
		events.VillageAdvance:FireAllClients(p, point("Camp"), goal.stage)
		-- New buildings open up with the new stage.
		local reached = stageIndex(goal.stage)
		for _, kind in ipairs(KINDS) do
			if get(kind) == "Locked" and stageIndex(BUILDINGS[kind].desbloqueo) <= reached then
				set(kind, "Empty")
			end
		end
		if chapters[goal.stage] then
			-- Finished buildings stay put; the next chapter opens its sites on free lots.
			if get("House") ~= "Ordered" and get("House") ~= "Delivering" then ground.GP_House.Position = V(-34, 0.55, 22) end
			if get("Farm") ~= "Ordered" and get("Farm") ~= "Delivering" then ground.GP_Farm.Position = V(48, 0.65, -10) end
		end
	end)

	local function recountBeds()
		set("Houses", #structures.House)
		set("PopulationLimit", Balance.Poblacion.CamasCampamento + #structures.House * (BUILDINGS.House.camas or 1))
	end

	local function finish(k)
		local info = BUILDINGS[k]
		local old = sites[k]
		local done
		if LOT[k] then
			old:Destroy()
			done = place(k, k, k == "House" and 22.4 or 7.7, 20, 0xc88447)
			done.Parent = ground
		else
			local cf = old.CFrame * CFrame.new(0, -old.Size.Y / 2, 0)
			old:Destroy()
			done = base(k, k, cf, info.size)
			done:AddTag(k)
			Structures.building(k, cf).Parent = done
		end
		sites[k] = nil
		table.insert(built, done) -- tracked so every chapter's buildings get cleaned up
		table.insert(structures[k], done)
		set(k.."s", #structures[k])
		-- The lot is free again: more of the same can be built (the kit keeps the limit).
		set(k, "Empty")
		if k == "House" then recountBeds() end
		if k == "Farm" then done:SetAttribute("CropState", "Empty") end
		if k == "Warehouse" then set("Capacity", capacity()) end
		events.BuildingComplete:FireAllClients(p, flat(done.Position), k)
	end
	local function act(w, name)
		if (w.rig:GetAttribute("Action") or "") ~= name then w.rig:SetAttribute("Action", name) end
	end
	local function cargo(w, k)
		w.load = k
		w.route = nil
		w.rig:SetAttribute("GatherProgress", 0)
		w.rig:SetAttribute("Action", "")
		w.rig:SetAttribute("WorkAt", nil)
		w.rig:SetAttribute("Carrying", k or "")
		w.pack.Transparency = k and 0 or 1
		if k then w.pack.Color = hex(colors[k] or colors.Build) end
	end
	local function addWorker(i)
		nextId += 1
		local rig = models.Worker:Clone()
		rig.Name = "Worker"..nextId -- unique, so cards and routes never mix two villagers
		local home = homeFor(i)
		rig:PivotTo(CFrame.new(home + V(0, 3, 0)))
			local list = NAMES.Aldeanos
			local name = list[(nextId - 1) % #list + 1]
			if nextId > #list then name ..= " " .. (math.floor((nextId - 1) / #list) + 1) end
			rig.Humanoid.DisplayName = name
			rig.Humanoid.WalkSpeed = 8
			rig:AddTag("Worker")
			rig.Parent = ground
			-- Carácter: un rasgo y una habilidad (aceleran un trabajo concreto), un
			-- ánimo inicial y sin heridas. El servidor los replica para la interfaz.
			local trait = Balance.Rasgos[math.random(1, #Balance.Rasgos)]
			local ability = Balance.Habilidades[math.random(1, #Balance.Habilidades)]
			local w = {rig=rig, home=home, job="Idle", pack=rig.UpperTorso.Cargo, name=name,
				hunger=NEEDS.SaciedadMax, health=100, sick=false, sickUntil=0, cold=false, status="", auto=true,
				trait=trait, ability=ability, mood=HAPPY.Inicial, wounds=0}
		workers[i] = w
		cargo(w, nil)
		rig:SetAttribute("Job", "Idle")
		rig:SetAttribute("VillagerName", name)
		publishSlot(i)
		return w
	end
	for i = 1, Balance.Poblacion.Inicial do addWorker(i) end
	listen(events.AssignWorker, function(i, k) assign(i, k, true) end)

	local function arrive(w, target, subject, key, startAt, span)
		local delta = (w.rig.HumanoidRootPart.Position - target) * V(1, 0, 1)
		-- VillagerNav owns movement: it walks the villager to this NavTarget.
		w.rig:SetAttribute("NavTarget", V(target.X, 0, target.Z))
		if subject then
			w.route = w.route or math.max(delta.Magnitude, 2)
			local fraction = 1 - math.clamp((delta.Magnitude - 2) / w.route, 0, 1)
			subject:SetAttribute(key, math.max(subject:GetAttribute(key) or 0, startAt + span * fraction))
		end
		return delta.Magnitude <= 4
	end
	local function timed(w, now, duration)
		w.since = w.since or now
		w.rig:SetAttribute("GatherProgress", .3 + .3 * math.min(1, (now - w.since) / duration))
		return now - w.since >= duration
	end

	-- -------- Farm fields --------
	local function isFarm(part)
		return part:IsA("BasePart") and part.Name == "Farm" and part:GetAttribute("Template") == "Farm"
	end
	local function farmOf(state)
		for _, part in ipairs(ground:GetChildren()) do
			if isFarm(part) and part:GetAttribute("CropState") == state then return part end
		end
		return nil
	end
	-- A field in this state that no other worker is tending right now.
	local function freeFarm(w, state)
		for _, part in ipairs(ground:GetChildren()) do
			if isFarm(part) and part:GetAttribute("CropState") == state then
				local c = claims[part]
				if not c or c == w or c.plot ~= part or c.job ~= "Food" or c.load or not c.rig.Parent then
					return part
				end
			end
		end
		return nil
	end
	local function hasFarm()
		for _, part in ipairs(ground:GetChildren()) do
			if isFarm(part) then return true end
		end
		return false
	end
	local function plotFront(plot)
		local pos = (plot.CFrame * CFrame.new(0, 0, 10)).Position
		return V(pos.X, 0, pos.Z)
	end
	local function plotInside(plot)
		local pos = (plot.CFrame * CFrame.new(0, 0, 1.6)).Position
		return V(pos.X, 0, pos.Z)
	end
	-- The framed shell rises out of the ground as the builder hammers it up.
	-- Its resting pivot is stored on the frame itself, so it is never re-read
	-- from an already lowered position.
	local function raiseFrame(site, frac)
		local copy = site:FindFirstChild("HouseFrame") or site:FindFirstChild("FarmFrame") or site:FindFirstChild("Visual")
		if not copy then return end
		local basePivot = copy:GetAttribute("BasePivot")
		if typeof(basePivot) ~= "CFrame" then
			basePivot = copy:GetPivot()
			copy:SetAttribute("BasePivot", basePivot)
			local _, size = copy:GetBoundingBox()
			copy:SetAttribute("FrameHeight", size.Y)
		end
		copy:PivotTo(basePivot - V(0, (copy:GetAttribute("FrameHeight") or 0) * (1 - frac), 0))
	end
	local ROW_Z = {-4.9, -1.6, 1.6, 4.9}
	local COL_X = {-6.8, -3.4, 0, 3.4, 6.8}
	local SPROUT_LO, SPROUT_HI = Color3.fromRGB(168,224,120), Color3.fromRGB(94,170,52)
	local function drawCrop(plot, growth)
		local sprouts = plot:FindFirstChild("Crops")
		if not sprouts then
			sprouts = Instance.new("Folder")
			sprouts.Name = "Crops"
			for _, z in ipairs(ROW_Z) do
				for _, x in ipairs(COL_X) do
					local s = Instance.new("Part")
					s.Name = "Sprout"
					s.Anchored = true
					s.CanCollide = false
					s.CanQuery = false
					s.CanTouch = false
					s.Material = Enum.Material.SmoothPlastic
					s:SetAttribute("Col", x)
					s:SetAttribute("Row", z)
					s.Parent = sprouts
				end
			end
			sprouts.Parent = plot
		end
		local cf = plot.CFrame
		local h = 0.5 + 2.7 * growth
		local size = V(0.5, h, 0.5)
		local color = SPROUT_LO:Lerp(SPROUT_HI, growth)
		for _, s in ipairs(sprouts:GetChildren()) do
			s.Size = size
			s.Color = color
			s.CFrame = cf * CFrame.new(s:GetAttribute("Col"), 0.85 - plot.Size.Y/2 + h/2, s:GetAttribute("Row"))
		end
	end
	local function plantCrop(plot, now)
		plot:SetAttribute("CropState", "Growing")
		plot:SetAttribute("CropGrowth", 0)
		plot:SetAttribute("PlantedAt", now)
		plotLast[plot] = now
		drawCrop(plot, 0)
	end
	local function clearCrop(plot)
		plot:SetAttribute("CropState", "Empty")
		plot:SetAttribute("CropGrowth", 0)
		plotLast[plot] = nil
		local sprouts = plot:FindFirstChild("Crops")
		if sprouts then sprouts:Destroy() end
	end
	local function ripen(plot)
		plot:SetAttribute("CropState", "Ripe")
		plot:SetAttribute("CropGrowth", 1)
		plotLast[plot] = nil
		drawCrop(plot, 1)
	end
	local growth = {} -- farm plot -> exact growth (the attribute is only redrawn in steps)
	local function updatePlots(now)
		local rate = seasonInfo().crecimiento
		for _, plot in ipairs(ground:GetChildren()) do
			if isFarm(plot) then
				local state = plot:GetAttribute("CropState")
				if state == nil then
					plot:SetAttribute("CropState", "Empty")
					state = "Empty"
				end
				if state == "Growing" then
					-- Growth adds up over time, so a season change speeds or slows it smoothly.
					local last = plotLast[plot] or now
					plotLast[plot] = now
					local g = (growth[plot] or plot:GetAttribute("CropGrowth") or 0) + (now - last) * rate / GROW_TIME
					growth[plot] = g
					if g >= 1 then
						growth[plot] = nil
						ripen(plot)
					elseif now >= (plotNext[plot] or 0) then
						-- Per-field timer: every farm grows visibly, not only the first one.
						plotNext[plot] = now + 0.15
						if g - (plot:GetAttribute("CropGrowth") or 0) >= 0.02 then
							plot:SetAttribute("CropGrowth", g)
							drawCrop(plot, g)
						end
					end
				else
					growth[plot] = nil
				end
			end
		end
	end

	-- -------- Buildings that jobs work at --------
	local function buildingFor(kind, i)
		local list = structures[kind]
		if not list or #list == 0 then return nil end
		local b = list[(i - 1) % #list + 1]
		return if b.Parent then b else nil
	end
	local function frontOf(b, i)
		local pos = (b.CFrame * CFrame.new(lane(i) * 1.6, 0, b.Size.Z / 2 + 2.5)).Position
		return V(pos.X, 0, pos.Z)
	end
	local function sickWorker()
		local pick
		for _, w in ipairs(workers) do
			if w.sick and (not pick or w.health < pick.health) then pick = w end
		end
		return pick
	end
	local function goHome(w)
		act(w, "")
		w.since = nil
		w.rig:SetAttribute("GatherProgress", 0)
		w.rig:SetAttribute("WorkAt", nil)
		arrive(w, w.home)
	end

	local function step(w, i, now)
		local k = w.load or w.job
		w.onDuty = false
		if w.site then
			local site = sites[w.site]
			local cost = BUILDINGS[w.site].costo
			if not site or not site.Parent then
				-- The site is gone: give the materials back and drop the load,
				-- instead of carrying "Build" home forever.
				if get(w.site) == "Delivering" then set(w.site, "Empty") end
				refund(cost)
				w.site, w.buildT = nil, nil
				cargo(w, nil)
				return
			end
			local offset = if LOT[w.site] then (if w.site == "House" then 11 else -11) else site.Size.X / 2 + 2.5
			-- Stand beside the wall that matches the site's rotation.
			local cf = site.CFrame
			local target = cf.Position + cf.RightVector * offset
			if arrive(w, V(target.X, 0, target.Z), site, "Delivery", .15, .5) then
				act(w, "Build")
				w.rig:SetAttribute("WorkAt", site.Position)
				w.buildT = w.buildT or now
				local frac = math.clamp((now - w.buildT) / ((BUILDINGS[w.site].tiempo or workTimes.Build) * speed() * efectoVillager(w, "Build")), 0, 1)
				site:SetAttribute("BuildProgress", frac)
				-- Never let the bar jump back from the delivery value.
				site:SetAttribute("Delivery", math.max(site:GetAttribute("Delivery") or 0, .15 + .8 * frac))
				w.rig:SetAttribute("GatherProgress", .3 + .3 * frac)
				raiseFrame(site, frac)
				if frac >= 1 then
					finish(w.site)
					w.site, w.buildT = nil, nil
					cargo(w, nil)
				end
			else
				act(w, "")
			end
		elseif w.load then
			if arrive(w, w.home, w.rig, "GatherProgress", .6, .4) then
				if yields[k] then
					add(k, if k == "Food" then foodYield(yields.Food) else yields[k])
					events.ResourceGathered:FireAllClients(p, w.home, k, w.rig)
				end
				cargo(w, nil)
			end
		elseif k == "Build" then
			if not arrive(w, w.home) then return end
			for _, site in ipairs(KINDS) do
				local cost = BUILDINGS[site].costo
				if get(site) == "Ordered" and sites[site] and canPay(cost) then
					pay(cost)
					set(site, "Delivering")
					w.site = site
					sites[site]:SetAttribute("Delivery", .15)
					cargo(w, k)
					break
				end
			end
		elseif k == "Food" then
			-- A finished farm is worked first: pick a ripe field, else plant an empty one.
			local ripe = freeFarm(w, "Ripe")
			local plot = ripe or freeFarm(w, "Empty")
			if plot then
				if w.plot ~= plot then
					w.plot = plot
					w.since = nil -- a new field starts its own timer
				end
				claims[plot] = w
				if arrive(w, plotInside(plot)) then
					act(w, if ripe then "Harvest" else "Plant")
					local aim = (plot.CFrame * CFrame.new(0, 0, 5)).Position
					w.rig:SetAttribute("WorkAt", V(aim.X, 0, aim.Z))
					if timed(w, now, (if ripe then workTimes.Harvest else workTimes.Plant) * speed() * efectoVillager(w, "Farm")) then
						w.since = nil
						act(w, "")
						w.rig:SetAttribute("WorkAt", nil)
						claims[plot] = nil
						w.plot = nil
						local state = plot:GetAttribute("CropState")
						if ripe and state == "Ripe" then
							clearCrop(plot)
							cargo(w, "Food")
						elseif not ripe and state == "Empty" then
							plantCrop(plot, now)
							w.rig:SetAttribute("GatherProgress", 0)
						else
							w.rig:SetAttribute("GatherProgress", 0)
						end
					end
				else
					act(w, "")
				end
			elseif not spotEmpty("Food") then
				w.plot = nil
				-- No field to tend: forage the berry patches on the map.
				local approach = V(lane(i)*3.5, 0, -5)
				if arrive(w, point("Food") + approach, w.rig, "GatherProgress", 0, .3) then
					act(w, "Forage")
					w.rig:SetAttribute("WorkAt", point("Food"))
					if timed(w, now, workTimes.Food * speed() * efectoVillager(w, "Food")) then
						w.since = nil
						act(w, "")
						if harvest("Food") then
							cargo(w, "Food")
						else
							w.rig:SetAttribute("GatherProgress", 0)
						end
					end
				else
					act(w, "")
				end
			else
				-- Nothing to gather: wait by a growing field, or at home.
				w.plot = nil
				act(w, "")
				w.since = nil
				w.rig:SetAttribute("GatherProgress", 0)
				local growing = farmOf("Growing")
				arrive(w, if growing then plotFront(growing) else w.home)
			end
		elseif k == "Water" or k == "Iron" then
			-- Draw water at a well / dig iron at a mine, then carry it home.
			local b = buildingFor(Balance.TrabajoEdificio[k], i)
			if not b then return goHome(w) end
			if arrive(w, frontOf(b, i), w.rig, "GatherProgress", 0, .3) then
				act(w, if k == "Iron" then "Mine" else "Forage")
				w.rig:SetAttribute("WorkAt", flat(b.Position))
				if timed(w, now, workTimes[k] * speed() * efectoVillager(w, k)) then
					w.since = nil
					act(w, "")
					cargo(w, k)
				end
			else
				act(w, "")
			end
		elseif k == "Heal" then
			-- The healer works at the hut: cures the sickest villager with herbs,
			-- or grows herbs when nobody needs them.
			local b = buildingFor("Healer", i)
			if not b then return goHome(w) end
			if arrive(w, frontOf(b, i), w.rig, "GatherProgress", 0, .3) then
				local patient = sickWorker()
				local curing = patient ~= nil and num("Herbs") >= Balance.Enfermedad.HierbasPorCura
				act(w, "Forage")
				w.rig:SetAttribute("WorkAt", flat(b.Position))
				if timed(w, now, (if curing then workTimes.Heal else workTimes.Herbs) * speed() * efectoVillager(w, "Heal")) then
					w.since = nil
					w.rig:SetAttribute("GatherProgress", 0)
					patient = sickWorker()
					if curing and patient and num("Herbs") >= Balance.Enfermedad.HierbasPorCura then
						add("Herbs", -Balance.Enfermedad.HierbasPorCura)
						patient.sick = false
						patient.health = math.min(100, patient.health + Balance.Enfermedad.SaludAlCurar)
						alert(patient.name .. " se ha curado.", "bien")
					else
						add("Herbs", yields.Herbs)
						events.ResourceGathered:FireAllClients(p, flat(b.Position), "Herbs", w.rig)
					end
				end
			else
				act(w, "")
			end
		elseif k == "Smith" then
			-- The smith turns wood and iron into tools at the forge.
			local b = buildingFor("Forge", i)
			if not b then return goHome(w) end
			local tools = Balance.Herramientas
			local canForge = num("Wood") >= tools.CostoMadera and num("Iron") >= tools.CostoHierro and num("Tools") < maxTools()
			if arrive(w, frontOf(b, i), w.rig, "GatherProgress", 0, .3) then
				if not canForge then
					act(w, "")
					w.since = nil
					w.rig:SetAttribute("GatherProgress", 0)
					return
				end
				act(w, "Build")
				w.rig:SetAttribute("WorkAt", flat(b.Position))
				if timed(w, now, workTimes.Smith * speed() * efectoVillager(w, "Smith")) then
					w.since = nil
					w.rig:SetAttribute("GatherProgress", 0)
					if num("Wood") >= tools.CostoMadera and num("Iron") >= tools.CostoHierro then
						add("Wood", -tools.CostoMadera)
						add("Iron", -tools.CostoHierro)
						add("Tools", 1)
						events.ResourceGathered:FireAllClients(p, flat(b.Position), "Tools", w.rig)
					end
				end
			else
				act(w, "")
			end
		elseif k == "Guard" then
			-- The guard keeps watch beside a tower (counts for the night defence).
			local b = buildingFor("Watchtower", i)
			if not b then return goHome(w) end
			act(w, "")
			w.rig:SetAttribute("GatherProgress", 0)
			w.onDuty = arrive(w, frontOf(b, i))
			w.dutyTower = b
		elseif nodes[k] then
			-- Wood and Stone: walk to the spot, then chop / mine for a while.
			local approach = if k == "Wood" then V(4.5, 0, lane(i)*3.5) else V(lane(i)*3.5, 0, 4.5)
			if spotEmpty(k) then
				act(w, "")
				w.since = nil
				w.rig:SetAttribute("GatherProgress", 0)
				arrive(w, w.home)
			elseif arrive(w, point(k) + approach, w.rig, "GatherProgress", 0, .3) then
				act(w, if k == "Wood" then "Chop" else "Mine")
				w.rig:SetAttribute("WorkAt", point(k))
				if timed(w, now, (if k == "Wood" then workTimes.Wood else workTimes.Stone) * speed() * efectoVillager(w, k)) then
					w.since = nil
					act(w, "")
					if harvest(k) then
						cargo(w, k)
					else
						w.rig:SetAttribute("GatherProgress", 0)
					end
				end
			else
				act(w, "")
			end
		else
			act(w, "")
			arrive(w, w.home)
		end
	end

	-- -------- Defence (wolves) --------
	local function defense()
		local d = DANGER.Lobos
		local guarded = 0
		local seen = {}
		for _, w in ipairs(workers) do
			if w.job == "Guard" and w.onDuty and w.dutyTower and not seen[w.dutyTower] then
				seen[w.dutyTower] = true
				guarded += 1
			end
		end
		return #structures.Wall * d.DefensaEmpalizada + #structures.Watchtower * d.DefensaTorre + guarded * d.DefensaGuardia, guarded
	end
	local function threat()
		local d = DANGER.Lobos
		return d.FuerzaBase + clock.day * d.FuerzaPorDia + #workers * d.FuerzaPorAldeano
	end

	-- -------- Villager autonomy --------
	local autoAt = 0
	local wolvesAt = nil -- time the announced wolf attack arrives
	local fires = {} -- burning house -> {endsAt, putOutAt}
	local function countJob(k)
		local n = 0
		for _, w in ipairs(workers) do
			if w.job == k then n += 1 end
		end
		return n
	end
	local function hasJob(k)
		return countJob(k) > 0
	end
	local function hasSupply(k)
		if k == "Food" then return hasFarm() or not spotEmpty("Food") end
		return nodes[k] ~= nil and get(k.."Empty") ~= true
	end
	local function sickCount()
		local n = 0
		for _, w in ipairs(workers) do
			if w.sick then n += 1 end
		end
		return n
	end
	-- How many villagers a building job wants right now (one per building at most).
	local function desired(k)
		local kind = Balance.TrabajoEdificio[k]
		local n = kind and #structures[kind] or 0
		if n == 0 then return 0 end
		local auto = Balance.Auto
		local want = false
		if k == "Guard" then
			want = clock.night or wolvesAt ~= nil
		elseif k == "Heal" then
			want = sickCount() > 0 or num("Herbs") < auto.ReservaHierbas
		elseif k == "Water" then
			want = num("Water") < math.min(capacity(), auto.ReservaAgua + #workers) or next(fires) ~= nil
		elseif k == "Iron" then
			want = num("Iron") < math.min(capacity(), auto.ReservaHierro)
		elseif k == "Smith" then
			local tools = Balance.Herramientas
			want = num("Tools") < maxTools() and num("Wood") >= tools.CostoMadera and num("Iron") >= tools.CostoHierro
		end
		return if want then n else 0
	end
	-- Every half second the crew re-thinks its orders.
	local function autoWork()
		if gameOver or #workers == 0 then return end
		local free, managed = {}, {}
		for i, w in ipairs(workers) do
			if not w.load and not w.site then
				table.insert(free, i)
				if w.auto or w.job == "Idle" then table.insert(managed, i) end
			end
		end
		local function needOf(k)
			local chapter = chapters[get("Stage")]
			local need = (chapter and chapter[k] or 0) - num(k)
			for _, kind in ipairs(KINDS) do
				if get(kind) == "Ordered" then need += BUILDINGS[kind].costo[k] or 0 end
			end
			local auto = Balance.Auto
			if k == "Food" then
				need = math.max(need, #workers * auto.ReservaComida * NEEDS.ComidaPorAldeano - num("Food"))
			elseif k == "Wood" then
				if clock.season >= 3 then need = math.max(need, heatNeed() * auto.ReservaLena - num("Wood")) end
				if #structures.Forge > 0 and num("Tools") < maxTools() then
					need = math.max(need, Balance.Herramientas.CostoMadera * 2 - num("Wood"))
				end
			end
			if capped[k] and num(k) >= capacity() then return 0 end
			return need
		end
		local function capOf(k)
			return math.clamp(math.ceil(math.max(needOf(k), 1) / math.max(1, yields[k] or 1)), 1, Balance.Auto.MaxPorTrabajo)
		end
		local function wanted(k)
			if not hasSupply(k) then return false end
			if k == "Food" and num("Food") == 0 then return true end
			return needOf(k) > 0
		end
		if num("Food") == 0 and hasSupply("Food") and not hasJob("Food") then
			local pick, pickRank
			for _, i in ipairs(free) do
				local job = workers[i].job
				local rank = if job == "Idle" then 0
					elseif (job == "Wood" or job == "Stone" or job == "Food") and not wanted(job) then 1
					elseif job ~= "Build" and job ~= "Guard" and job ~= "Heal" then 2 else 3
				if not pickRank or rank < pickRank then pick, pickRank = i, rank end
			end
			if pick then assign(pick, "Food") return end
		end
		-- Wolves on the way: put a guard in every tower first.
		if wolvesAt and countJob("Guard") < desired("Guard") then
			for _, i in ipairs(managed) do
				local job = workers[i].job
				if job ~= "Guard" and job ~= "Build" then assign(i, "Guard") return end
			end
		end
		local supplied = false
		for _, kind in ipairs(KINDS) do
			if get(kind) == "Ordered" and canPay(BUILDINGS[kind].costo) then supplied = true break end
		end
		if supplied and not hasJob("Build") then
			local pick, pickNeed
			for _, i in ipairs(managed) do
				local job = workers[i].job
				local need = if job == "Idle" then -1
					elseif job == "Wood" or job == "Stone" or job == "Food" then needOf(job) else 1e9
				if job ~= "Guard" or not wolvesAt then
					if not pickNeed or need < pickNeed then pick, pickNeed = i, need end
				end
			end
			if pick then assign(pick, "Build") return end
		end
		local delivering = false
		for _, kind in ipairs(KINDS) do
			if get(kind) == "Delivering" then delivering = true break end
		end
		local SPECIAL = {"Guard", "Heal", "Water", "Smith", "Iron"}
		for _, i in ipairs(free) do
			local w = workers[i]
			local job = w.job
			local own = w.auto or job == "Idle"
			local isBase = job == "Wood" or job == "Stone" or job == "Food"
			local resting = own and isBase and (not wanted(job) or countJob(job) > capOf(job))
			local special = Balance.TrabajoEdificio[job] ~= nil
			local spare = own and special and countJob(job) > desired(job)
			local builder = job == "Build" and not supplied and not delivering
			-- While wolves are coming, villagers the player sent home (Libre) stay home.
			local held = wolvesAt ~= nil and job == "Idle" and not w.auto
			if not held and (resting or spare or builder or job == "Idle") then
				local best
				for _, k in ipairs(SPECIAL) do
					if k ~= job and countJob(k) < desired(k) then best = k break end
				end
				if not best then
					local bestNeed, bestOpen
					for _, k in ipairs({"Wood", "Stone", "Food"}) do
						if wanted(k) and (k == job or countJob(k) < capOf(k)) then
							local open = not hasJob(k)
							local need = needOf(k)
							if not best or (open and not bestOpen) or (open == bestOpen and need > bestNeed) then
								best, bestNeed, bestOpen = k, need, open
							end
						end
					end
				end
				if best ~= job then assign(i, best or "Idle") end
			end
		end
	end

	-- -------- Deaths, departures and births --------
	local deathTimes = {}
	local function grave(pos)
		local stone = Instance.new("Part")
		stone.Name = "Tumba"
		stone.Anchored = true
		stone.CanCollide = false
		stone.CanQuery = false
		stone.Size = V(1.6, 2.4, 0.6)
		stone.Color = Color3.fromRGB(150, 150, 156)
		stone.Material = Enum.Material.Slate
		stone.CFrame = CFrame.new(flat(pos) + V(0, 1.2, 0))
		stone.Parent = dangerFolder
		task.delay(40, function()
			if stone.Parent then stone:Destroy() end
		end)
	end
	local function removeWorker(i, reason, leaving)
		local w = workers[i]
		if not w then return end
		-- A builder carrying materials hands them back and the site waits for another.
		if w.site then
			if get(w.site) == "Delivering" then
				set(w.site, "Ordered")
				refund(BUILDINGS[w.site].costo)
			end
			w.site = nil
		end
		for plot, c in pairs(claims) do
			if c == w then claims[plot] = nil end
		end
		table.remove(workers, i)
		for j = i, #workers + 1 do publishSlot(j) end
		set("Population", #workers)
		local rig = w.rig
		rig:RemoveTag("Worker")
		local root = rig:FindFirstChild("HumanoidRootPart")
		if leaving then
			-- Walks off towards the edge of the meadow, then is gone.
			local campPos = point("Camp")
			local away = root and (flat(root.Position) - flat(campPos)) or V(1, 0, 0)
			if away.Magnitude < 1 then away = V(1, 0, 0) end
			rig:SetAttribute("NavTarget", flat(campPos) + away.Unit * 140)
			alert(w.name .. " se fue de la aldea: " .. reason, "peligro")
			task.delay(8, function()
				if rig.Parent then rig:Destroy() end
			end)
		else
			table.insert(deathTimes, time())
			set("Deaths", num("Deaths") + 1)
			if root then grave(root.Position) end
			local humanoid = rig:FindFirstChildOfClass("Humanoid")
			if humanoid then humanoid.Health = 0 end
			alert("Ha muerto " .. w.name .. " por " .. reason .. ".", "peligro")
			task.delay(2.5, function()
				if rig.Parent then rig:Destroy() end
			end)
		end
	end

	-- -------- Events (dangers) --------
	local lastDanger = -math.huge
	local nextRoll = time() + DANGER.RevisarCada
	local rng = Random.new()
	local function spawnWolves(count, targets)
		local campPos = flat(point("Camp"))
		for n = 1, count do
			local target = targets[(n - 1) % math.max(1, #targets) + 1] or (campPos + V(rng:NextNumber(-20, 20), 0, rng:NextNumber(-20, 20)))
			local dir = V(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))
			if dir.Magnitude < 0.1 then dir = V(1, 0, 0) end
			local from = target + dir.Unit * 70
			local groundY = point("Camp").Y - 0.5
			local wolf = Structures.wolf(CFrame.lookAt(V(from.X, groundY, from.Z), V(target.X, groundY, target.Z)))
			wolf.Parent = dangerFolder
			task.spawn(function()
				local t0 = time()
				local run = 3.2
				while wolf.Parent and time() - t0 < run * 2 + 1 do
					local t = time() - t0
					local a
					if t < run then a = t / run else a = math.max(0, 1 - (t - run - 1) / run) end
					local at = from:Lerp(target, a)
					local look = if t < run then target else from
					if (look - at).Magnitude > 0.5 then
						wolf:PivotTo(CFrame.lookAt(V(at.X, groundY, at.Z), V(look.X, groundY, look.Z)))
					end
					task.wait(0.05)
				end
				if wolf.Parent then wolf:Destroy() end
			end)
		end
	end
	local function wolvesArrive()
		wolvesAt = nil
		local campPos = flat(point("Camp"))
		local power = threat()
		local guard = defense()
		local outside = {}
		for _, w in ipairs(workers) do
			local root = w.rig:FindFirstChild("HumanoidRootPart")
			if root and (flat(root.Position) - campPos).Magnitude > DANGER.Lobos.DistanciaSegura then
				table.insert(outside, w)
			end
		end
		local wolfCount = math.clamp(math.ceil(power / 2), 1, 5)
		if guard >= power then
			spawnWolves(wolfCount, {})
			alert("¡La defensa ahuyentó a los lobos!", "bien")
			return
		end
		if #outside == 0 then
			spawnWolves(wolfCount, {})
			alert("Los lobos rondaron la aldea, pero todos estaban a salvo.", "aviso")
			return
		end
		local bites = math.min(#outside, math.max(1, math.ceil((power - guard) / 2)))
		local targets = {}
		for n = 1, bites do
			local idx = rng:NextInteger(1, #outside)
			local w = table.remove(outside, idx)
			w.health -= DANGER.Lobos.Dano
			w.lastCause = "Lobos"
			table.insert(targets, flat(w.rig.HumanoidRootPart.Position))
			if n >= bites then break end
		end
		spawnWolves(wolfCount, targets)
		alert("¡Los lobos atacaron! " .. bites .. " aldeano(s) herido(s). Construye Empalizadas y Torres con guardia.", "peligro")
	end
	local function startFire()
		local houses = {}
		for _, h in ipairs(structures.House) do
			if h.Parent and not fires[h] then table.insert(houses, h) end
		end
		if #houses == 0 then return false end
		local house = houses[rng:NextInteger(1, #houses)]
		local fire = Instance.new("Fire")
		fire.Name = "Incendio"
		fire.Size = 14
		fire.Heat = 12
		fire.Parent = house
		local smoke = Instance.new("Smoke")
		smoke.Name = "Humo"
		smoke.Size = 8
		smoke.Opacity = 0.35
		smoke.RiseVelocity = 7
		smoke.Parent = house
		fires[house] = {endsAt = time() + DANGER.Fuego.TiempoQuema}
		local how = if #structures.Well > 0 then "Los aguadores necesitan " .. DANGER.Fuego.AguaParaApagar .. " de agua."
			else "¡Construye un Pozo para apagar incendios!"
		alert("¡Fuego en una casa! Se perderá en " .. DANGER.Fuego.TiempoQuema .. " s. " .. how, "peligro")
		return true
	end
	local function stopFire(house)
		fires[house] = nil
		for _, name in ipairs({"Incendio", "Humo"}) do
			local fx = house:FindFirstChild(name)
			if fx then fx:Destroy() end
		end
	end
	local function burnDown(house)
		stopFire(house)
		local idx = table.find(structures.House, house)
		if idx then table.remove(structures.House, idx) end
		local cf = house.CFrame * CFrame.new(0, -house.Size.Y / 2, 0)
		local size = house.Size
		house:Destroy()
		local ruin = base("Ruins", "Ruins", cf, V(size.X, 1, size.Z))
		Structures.ruins(size, cf).Parent = ruin
		table.insert(built, ruin)
		recountBeds()
		table.insert(deathTimes, time()) -- losing a home hurts like a loss
		alert("Una casa se ha quemado. Se perdieron " .. (BUILDINGS.House.camas or 1) .. " camas.", "peligro")
	end
	local function updateFires(now)
		for house, data in pairs(fires) do
			if not house.Parent then
				fires[house] = nil
			elseif data.putOutAt then
				if now >= data.putOutAt then
					stopFire(house)
					alert("¡Fuego apagado! La casa se ha salvado.", "bien")
				end
			elseif #structures.Well > 0 and num("Water") >= DANGER.Fuego.AguaParaApagar then
				add("Water", -DANGER.Fuego.AguaParaApagar)
				data.putOutAt = now + DANGER.Fuego.TiempoApagar
				alert("Los aldeanos llevan agua al fuego...", "aviso")
			elseif now >= data.endsAt then
				burnDown(house)
			end
		end
	end
	local function startDisease(now)
		local healthy = {}
		for _, w in ipairs(workers) do
			if not w.sick then table.insert(healthy, w) end
		end
		if #healthy == 0 then return false end
		local n = math.min(#healthy, DANGER.Enfermedad.Infectados)
		for _ = 1, n do
			local w = table.remove(healthy, rng:NextInteger(1, #healthy))
			w.sick = true
			w.sickUntil = now + Balance.Enfermedad.DuracionNatural
		end
		local how = if #structures.Healer > 0 then "El curandero necesita hierbas." else "Construye una Curandería."
		alert("¡Brote de enfermedad! " .. n .. " enfermo(s). " .. how, "peligro")
		return true
	end
	local function startPlague(now)
		for _, plot in ipairs(ground:GetChildren()) do
			if isFarm(plot) and plot:GetAttribute("CropState") == "Growing" then clearCrop(plot) end
		end
		plagueUntil = now + DANGER.Plaga.Duracion
		alert("¡Plaga en los cultivos! Las cosechas darán la mitad durante " .. DANGER.Plaga.Duracion .. " s.", "peligro")
		return true
	end
	local function dangerActive(now)
		return wolvesAt ~= nil or next(fires) ~= nil or sickCount() > 0 or now < plagueUntil
	end
	local function rollDanger(now)
		if now < nextRoll then return end
		nextRoll = now + DANGER.RevisarCada
		if clock.day <= DANGER.GraciaDias or #workers == 0 then return end
		if now - lastDanger < DANGER.PausaEntre or dangerActive(now) then return end
		local chance = math.min(DANGER.ProbMax, DANGER.ProbBase + #workers * DANGER.ProbPorAldeano + clock.day * DANGER.ProbPorDia)
		if rng:NextNumber() >= chance then return end
		local options = {}
		if clock.night then table.insert(options, {"Lobos", DANGER.Lobos.Peso}) end
		if #structures.House >= DANGER.Fuego.MinCasas then table.insert(options, {"Fuego", DANGER.Fuego.Peso}) end
		if #workers >= DANGER.Enfermedad.MinPoblacion then table.insert(options, {"Enfermedad", DANGER.Enfermedad.Peso}) end
		if num("Farms") >= DANGER.Plaga.MinGranjas then table.insert(options, {"Plaga", DANGER.Plaga.Peso}) end
		local total = 0
		for _, o in ipairs(options) do total += o[2] end
		if total <= 0 then return end
		local roll = rng:NextNumber() * total
		local pick
		for _, o in ipairs(options) do
			roll -= o[2]
			if roll <= 0 then pick = o[1] break end
		end
		pick = pick or options[#options][1]
		local started = false
		if pick == "Lobos" then
			wolvesAt = now + DANGER.Lobos.Aviso
			local guard = defense()
			local hint = if guard >= threat() then "Tu defensa parece suficiente."
				else "¡Llama a los aldeanos al campamento (Libre) o pon guardias!"
			alert("¡Se oyen aullidos! Lobos atacarán en " .. DANGER.Lobos.Aviso .. " s. " .. hint, "peligro")
			started = true
		elseif pick == "Fuego" then
			started = startFire()
		elseif pick == "Enfermedad" then
			started = startDisease(now)
		elseif pick == "Plaga" then
			started = startPlague(now)
		end
		if started then lastDanger = now end
	end

	-- -------- Needs: hunger, health, cold, sickness, happiness --------
	local meal = time() + MEAL_EVERY
	local growAt = time() + GROW_EVERY
	local needsAt = 0
	local contagionAt = time() + Balance.Enfermedad.ContagioCada
	local toolWearAt = time() + Balance.Herramientas.DesgasteCada
	local leaveAt = nil
	local warmCount = math.huge -- villagers kept warm by the last heating (all, outside winter)
	local waterOk = false
	local happiness = HAPPY.Inicial
	local warnedWinter = -1

	local function eat(now)
		-- Hungriest first, so food goes where it is needed most.
		local order = table.clone(workers)
		table.sort(order, function(a, b) return a.hunger < b.hunger end)
		local per = NEEDS.ComidaPorAldeano
		local missed = 0
		for _, w in ipairs(order) do
			if num("Food") >= per then
				add("Food", -per)
				w.hunger = NEEDS.SaciedadMax
			else
				missed += 1
			end
		end
		if missed > 0 then
			alert("¡Hay hambre! " .. missed .. " aldeano(s) no comieron.", "peligro")
		end
		-- Clean water (only once there is a well).
		if #structures.Well > 0 then
			local need = math.ceil(#workers / NEEDS.AguaPorAldeanos)
			local have = num("Water")
			add("Water", -math.min(need, have))
			waterOk = have >= need
		else
			waterOk = false
		end
		-- Heating in winter: firewood for every house and the camp fire.
		if clock.season == 4 then
			local need = heatNeed()
			local have = num("Wood")
			local burn = math.min(need, have)
			add("Wood", -burn)
			warmCount = if need <= 0 then #workers else math.floor(#workers * burn / need)
			if burn < need then
				alert("¡Hace frío! Falta leña: se necesitan " .. need .. " de madera por comida.", "peligro")
			end
		else
			warmCount = math.huge
		end
		set("HeatNeed", heatNeed())
	end

	local function updateNeeds(now, dt)
		local beds = num("PopulationLimit")
		local dead = {}
		local hungerSum, healthSum, sick, cold = 0, 0, 0, 0
		for i, w in ipairs(workers) do
			w.hunger = math.max(0, w.hunger - NEEDS.SaciedadBajaPorSegundo * dt)
			-- Villagers past the beds and those the firewood did not reach are cold in winter.
			w.cold = clock.season == 4 and (i > warmCount or i > beds)
			local hurt = {}
			if w.hunger <= 0 then hurt.Hambre = NEEDS.SaludPerdidaHambre end
			if w.cold then hurt.Frio = Balance.Frio.SaludPerdida * (if clock.night then Balance.Frio.MultNoche else 1) end
			if w.sick then
				hurt.Enfermedad = Balance.Enfermedad.SaludPerdida
				if now >= w.sickUntil then
					w.sick = false
					alert(w.name .. " se recuperó de la enfermedad.", "bien")
				end
			end
			if (w.wounds or 0) > 0 then hurt.Herida = Balance.Heridas.SaludPerdida * w.wounds end
			local total, worst, worstAmount = 0, nil, 0
			for cause, amount in pairs(hurt) do
				total += amount
				if amount > worstAmount then worst, worstAmount = cause, amount end
			end
			if total > 0 then
				w.health -= total * dt
				w.lastCause = worst
			elseif w.hunger >= NEEDS.SaciedadParaRecuperar then
				w.health = math.min(100, w.health + NEEDS.SaludRecupera * dt)
			end
			if w.health <= 0 then table.insert(dead, i) end
			w.status = if w.sick then "Enfermo" elseif w.cold then "Con frío" elseif w.hunger <= 0 then "Hambriento"
				elseif w.health < 40 then "Débil" else ""
			hungerSum += w.hunger
			healthSum += w.health
			if w.sick then sick += 1 end
			if w.cold then cold += 1 end
			local hp = math.floor(math.max(0, w.health) + 0.5)
			if w.rig:GetAttribute("Health") ~= hp then w.rig:SetAttribute("Health", hp) end
			if w.rig:GetAttribute("Status") ~= w.status then w.rig:SetAttribute("Status", w.status) end
			if num("Worker"..i.."Health") ~= hp then set("Worker"..i.."Health", hp) end
			if (get("Worker"..i.."Status") or "") ~= w.status then set("Worker"..i.."Status", w.status) end
		end
		-- El ánimo de cada aldeano deriva de su bienestar y se replica para la UI.
		local avgHealth = healthSum / math.max(1, #workers)
		local moodSum = 0
		for i, w in ipairs(workers) do
			w.mood = animoDe(w, avgHealth)
			moodSum += w.mood
			local m = math.floor(math.max(0, w.mood) + 0.5)
			if w.rig:GetAttribute("Mood") ~= m then w.rig:SetAttribute("Mood", m) end
			if num("Worker"..i.."Mood") ~= m then set("Worker"..i.."Mood", m) end
		end
		set("AvgMood", math.floor(moodSum / math.max(1, #workers) + 0.5))
		-- Deaths are removed from the highest slot down so the indices stay valid.
		for n = #dead, 1, -1 do
			local i = dead[n]
			local w = workers[i]
			removeWorker(i, NAMES.Causas[w.lastCause or "Hambre"] or "agotamiento", false)
		end
		local count = math.max(1, #workers)
		set("AvgHunger", math.floor(hungerSum / count + 0.5))
		set("AvgHealth", math.floor(healthSum / count + 0.5))
		set("Sick", sick)
		set("Cold", cold)
		set("Homeless", math.max(0, #workers - beds))

		-- Contagion.
		if now >= contagionAt then
			contagionAt = now + Balance.Enfermedad.ContagioCada
			local chance = if waterOk then Balance.Enfermedad.ProbContagioConAgua else Balance.Enfermedad.ProbContagio
			for _, w in ipairs(workers) do
				if w.sick and rng:NextNumber() < chance then
					local other = workers[rng:NextInteger(1, #workers)]
					if other and not other.sick then
						other.sick = true
						other.sickUntil = now + Balance.Enfermedad.DuracionNatural
						alert(other.name .. " se ha contagiado.", "aviso")
					end
				end
			end
		end

		-- Happiness drifts towards a target built from how life is going.
		local target = HAPPY.Base
		local variety = (if num("Food") > 0 then 1 else 0) + (if waterOk then 1 else 0) + (if num("Herbs") > 0 then 1 else 0)
		target += variety * HAPPY.PorVariedad
		local homeless = math.max(0, #workers - beds)
		if homeless == 0 then target += HAPPY.CamasSobrantes else target += math.max(-25, homeless * HAPPY.PorSinCama) end
		target += math.min(2, #structures.Tavern) * HAPPY.PorTaberna
		if num("Tools") >= #workers and #workers > 0 then target += HAPPY.PorHerramientas end
		for n = #deathTimes, 1, -1 do
			local age = now - deathTimes[n]
			if age >= HAPPY.OlvidoMuerte then
				table.remove(deathTimes, n)
			else
				target += HAPPY.PenaMuerte * (1 - age / HAPPY.OlvidoMuerte)
			end
		end
		if dangerActive(now) then target += HAPPY.PorPeligro end
		if #workers > 0 and hungerSum / count < NEEDS.AvisoHambre then target += HAPPY.PorHambre end
		if cold > 0 then target += HAPPY.PorFrio end
		if #workers > 0 then target += HAPPY.PorEnfermos * (sick / count) end
		if #workers > 0 then target += HAPPY.PorAnimo * (num("AvgMood") / 100 - 0.5) end
		target = math.clamp(target, 0, 100)
		local delta = math.clamp(target - happiness, -HAPPY.Velocidad * dt, HAPPY.Velocidad * dt)
		happiness = math.clamp(happiness + delta, 0, 100)
		set("Happiness", math.floor(happiness + 0.5))

		-- Very unhappy villagers leave, after a warning.
		if happiness < HAPPY.UmbralIrse and #workers > 1 then
			leaveAt = leaveAt or (now + HAPPY.AvisoIrse)
			if now >= leaveAt then
				leaveAt = now + HAPPY.AvisoIrse
				removeWorker(#workers, "estaba descontento.", true)
			end
		elseif happiness >= HAPPY.UmbralIrse + 5 then
			leaveAt = nil
		end

		-- Tools wear out with use.
		if now >= toolWearAt then
			toolWearAt = now + Balance.Herramientas.DesgasteCada
			if num("Tools") > 0 then add("Tools", -1) end
		end

		local d, guarded = defense()
		set("Defense", d)
		set("Guards", guarded)
		set("Capacity", capacity())
		set("MealIn", math.max(0, math.ceil(meal - now)))
	end

	-- -------- Standing warnings shown in the UI (rebuilt every second) --------
	local function publishAlerts(now)
		local list = {}
		local function push(level, text) table.insert(list, level .. "|" .. text) end
		if gameOver then
			set("Alerts", "")
			return
		end
		if wolvesAt then
			push("peligro", "¡Lobos! Atacan en " .. math.max(0, math.ceil(wolvesAt - now)) .. " s (defensa " .. defense() .. "/" .. math.ceil(threat()) .. ")")
		end
		for _, data in pairs(fires) do
			if data.putOutAt then
				push("aviso", "Apagando un incendio...")
			else
				push("peligro", "¡Fuego! La casa se pierde en " .. math.max(0, math.ceil(data.endsAt - now)) .. " s")
			end
		end
		local starving, weak = 0, 0
		for _, w in ipairs(workers) do
			if w.hunger <= 0 then starving += 1 end
			if w.health < 35 then weak += 1 end
		end
		if starving > 0 then
			push("peligro", "¡Se mueren de hambre! " .. starving .. " sin comer")
		elseif num("Food") < #workers * NEEDS.ComidaPorAldeano then
			push("aviso", "¡Hay hambre! Falta comida para la próxima comida")
		end
		local sick = num("Sick")
		if sick > 0 then
			push("peligro", "Enfermedad: " .. sick .. " enfermo(s)" .. (if #structures.Healer == 0 then " • construye una Curandería" elseif num("Herbs") == 0 then " • faltan hierbas" else ""))
		end
		if clock.season == 4 and num("Wood") < heatNeed() then
			push("peligro", "¡Hace frío! Falta leña (" .. heatNeed() .. " por comida)")
		elseif num("Cold") > 0 then
			push("aviso", num("Cold") .. " aldeano(s) con frío")
		end
		local daysPerSeason = Balance.Tiempo.DiasPorEstacion
		local dayInSeason = (clock.day - 1) % daysPerSeason + 1
		if clock.season == 3 and dayInSeason > daysPerSeason - Balance.Frio.AvisoAntesDias then
			push("aviso", "Se acerca el invierno: guarda leña y comida")
			if warnedWinter ~= clock.day then
				warnedWinter = clock.day
				alert("Se acerca el invierno: guarda leña (" .. heatNeed() .. " por comida) y comida.", "aviso")
			end
		end
		if now < plagueUntil then
			push("aviso", "Plaga: cosechas a la mitad (" .. math.ceil(plagueUntil - now) .. " s)")
		end
		if leaveAt then
			push("peligro", "¡Descontento! Alguien se irá en " .. math.max(0, math.ceil(leaveAt - now)) .. " s")
		elseif happiness < HAPPY.UmbralIrse + 10 then
			push("aviso", "La gente está descontenta")
		end
		if num("Homeless") > 0 then
			push("aviso", num("Homeless") .. " aldeano(s) sin cama")
		end
		if weak > 0 and starving == 0 then
			push("aviso", weak .. " aldeano(s) con poca salud")
		end
		local full = {}
		for _, k in ipairs({"Wood", "Stone", "Food"}) do
			if num(k) >= capacity() then table.insert(full, string.lower(NAMES.Recursos[k])) end
		end
		if #full > 0 then
			push("info", "Almacén lleno (" .. table.concat(full, ", ") .. "): construye un Almacén")
		end
		local text = table.concat(list, "\n")
		if get("Alerts") ~= text then set("Alerts", text) end
	end

	-- -------- Day and night cycle, seasons --------
	local nightAmbient = Color3.fromRGB(52, 58, 84)
	local nightOutdoor = Color3.fromRGB(74, 84, 116)
	local winterTint = Color3.fromRGB(175, 195, 225)
	local nightBrightness = 0.9
	local cycleStart = time()
	local skyAt = 0
	local function updateSky(now)
		if now - skyAt < .2 then return end
		skyAt = now
		local hours = baseClock + (now - cycleStart) * (24 / DAY_SECONDS)
		local hour = hours % 24
		Lighting.ClockTime = hour
		local alt = math.sin((hour - 6) / 24 * 2 * math.pi)
		local day = math.clamp(alt * 1.7 + .28, 0, 1)
		Lighting.Brightness = nightBrightness + (baseBrightness - nightBrightness) * day
		Lighting.Ambient = nightAmbient:Lerp(baseAmbient, day)
		local outdoor = nightOutdoor:Lerp(baseOutdoor, day)
		if clock.season == 4 then outdoor = outdoor:Lerp(winterTint, 0.3) end
		Lighting.OutdoorAmbient = outdoor
		-- A new day starts at every dawn (06:00).
		local dayNumber = 1 + math.floor((hours - 6) / 24) - math.floor((baseClock - 6) / 24)
		local t = Balance.Tiempo
		clock.hour = hour
		clock.night = hour >= t.NocheEmpieza or hour < t.NocheTermina
		if dayNumber ~= clock.day then
			clock.day = dayNumber
			local season = math.floor((dayNumber - 1) / t.DiasPorEstacion) % 4 + 1
			if season ~= clock.season then
				clock.season = season
				alert("Comienza " .. (if season == 1 then "la " else "el ") .. string.lower(SEASON_NAMES[season]) .. ".", if season == 4 then "aviso" else "info")
			end
			if not gameOver then
				set("DaysSurvived", dayNumber)
				if dayNumber > num("RecordDays") then set("RecordDays", dayNumber) end
			end
		end
		if get("Day") ~= clock.day then set("Day", clock.day) end
		if get("SeasonIndex") ~= clock.season then
			set("SeasonIndex", clock.season)
			set("Season", SEASON_NAMES[clock.season])
		end
		set("Year", math.floor((clock.day - 1) / (4 * t.DiasPorEstacion)) + 1)
		set("Hour", math.floor(hour * 10) / 10)
		if get("IsNight") ~= clock.night then set("IsNight", clock.night) end
	end

	local function safe(label, fn, ...)
		local ok, err = pcall(fn, ...)
		if not ok then warn("[Village]", label, err) end
	end

	local function endGame(now)
		gameOver = true
		set("GameOver", true)
		set("CanAdvance", false)
		set("GameOverReason", "La aldea quedó vacía el día " .. clock.day .. ".")
		set("Alerts", "")
		wolvesAt = nil
		for house in pairs(fires) do stopFire(house) end
		alert("Tu aldea ha caído. Pulsa Reiniciar para empezar de nuevo.", "peligro")
		lastDanger = now
	end
	listen(restartRemote, function()
		if gameOver then restartRequested = true end
	end)

	recountBeds()
	local lastNeeds = time()
	while p.Parent == Players and not restartRequested do
		local now = time()
		safe("sky", updateSky, now)
		if not gameOver then
			if now >= meal then
				meal = now + MEAL_EVERY
				safe("meal", eat, now)
			end
			if now >= growAt then
				growAt = now + GROW_EVERY
				-- A well-fed, happy village with a free bed raises a new villager.
				if #workers < num("PopulationLimit") and num("Food") >= GROW_COST + #workers
					and happiness >= Balance.Poblacion.FelicidadMinimaCrecer then
					local n = #workers + 1
					safe("addWorker", addWorker, n)
					if workers[n] then
						set("Population", n)
						add("Food", -GROW_COST)
						if n > num("RecordPopulation") then set("RecordPopulation", n) end
					end
				end
			end
			safe("plots", updatePlots, now)
			if now >= autoAt then
				safe("autoWork", autoWork)
				autoAt = now + .5
			end
			-- One villager's error must not stop the whole village.
			for i, w in ipairs(workers) do safe(w.rig.Name, step, w, i, now) end
			if now >= needsAt then
				needsAt = now + 1
				safe("needs", updateNeeds, now, now - lastNeeds)
				lastNeeds = now
				safe("fires", updateFires, now)
				if wolvesAt and now >= wolvesAt then safe("wolves", wolvesArrive) end
				safe("dangers", rollDanger, now)
				safe("alerts", publishAlerts, now)
				if #workers > num("RecordPopulation") then set("RecordPopulation", #workers) end
				if #workers == 0 then endGame(now) end
			end
			set("CanAdvance", ready())
		end
		task.wait(.05)
	end

	-- Session over: clean up everything and put the world back.
	for _, c in connections do c:Disconnect() end
	for _, w in workers do w.rig:Destroy() end
	for _, list in {nodes, sites, built} do
		for _, part in list do
			if part.Parent then part:Destroy() end
		end
	end
	for _, child in dangerFolder:GetChildren() do child:Destroy() end
	camp:Destroy()
	ground.GP_House.CFrame = lotOrigin.House
	ground.GP_Farm.CFrame = lotOrigin.Farm
	Lighting.ClockTime = baseClock
	Lighting.Brightness = baseBrightness
	Lighting.Ambient = baseAmbient
	Lighting.OutdoorAmbient = baseOutdoor
	-- Leftover villagers that died or walked off a moment ago.
	for _, child in ground:GetChildren() do
		if child:IsA("Model") and child.Name:match("^Worker%d+$") then child:Destroy() end
	end
	owner = nil
	if restartRequested and p.Parent == Players then
		-- Restart: the kit's placed footprints go too, then the village starts over.
		local things = getThings()
		if things then safe("clearKit", things.clear, p) end
		p:SetAttribute("Building", false)
		task.defer(start, p)
		return
	end
	-- Hand the village to the next player still in the server.
	for _, other in Players:GetPlayers() do
		if other ~= p then
			task.spawn(start, other)
			break
		end
	end
end

Players.PlayerAdded:Connect(start)
for _, p in Players:GetPlayers() do task.spawn(start, p) end
