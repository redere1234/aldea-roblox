local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local events = RS:WaitForChild("GameEvents")
local models = RS:WaitForChild("Assets"):WaitForChild("Models")
local ground = workspace:WaitForChild("Gameplay")
local V = Vector3.new
local Lighting = game:GetService("Lighting")
local DAY_SECONDS = 180 -- a full day and night pass in three minutes
local colors = {Wood=0xb76a2c, Stone=0x8796af, Food=0xe54158, Build=0xffbd34}
-- Limited resources: every trip brings back only a few, and the map spots run out.
local yields = {Wood=3, Stone=5, Food=6}
-- Work takes time: chopping, mining, planting and picking hold the villager there a while.
local workTimes = {Wood=5.5, Stone=6.5, Food=3.0, Plant=2.4, Harvest=3.0, Build=9.0}
local BUILD_COST = {Wood=3, Stone=2}
local GROW_TIME = 14 -- seconds a planted crop takes to ripen on a farm
local MEAL_EVERY = 30
local GROW_EVERY = 18 -- a new villager arrives this often when there is food and a free bed
local GROW_COST = 5

local function point(key)
	return ground["GP_"..key].Position
end

local function hex(color)
	return Color3.fromHex(string.format("%06x", color))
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

local owner
local function start(p)
	if owner then return end
	owner = p
	local function set(k, v) p:SetAttribute(k, v) end
	local function get(k) return p:GetAttribute(k) end
	local function add(k, v) set(k, (get(k) or 0) + v) end
	for k, v in pairs({Stage="Camp", Population=3, PopulationLimit=3, Wood=0, Stone=0, Food=9,
		House="Empty", Farm="Empty", CanAdvance=false, Houses=0, Farms=0}) do set(k, v) end

	-- Remember what this session changes in the world, so it can be put back.
	local lotOrigin = {House=ground.GP_House.CFrame, Farm=ground.GP_Farm.CFrame}
	local baseClock = Lighting.ClockTime
	local baseBrightness = Lighting.Brightness
	local baseAmbient = Lighting.Ambient
	local baseOutdoor = Lighting.OutdoorAmbient

	local connections = {}
	local camp = place("Camp", "Camp", 4.6, 6, 0xff872d)
	local nodes, sites, workers, built = {}, {}, {}, {}
	local claims = {} -- farm plot -> worker tending it, so two never work one field
	local plotNext = {} -- farm plot -> next time its sprouts are redrawn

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
		-- watches Remaining==1 to advance to the next node and sets
		-- ResourceDepleted when the list is exhausted.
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

	-- Each chapter of the settlement: what it takes to reach the next stage.
	local chapters = {
		Camp = {stage="Village", Houses=1, Farms=1, Wood=2, Stone=2, Food=3, Population=3},
		Village = {stage="Town", Houses=2, Farms=2, Wood=12, Stone=12, Food=15, Population=3},
	}
	local function ready()
		local goal = chapters[get("Stage")]
		if not goal then return false end
		for k, target in pairs(goal) do
			if k ~= "stage" and (get(k) or 0) < target then return false end
		end
		return true
	end

	local function assign(i, k, byPlayer)
		i = tonumber(i)
		-- Remote input: only whole worker numbers and job names (strings) get through.
		if not i or i ~= i or i % 1 ~= 0 or type(k) ~= "string" then return end
		if i == 0 then i = 1 end
		local w = workers[i]
		if not w or (not colors[k] and k ~= "Idle") then return end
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
		set(w.rig.Name.."Job", k)
		events.WorkerAssign:FireClient(p, w.rig, k)
	end
	local function listen(remote, fn)
		table.insert(connections, remote.OnServerEvent:Connect(function(sender, ...)
			if sender == p then fn(...) end
		end))
	end
	local function order(k)
		if (k ~= "House" and k ~= "Farm") or get(k) ~= "Empty" then return end
		sites[k] = place(k, k.."Frame", k == "House" and 7.1 or 2.8, 16, 0xbc783f)
		sites[k]:AddTag("ConstructionSite")
		set(k, "Ordered")
		events.BuildingOrdered:FireAllClients(p, point(k), k)
	end
	listen(events.OrderBuilding, order)
	for _, kind in {"House", "Farm"} do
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
		if chapters[goal.stage] then
			-- Finished buildings stay put; the next chapter opens its sites on free lots.
			ground.GP_House.Position = V(-34, 0.55, 22)
			ground.GP_Farm.Position = V(48, 0.65, -10)
			for _, kind in ipairs({"House", "Farm"}) do set(kind, "Empty") end
		end
	end)

	local function finish(k)
		sites[k]:Destroy()
		sites[k] = place(k, k, k == "House" and 22.4 or 7.7, 20, 0xc88447)
		sites[k].Parent = ground
		table.insert(built, sites[k]) -- tracked so every chapter's buildings get cleaned up
		set(k, "Finished")
		add(k.."s", 1)
		if k == "House" then add("PopulationLimit", 1) end
		if k == "Farm" then sites[k]:SetAttribute("CropState", "Empty") end
		events.BuildingComplete:FireAllClients(p, point(k), k)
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
		if k then w.pack.Color = hex(colors[k]) end
	end
	local function addWorker(i)
		local rig = models.Worker:Clone()
		rig.Name = "Worker"..i
		local home = point("Camp") + V((i-2)*5, 0, 5)
		rig:PivotTo(CFrame.new(home + V(0, 3, 0)))
		rig.Humanoid.DisplayName = "Worker "..i
		rig.Humanoid.WalkSpeed = 8
		rig:AddTag("Worker")
		rig.Parent = ground
		local w = {rig=rig, home=home, job="Idle", pack=rig.UpperTorso.Cargo}
		workers[i] = w
		cargo(w, nil)
		rig:SetAttribute("Job", "Idle")
		set(rig.Name.."Job", "Idle")
		return w
	end
	for i = 1, 3 do addWorker(i) end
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
		local copy = site:FindFirstChild("HouseFrame") or site:FindFirstChild("FarmFrame")
		if not copy then return end
		local base = copy:GetAttribute("BasePivot")
		if typeof(base) ~= "CFrame" then
			base = copy:GetPivot()
			copy:SetAttribute("BasePivot", base)
			local _, size = copy:GetBoundingBox()
			copy:SetAttribute("FrameHeight", size.Y)
		end
		copy:PivotTo(base - V(0, (copy:GetAttribute("FrameHeight") or 0) * (1 - frac), 0))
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
		drawCrop(plot, 0)
	end
	local function clearCrop(plot)
		plot:SetAttribute("CropState", "Empty")
		plot:SetAttribute("CropGrowth", 0)
		local sprouts = plot:FindFirstChild("Crops")
		if sprouts then sprouts:Destroy() end
	end
	local function ripen(plot)
		plot:SetAttribute("CropState", "Ripe")
		plot:SetAttribute("CropGrowth", 1)
		drawCrop(plot, 1)
	end
	local function updatePlots(now)
		for _, plot in ipairs(ground:GetChildren()) do
			if isFarm(plot) then
				local state = plot:GetAttribute("CropState")
				if state == nil then
					plot:SetAttribute("CropState", "Empty")
					state = "Empty"
				end
				if state == "Growing" then
					local planted = plot:GetAttribute("PlantedAt") or now
					local growth = math.clamp((now - planted) / GROW_TIME, 0, 1)
					if growth >= 1 then
						ripen(plot)
					elseif now >= (plotNext[plot] or 0) then
						-- Per-field timer: every farm grows visibly, not only the first one.
						plotNext[plot] = now + 0.15
						if growth - (plot:GetAttribute("CropGrowth") or 0) >= 0.02 then
							plot:SetAttribute("CropGrowth", growth)
							drawCrop(plot, growth)
						end
					end
				end
			end
		end
	end

	local function step(w, i, now)
		local k = w.load or w.job
		if w.site then
			local site = sites[w.site]
			if not site or not site.Parent then
				-- The site is gone: give the materials back and drop the load,
				-- instead of carrying "Build" home forever.
				if get(w.site) == "Delivering" then set(w.site, "Empty") end
				for res, n in pairs(BUILD_COST) do add(res, n) end
				w.site, w.buildT = nil, nil
				cargo(w, nil)
				return
			end
			local offset = w.site == "House" and 11 or -11
			-- Stand beside the wall that matches the site's rotation.
			local cf = site.CFrame
			local target = cf.Position + cf.RightVector * offset
			if arrive(w, V(target.X, 0, target.Z), site, "Delivery", .15, .5) then
				act(w, "Build")
				w.rig:SetAttribute("WorkAt", site.Position)
				w.buildT = w.buildT or now
				local frac = math.clamp((now - w.buildT) / workTimes.Build, 0, 1)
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
					add(k, yields[k])
					events.ResourceGathered:FireAllClients(p, w.home, k, w.rig)
				end
				cargo(w, nil)
			end
		elseif k == "Build" then
			if not arrive(w, w.home) then return end
			for _, site in ipairs({"House", "Farm"}) do
				if get(site) == "Ordered" and sites[site] and get("Wood") >= BUILD_COST.Wood and get("Stone") >= BUILD_COST.Stone then
					add("Wood", -BUILD_COST.Wood)
					add("Stone", -BUILD_COST.Stone)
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
					if timed(w, now, if ripe then workTimes.Harvest else workTimes.Plant) then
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
				-- No field to tend: forage the limited berry patches on the map.
				local approach = V((i-2)*3.5, 0, -5)
				if arrive(w, point("Food") + approach, w.rig, "GatherProgress", 0, .3) then
					act(w, "Forage")
					w.rig:SetAttribute("WorkAt", point("Food"))
					if timed(w, now, workTimes.Food) then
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
		elseif nodes[k] then
			-- Wood and Stone: walk to the spot, then chop / mine for a while.
			local approach = if k == "Wood" then V(4.5, 0, (i-2)*3.5) else V((i-2)*3.5, 0, 4.5)
			if spotEmpty(k) then
				act(w, "")
				w.since = nil
				w.rig:SetAttribute("GatherProgress", 0)
				arrive(w, w.home)
			elseif arrive(w, point(k) + approach, w.rig, "GatherProgress", 0, .3) then
				act(w, if k == "Wood" then "Chop" else "Mine")
				w.rig:SetAttribute("WorkAt", point(k))
				if timed(w, now, if k == "Wood" then workTimes.Wood else workTimes.Stone) then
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

	local autoAt = 0
	local function hasJob(k)
		for _, w in ipairs(workers) do
			if w.job == k then return true end
		end
		return false
	end
	local function hasSupply(k)
		if k == "Food" then return hasFarm() or not spotEmpty("Food") end
		return nodes[k] ~= nil and get(k.."Empty") ~= true
	end
	-- Villager autonomy: every half second the crew re-thinks its orders.
	local function autoWork()
		local queued = (get("House") == "Ordered" and 1 or 0) + (get("Farm") == "Ordered" and 1 or 0)
		local free, managed = {}, {}
		for i, w in ipairs(workers) do
			if not w.load and not w.site then
				table.insert(free, i)
				if w.auto or w.job == "Idle" then table.insert(managed, i) end
			end
		end
		local function needOf(k)
			local chapter = chapters[get("Stage")]
			local need = (chapter and chapter[k] or 0) - get(k)
			if k == "Wood" then need += BUILD_COST.Wood * queued
			elseif k == "Stone" then need += BUILD_COST.Stone * queued end
			return need
		end
		local function wanted(k)
			if not hasSupply(k) then return false end
			if k == "Food" and get("Food") == 0 then return true end
			return needOf(k) > 0
		end
		if get("Food") == 0 and hasSupply("Food") and not hasJob("Food") then
			local pick, pickRank
			for _, i in ipairs(free) do
				local job = workers[i].job
				local rank = if job == "Idle" then 0
					elseif (job == "Wood" or job == "Stone" or job == "Food") and not wanted(job) then 1
					elseif job ~= "Build" then 2 else 3
				if not pickRank or rank < pickRank then pick, pickRank = i, rank end
			end
			if pick then assign(pick, "Food") return end
		end
		local supplied = queued > 0 and get("Wood") >= BUILD_COST.Wood and get("Stone") >= BUILD_COST.Stone
		if supplied and not hasJob("Build") then
			local pick, pickNeed
			for _, i in ipairs(managed) do
				local job = workers[i].job
				local need = if job == "Idle" then -1
					elseif job == "Wood" or job == "Stone" or job == "Food" then needOf(job) else 1e9
				if not pickNeed or need < pickNeed then pick, pickNeed = i, need end
			end
			if pick then assign(pick, "Build") return end
		end
		for _, i in ipairs(free) do
			local w = workers[i]
			local job = w.job
			local own = w.auto or job == "Idle"
			local resting = own and (job == "Wood" or job == "Stone" or job == "Food") and not wanted(job)
			local builder = job == "Build" and not supplied and get("House") ~= "Delivering" and get("Farm") ~= "Delivering"
			if resting or builder or job == "Idle" then
				local best, bestNeed, bestOpen
				for _, k in ipairs({"Wood", "Stone", "Food"}) do
					if wanted(k) then
						local open = not hasJob(k)
						local need = needOf(k)
						if not best or (open and not bestOpen) or (open == bestOpen and need > bestNeed) then
							best, bestNeed, bestOpen = k, need, open
						end
					end
				end
				if best ~= job then assign(i, best or "Idle") end
			end
		end
	end

	local meal = time() + MEAL_EVERY
	local growAt = time() + GROW_EVERY
	-- Day and night cycle.
	local nightAmbient = Color3.fromRGB(52, 58, 84)
	local nightOutdoor = Color3.fromRGB(74, 84, 116)
	local nightBrightness = 0.9
	local cycleStart = time()
	local skyAt = 0
	local function updateSky(now)
		if now - skyAt < .2 then return end
		skyAt = now
		local hour = (baseClock + (now - cycleStart) * (24 / DAY_SECONDS)) % 24
		Lighting.ClockTime = hour
		local alt = math.sin((hour - 6) / 24 * 2 * math.pi)
		local day = math.clamp(alt * 1.7 + .28, 0, 1)
		Lighting.Brightness = nightBrightness + (baseBrightness - nightBrightness) * day
		Lighting.Ambient = nightAmbient:Lerp(baseAmbient, day)
		Lighting.OutdoorAmbient = nightOutdoor:Lerp(baseOutdoor, day)
	end

	local function safe(label, fn, ...)
		local ok, err = pcall(fn, ...)
		if not ok then warn("[Village]", label, err) end
	end

	while p.Parent == Players do
		local now = time()
		safe("sky", updateSky, now)
		if now >= meal then
			set("Food", math.max(0, get("Food") - get("Population")))
			meal = now + MEAL_EVERY
		end
		if now >= growAt then
			growAt = now + GROW_EVERY
			-- A well-fed village with a free bed raises a new villager.
			if #workers < (get("PopulationLimit") or 3) and get("Food") >= GROW_COST + get("Population") then
				local n = #workers + 1
				safe("addWorker", addWorker, n)
				if workers[n] then
					set("Population", n)
					add("Food", -GROW_COST)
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
		set("CanAdvance", ready())
		task.wait(.05)
	end

	-- Session over: clean up everything and put the world back.
	for _, c in connections do c:Disconnect() end
	for _, w in workers do w.rig:Destroy() end
	for _, list in {nodes, sites, built} do
		for _, part in list do part:Destroy() end
	end
	camp:Destroy()
	ground.GP_House.CFrame = lotOrigin.House
	ground.GP_Farm.CFrame = lotOrigin.Farm
	Lighting.ClockTime = baseClock
	Lighting.Brightness = baseBrightness
	Lighting.Ambient = baseAmbient
	Lighting.OutdoorAmbient = baseOutdoor
	owner = nil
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