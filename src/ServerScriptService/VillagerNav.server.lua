-- Villager navigation (improved).
-- Single owner of villager movement and speed:
--  * WalkSpeed is pinned to NORMAL_SPEED every tick.
--  * Routes come from a capped A* over cached obstacle boxes (planned
--    off-thread so one slow plan never freezes the others); the pathfinder is
--    only a validated backup.
--  * Stuck detection uses real elapsed time, then sidesteps to the free
--    side and replans; repeated stucks widen the sidestep.
-- Destination always comes from the NavTarget attribute the village loop sets.

local ground = workspace:WaitForChild("Gameplay")
local map = workspace:WaitForChild("Map")
local PathfindingService = game:GetService("PathfindingService")
local RunService = game:GetService("RunService")
local V = Vector3.new

local NORMAL_SPEED = 8
local TICK = 0.1 -- brain rate; MoveTo does not need 60 Hz
local GRID_CELL = 2.5
local WORLD_MIN, WORLD_MAX = -195, 195
local GRID_PAD = 28
local MAX_ASTAR_NODES = 6000
local CLEAR = 1.2
local ARRIVE = 2
local WP_REACH = 2.5
local STUCK_TIME = 1.5
local STUCK_MOVE = 0.3
local REPLAN_COOLDOWN = 1.5
local OBSTACLE_REFRESH = 0.5
local OBSTACLE_MAX_AGE = 5
local CREW_RADIUS = 2.6
local LOT_NAMES = { "Lot1", "Lot2", "Lot3", "Lot4", "Lot5", "Lot6", "Field1", "Field2", "Field3" }

local temps = {} -- short-lived detour boxes {x, z, r, expiresAt}
local routes = {} -- rig -> route
local owned = {} -- rig -> true once network ownership is set

local function flat(v)
	return V(v.X, 0, v.Z)
end

local function workerIndex(rig)
	return tonumber(rig.Name:match("Worker(%d+)")) or 1
end

-- ---------- Obstacles ----------

-- World-aligned XZ extents of a (possibly rotated) part.
local function partExtents(part, sizeOverride)
	local cf = part.CFrame
	local h = (sizeOverride or part.Size) / 2
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local ex = math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z
	local ez = math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z
	return cf.X - ex, cf.X + ex, cf.Z - ez, cf.Z + ez
end

local function addPartBox(boxes, part, sizeOverride)
	local x1, x2, z1, z2 = partExtents(part, sizeOverride)
	table.insert(boxes, { x1 = x1, x2 = x2, z1 = z1, z2 = z2 })
end

local function addBox(boxes, cx, cz, sx, sz)
	table.insert(boxes, { x1 = cx - sx / 2, x2 = cx + sx / 2, z1 = cz - sz / 2, z2 = cz + sz / 2 })
end

local staticBoxes, staticFarms, staticDirty, staticBuiltAt = {}, {}, true, -math.huge
local staticVersion = 0

local function buildStatic()
	local boxes, farms = {}, {}
	for _, part in ipairs(ground:GetDescendants()) do
		if part:IsA("BasePart") and (part:GetAttribute("Template") or part.Name == "Footprint") then
			-- A finished farm is open ground for its worker (only while she heads
			-- into it); every other worker sees it as an obstacle like a house.
			if part.Name == "Farm" and part:GetAttribute("Template") == "Farm" then
				addPartBox(farms, part)
			else
				addPartBox(boxes, part)
			end
		end
	end
	local meadow = map:FindFirstChild("Meadow")
	if meadow then
		local store = meadow:FindFirstChild("Storehouse")
		if store and store:IsA("BasePart") then
			addPartBox(boxes, store, V(21 * 1.27, store.Size.Y, 17 * 1.27))
		end
		for _, name in ipairs(LOT_NAMES) do
			local f = meadow:FindFirstChild(name)
			if f then
				local mnx, mxx, mnz, mxz = math.huge, -math.huge, math.huge, -math.huge
				for _, d in ipairs(f:GetDescendants()) do
					if d:IsA("BasePart") then
						local x1, x2, z1, z2 = partExtents(d)
						mnx, mxx = math.min(mnx, x1), math.max(mxx, x2)
						mnz, mxz = math.min(mnz, z1), math.max(mxz, z2)
					end
				end
				if mnx < mxx then
					table.insert(boxes, { x1 = mnx, x2 = mxx, z1 = mnz, z2 = mxz })
				end
			end
		end
		for _, d in ipairs(meadow:GetDescendants()) do
			if d:IsA("BasePart") then
				local t = d:GetAttribute("Template")
				if t == "Berries" or t == "Quarry" then
					addPartBox(boxes, d)
				elseif d.Name == "trunk1" or d.Name == "trunk2" or d.Name == "root1" then
					addBox(boxes, d.Position.X, d.Position.Z, 3.4, 3.4)
				end
			end
		end
	end
	staticBoxes = boxes
	staticFarms = farms
	staticDirty = false
	staticBuiltAt = os.clock()
	staticVersion += 1
end

local function markDirty(d)
	if d:IsA("BasePart") then
		staticDirty = true
	end
end
ground.DescendantAdded:Connect(markDirty)
ground.DescendantRemoving:Connect(markDirty)
map.DescendantAdded:Connect(markDirty)
map.DescendantRemoving:Connect(markDirty)

local function syncStatic()
	-- Planning and route checks are rare, so a dirty obstacle list is rebuilt at
	-- once: a house finished a moment ago must already block the way.
	if staticDirty or os.clock() - staticBuiltAt >= OBSTACLE_MAX_AGE then
		buildStatic()
	end
end

local function obstacleBoxes(openFarms)
	local now = os.clock()
	syncStatic()
	local boxes = table.clone(staticBoxes)
	if not openFarms then
		for _, b in ipairs(staticFarms) do table.insert(boxes, b) end
	end
	for i = #temps, 1, -1 do
		local t = temps[i]
		if now > t.expiresAt then
			table.remove(temps, i)
		else
			addBox(boxes, t.x, t.z, t.r * 2, t.r * 2)
		end
	end
	return boxes
end

-- A goal that sits inside a finished farm means its Food worker is walking in
-- to tend the field: only then is the farm treated as open ground.
local function targetInFarm(to)
	for _, b in ipairs(staticFarms) do
		if to.X > b.x1 - 0.6 and to.X < b.x2 + 0.6 and to.Z > b.z1 - 0.6 and to.Z < b.z2 + 0.6 then
			return true
		end
	end
	return false
end

local function boxesFor(to)
	syncStatic()
	return obstacleBoxes(targetInFarm(to))
end

local function inBox(box, p, c)
	return p.X > box.x1 - c and p.X < box.x2 + c and p.Z > box.z1 - c and p.Z < box.z2 + c
end

local function pointBlocked(p, boxes, c)
	for _, box in ipairs(boxes) do
		if inBox(box, p, c) then
			return true
		end
	end
	return false
end

local function segBlocked(a, b, boxes, clear)
	local c = clear or CLEAR
	a, b = flat(a), flat(b)
	local steps = math.max(1, math.ceil((b - a).Magnitude / 1.5))
	for i = 0, steps do
		if pointBlocked(a:Lerp(b, i / steps), boxes, c) then
			return true
		end
	end
	return false
end

-- ---------- Fallback A* ----------

local function planAStar(from, to, boxes)
	-- A villager standing inside an obstacle box (a farm field, a building site)
	-- must be able to walk out, and a work spot overlapping a resource mark must
	-- stay reachable: boxes that hold the start or the goal point are left out,
	-- so the grid never starts or ends inside a sealed island.
	do
		local solid = {}
		for _, box in ipairs(boxes) do
			if not inBox(box, from, CLEAR) and not inBox(box, to, CLEAR) then
				table.insert(solid, box)
			end
		end
		boxes = solid
	end
	local minX = math.max(WORLD_MIN, math.min(from.X, to.X) - GRID_PAD)
	local maxX = math.min(WORLD_MAX, math.max(from.X, to.X) + GRID_PAD)
	local minZ = math.max(WORLD_MIN, math.min(from.Z, to.Z) - GRID_PAD)
	local maxZ = math.min(WORLD_MAX, math.max(from.Z, to.Z) + GRID_PAD)
	local cols = math.floor((maxX - minX) / GRID_CELL) + 1
	local rows = math.floor((maxZ - minZ) / GRID_CELL) + 1
	local function idx(ix, iz)
		return (iz - 1) * cols + ix
	end
	local function cellOf(p)
		return math.clamp(math.floor((p.X - minX) / GRID_CELL) + 1, 1, cols),
			math.clamp(math.floor((p.Z - minZ) / GRID_CELL) + 1, 1, rows)
	end
	local function centre(ix, iz)
		return V(minX + (ix - 0.5) * GRID_CELL, 0, minZ + (iz - 0.5) * GRID_CELL)
	end

	-- Cells are tested against the boxes only when the search reaches them
	-- (memoised), instead of testing the whole grid up front: a short trip
	-- now costs a few hundred box tests instead of tens of thousands.
	local six, siz = cellOf(from)
	local tix, tiz = cellOf(to)
	local start, goal = idx(six, siz), idx(tix, tiz)
	local blockedCache = { [start] = false, [goal] = false }
	local blocked = setmetatable({}, {
		__index = function(_, i)
			local known = blockedCache[i]
			if known == nil then
				known = pointBlocked(centre((i - 1) % cols + 1, (i - 1) // cols + 1), boxes, CLEAR)
				blockedCache[i] = known
			end
			return known
		end,
	})

	local heap = {}
	local function push(node)
		table.insert(heap, node)
		local i = #heap
		while i > 1 do
			local p = i // 2
			if heap[p].f <= heap[i].f then break end
			heap[p], heap[i] = heap[i], heap[p]
			i = p
		end
	end
	local function pop()
		local top = heap[1]
		heap[1] = heap[#heap]
		table.remove(heap)
		local i = 1
		while true do
			local l, r, s = i * 2, i * 2 + 1, i
			if l <= #heap and heap[l].f < heap[s].f then s = l end
			if r <= #heap and heap[r].f < heap[s].f then s = r end
			if s == i then break end
			heap[i], heap[s] = heap[s], heap[i]
			i = s
		end
		return top
	end
	local function heur(ix, iz)
		local dx, dz = math.abs(ix - tix), math.abs(iz - tiz)
		return math.max(dx, dz) + 0.414 * math.min(dx, dz) -- octile
	end

	local gScore, came, closed = { [start] = 0 }, {}, {}
	push({ i = start, f = heur(six, siz) })
	local dirs = { { 1, 0, 1 }, { -1, 0, 1 }, { 0, 1, 1 }, { 0, -1, 1 }, { 1, 1, 1.414 }, { 1, -1, 1.414 }, { -1, 1, 1.414 }, { -1, -1, 1.414 } }
	local found, expanded = nil, 0
	while #heap > 0 do
		local node = pop()
		if not closed[node.i] then
			closed[node.i] = true
			if node.i == goal then
				found = goal
				break
			end
			expanded += 1
			if expanded > MAX_ASTAR_NODES then break end
			local ix = (node.i - 1) % cols + 1
			local iz = (node.i - 1) // cols + 1
			for _, d in ipairs(dirs) do
				local nx, nz = ix + d[1], iz + d[2]
				if nx >= 1 and nx <= cols and nz >= 1 and nz <= rows then
					local ni = idx(nx, nz)
					local corner = d[1] ~= 0 and d[2] ~= 0
						and (blocked[idx(ix + d[1], iz)] or blocked[idx(ix, iz + d[2])])
					if not blocked[ni] and not closed[ni] and not corner then
						local ng = gScore[node.i] + d[3]
						if not gScore[ni] or ng < gScore[ni] then
							gScore[ni] = ng
							came[ni] = node.i
							push({ i = ni, f = ng + heur(nx, nz) })
						end
					end
				end
			end
		end
	end
	if not found then return nil end

	local cells = {}
	local node = found
	while node do
		table.insert(cells, 1, centre((node - 1) % cols + 1, (node - 1) // cols + 1))
		node = came[node]
	end
	-- String-pull: keep only the corners the straight line can't skip.
	local path, anchor, prev = {}, from, nil
	for _, c in ipairs(cells) do
		if prev and segBlocked(anchor, c, boxes) then
			table.insert(path, prev)
			anchor = prev
		end
		prev = c
	end
	table.insert(path, to)
	return path
end

-- ---------- Planning ----------

-- Returns a list of flat points and a set of indices that need a jump.
-- The dressed buildings are non-collidable for physics (PlaceTemplates), so
-- PathfindingService sees empty ground and plans straight through houses. The
-- obstacle-box A* below is the reliable planner; the pathfinder is only a
-- backup for the rare case the grid finds nothing, and its result is trusted
-- only if it never crosses an obstacle box.
local function crossFree(from, pts, boxes)
	local prev = flat(from)
	for _, p in ipairs(pts) do
		if segBlocked(prev, p, boxes) then return false end
		prev = p
	end
	return true
end

local function planPath(from, to, boxes)
	local astar = planAStar(flat(from), to, boxes)
	if astar then return astar, {} end
	local ok, pts, jumps = pcall(function()
		local p = PathfindingService:CreatePath({
			AgentRadius = 1, AgentHeight = 3, AgentCanJump = true,
			AgentCanClimb = false, WaypointSpacing = 4,
		})
		p:ComputeAsync(V(from.X, from.Y + 3, from.Z), V(to.X, from.Y + 3, to.Z))
		if p.Status ~= Enum.PathStatus.Success then return nil end
		local smooth, jumpSet, anchor = {}, {}, from
		local wps = p:GetWaypoints()
		for i, wp in ipairs(wps) do
			local pt = flat(wp.Position)
			local isJump = wp.Action == Enum.PathWaypointAction.Jump
			local nextPt = wps[i + 1] and flat(wps[i + 1].Position)
			-- Keep a waypoint when it is a jump, or when skipping it would cut a corner.
			if isJump or (nextPt and segBlocked(anchor, nextPt, boxes, 1.2)) then
				if (pt - flat(anchor)).Magnitude > 1 then
					table.insert(smooth, pt)
					if isJump then jumpSet[#smooth] = true end
					anchor = pt
				end
			end
		end
		table.insert(smooth, to)
		return smooth, jumpSet
	end)
	if ok and pts and crossFree(from, pts, boxes) then
		return pts, jumps or {}
	end
	return { to }, {}
end

local function applyPath(rig, route, path, jumps)
	route.path, route.jumps, route.wp = path, jumps, 1
	route.planning = false
	route.lastReplan = os.clock()
	route.boxVersion = staticVersion
	local routed = #path > 1
	if rig:GetAttribute("Routed") ~= routed then
		rig:SetAttribute("Routed", routed)
	end
end

local function requestPlan(rig, route, from, to)
	local boxes = boxesFor(to)
	-- Remember which obstacle list this plan was made against: if a building
	-- appears while the plan is still computing, the route must be re-checked.
	local version = staticVersion
	if not segBlocked(from, to, boxes) then
		applyPath(rig, route, { to }, {}) -- clear line: no need to wait
		route.boxVersion = version
		return
	end
	route.token = (route.token or 0) + 1
	local token = route.token
	route.planning = true
	task.spawn(function()
		local path, jumps = planPath(from, to, boxes)
		-- Drop the result if the villager got a new goal meanwhile.
		if routes[rig] == route and route.token == token then
			applyPath(rig, route, path, jumps)
			route.boxVersion = version
		end
	end)
end

local function targetFor(rig)
	local goal = rig:GetAttribute("NavTarget")
	if typeof(goal) ~= "Vector3" then
		goal = ground.GP_Camp.Position + V((workerIndex(rig) - 2) * 5, 0, 5)
	end
	return flat(goal)
end

-- ---------- Walking ----------

local function sidestep(rig, route, hum, pos, target)
	local step = route.path[route.wp] - pos
	local dir = flat(step).Magnitude > 0.1 and flat(step) or (target - pos)
	if dir.Magnitude < 0.1 then return end
	dir = dir.Unit
	local ahead = pos + dir * 2.5
	table.insert(temps, { x = ahead.X, z = ahead.Z, r = 1.5, expiresAt = os.clock() + 6 })
	if #temps > 12 then table.remove(temps, 1) end

	route.stuckCount = (route.stuckCount or 0) + 1
	local dist = 3.5 + math.min(route.stuckCount - 1, 3) * 1.5 -- widen on repeats
	local boxes = boxesFor(target)
	local perp = V(-dir.Z, 0, dir.X)
	route.side = -(route.side or 1)
	local side = perp * route.side
	if segBlocked(pos, pos + side * dist, boxes, 0.4) and not segBlocked(pos, pos - side * dist, boxes, 0.4) then
		side = -side -- the other side is free, use it
	end
	route.path, route.jumps, route.wp = { pos + side * dist, target }, {}, 1
	route.replanAt = os.clock() + 0.7
	route.stuckT = 0
	route.lastPos = pos
	route.lastReplan = os.clock()
	hum.Jump = true
end

local function walk(rig, dt, workers)
	local root = rig:FindFirstChild("HumanoidRootPart")
	local hum = rig:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		routes[rig] = nil
		return
	end
	if hum.WalkSpeed ~= NORMAL_SPEED then
		hum.WalkSpeed = NORMAL_SPEED
	end
	if not owned[rig] then
		owned[rig] = true
		pcall(function() root:SetNetworkOwner(nil) end) -- server-driven, no client jitter
	end

	local target = targetFor(rig)
	local pos = flat(root.Position)
	local dist = (pos - target).Magnitude
	if dist < ARRIVE then
		if routes[rig] then
			routes[rig] = nil
			rig:SetAttribute("Routed", false)
			hum:MoveTo(root.Position) -- stop cleanly
		end
		return
	end

	local route = routes[rig]
	if not route or (route.dest - target).Magnitude > 1 then
		route = { dest = target, wp = 1, jumps = {}, stuckT = 0, lastPos = pos, lastReplan = 0, bestDist = dist }
		routes[rig] = route
		requestPlan(rig, route, pos, target)
	elseif route.replanAt and os.clock() >= route.replanAt then
		route.replanAt = nil
		requestPlan(rig, route, pos, target)
	end
	if not route.path then return end -- first plan still computing

	-- Obstacles can appear on an old route (a house finished while the villager
	-- was walking): when the obstacle list changes, re-check the route and plan
	-- again, so she walks around the new building instead of through it.
	syncStatic()
	if route.boxVersion ~= staticVersion then
		route.boxVersion = staticVersion
		if #route.path <= 1 then
			-- A straight line was clear when planned; with new obstacles it must
			-- be planned again rather than trusted.
			routes[rig] = nil
			return
		end
		local boxes = boxesFor(target)
		local clearPath, prev = true, flat(pos)
		for i = 1, #route.path - 1 do
			local p = route.path[i]
			if segBlocked(prev, p, boxes, 0.4) then
				clearPath = false
				break
			end
			prev = p
		end
		if not clearPath then
			routes[rig] = nil
			return
		end
	end

	while route.wp < #route.path and (route.path[route.wp] - pos).Magnitude < WP_REACH do
		if route.jumps[route.wp] then hum.Jump = true end
		route.wp += 1
	end

	-- Crew spacing: step around teammates instead of shoving through them.
	local push = Vector3.zero
	for _, other in ipairs(workers) do
		if other ~= rig then
			local oroot = other:FindFirstChild("HumanoidRootPart")
			if oroot then
				local d = pos - flat(oroot.Position)
				local m = d.Magnitude
				if m > 0.05 and m < CREW_RADIUS then
					push += d.Unit * ((CREW_RADIUS - m) / CREW_RADIUS)
				elseif m <= 0.05 then
					push += V(workerIndex(rig) % 2 == 0 and 1 or -1, 0, 0)
				end
			end
		end
	end
	local wp = route.path[route.wp]
	hum:MoveTo(V(wp.X, root.Position.Y, wp.Z) + push * 1.6)

	-- Real progress toward the goal clears the stuck history.
	if dist < route.bestDist - 2 then
		route.bestDist = dist
		route.stuckCount = 0
	end
	-- Stuck check on real time, not frame count.
	if (pos - route.lastPos).Magnitude < STUCK_MOVE then
		route.stuckT += dt
	else
		route.stuckT = 0
		route.lastPos = pos
	end
	if route.stuckT > STUCK_TIME and not route.planning and os.clock() - route.lastReplan > REPLAN_COOLDOWN then
		sidestep(rig, route, hum, pos, target)
	end
end

-- ---------- Loop ----------

ground.ChildRemoved:Connect(function(child)
	routes[child] = nil
	owned[child] = nil
end)

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < TICK then return end
	local step = acc
	acc = 0
	local workers = {}
	for _, rig in ipairs(ground:GetChildren()) do
		if rig:IsA("Model") and rig.Name:match("^Worker%d+$") and rig:FindFirstChild("HumanoidRootPart") then
			table.insert(workers, rig)
		end
	end
	for _, rig in ipairs(workers) do
		local ok, err = pcall(walk, rig, step, workers)
		if not ok then warn("[VillagerNav]", rig.Name, err) end
	end
end)