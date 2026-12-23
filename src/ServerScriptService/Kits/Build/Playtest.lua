local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Kits.Build.Config)
local Grid = require(ReplicatedStorage.Shared.Kits.Build.Grid)
local Rules = require(ReplicatedStorage.Shared.Kits.Build.Rules)
local Areas = require(script.Parent.Areas)
local Money = require(script.Parent.Money)
local Staging = require(script.Parent.Staging)
local Things = require(script.Parent.Things)

local KEY = "Y"
local TICK = 0.1
local SEARCH_EVERY = 1
local NO_VIEW = 3
local SETTLE = 0.3
local STAYED = 1.5
local MOVED_BACK = 3
local STAND_OVER = 4
local FRESH = 0.2
local PLACED_AFTER = 0.5
local GHOST_GRACE = 1
local KEY_GRACE = 6
local NEAR = 0.5
local SPOT_HEIGHT = 0.2
local SPOT_SIDE = 3
local SPOT_SEE_THROUGH = 0.75
local STAGES = { start = 0, ready = 1, ghost = 2, placed = 3 }
local WHY = {
	blocked = "something stands where the piece goes",
	far = "it is further from the player than Config.Reach",
	limit = "the player has as many of it standing as its limit allows",
	price = `the player has too little {Config.Stat} for it: a script of the game took what the kit gave`,
	outside = "the piece does not fit inside the build area",
	area = "it is not on a build area the player may use",
	mode = "build mode is off",
	loose = "a block must touch another block",
	unknown = "the kit could not read the click",
}

local Playtest = {}
local started = false
local view = nil
local test = { stage = "start" }

local function flat(vector)
	return vector * Vector3.new(1, 0, 1)
end

local function where(point)
	return string.format("%.0f, %.0f, %.0f", point.X, point.Y, point.Z)
end

local function setProblem(problem)
	workspace:SetAttribute("BuildPlaytestProblem", problem or "")
end

local function setStage(stage)
	if STAGES[stage] > STAGES[test.stage] then
		test.stage = stage
		workspace:SetAttribute("BuildPlaytestStage", stage)
	end
end

local function partsOf()
	local player = Players:GetPlayers()[1]
	local character = player and player.Character
	return player, character, character and character:FindFirstChild("HumanoidRootPart")
end

local function await(find, every)
	while true do
		local found, problem = find()
		if found then
			setProblem(nil)
			return found
		end
		setProblem(problem)
		task.wait(every or TICK)
	end
end

local function onView(player, camera, rootAt, ghost, reason)
	if player ~= Players:GetPlayers()[1] or typeof(camera) ~= "CFrame" or typeof(rootAt) ~= "Vector3" then
		return
	end
	view = {
		at = os.clock(),
		camera = camera,
		rootAt = rootAt,
		ghost = if typeof(ghost) == "Vector3" then ghost else nil,
		reason = if type(reason) == "string" then reason else nil,
	}
end

local function sight(root)
	local floor = Staging.floorUnder(view.rootAt, view.rootAt.Y)
	local look = flat(view.camera.LookVector)
	return {
		look = if look.Magnitude > 0.1 then look.Unit else flat(root.CFrame.LookVector).Unit,
		cameraLook = view.camera.LookVector,
		offset = view.camera.Position - view.rootAt,
		over = if floor then view.rootAt.Y - floor.Y else STAND_OVER,
	}
end

local function find(player, id, since)
	local _, _, root = partsOf()
	if not root then
		return nil, nil
	end
	if not view then
		return nil, if os.clock() - since > NO_VIEW then "the kit's LocalScript sent no camera view: StarterPlayerScripts.Features.Kits.Build must run for the player" else nil
	end
	local seen = sight(root)
	local parts = if Config.Where == "anywhere" then {} else Grid.areaParts(player.Name)
	if Config.Where == "plot" and #parts == 0 then
		return nil, 'Config.Where is "plot", but the player owns no plot of the Bases kit yet: the player must claim one before this playtest'
	end
	local place, blocker
	if #parts > 0 then
		place, blocker = Staging.onAreas(id, seen, root, parts)
	else
		place, blocker = Staging.onGround(id, seen, root, Config.Where == "areas")
	end
	if not place then
		return nil, Staging.noRoom(root, id, parts, blocker)
	end
	place.look = seen.look
	return place, nil
end

local function mark(place)
	if place.make then
		Areas.lay(Staging.AREA, CFrame.new(place.spot) * place.rotation, place.size.X, place.size.Y, workspace)
	end
	local side = math.min(Config.Cell * 0.8, SPOT_SIDE)
	local spot = Staging.part(Staging.SPOT, CFrame.new(place.spot + Vector3.new(0, SPOT_HEIGHT / 2, 0)) * place.rotation, Vector3.new(side, SPOT_HEIGHT, side), true)
	spot.Transparency = SPOT_SEE_THROUGH
end

local function stand(place)
	local pivotedAt, pivots = 0, 0
	await(function()
		local _, character, root = partsOf()
		if not root then
			return nil
		end
		if flat(root.Position - place.stand).Magnitude >= STAYED then
			local at = place.stand + Vector3.new(0, STAND_OVER, 0)
			character:PivotTo(CFrame.lookAt(at, at + place.look))
			pivotedAt, pivots = os.clock(), pivots + 1
			return nil, if pivots > MOVED_BACK then `the player does not stay where the kit stood them, at {where(place.stand)}: a script of the game moves them` else nil
		end
		return os.clock() - pivotedAt >= SETTLE
	end)
	await(function()
		if view.at < pivotedAt + SETTLE + FRESH then
			return nil
		end
		local seen, blocker = Staging.seen(view.camera.Position, view.camera.LookVector, place.spot)
		return seen, if seen then nil else `the camera does not see Workspace.{Staging.SPOT} from where the kit stood the player{if blocker then ": " .. blocker .. " is in the way" else ""}`
	end)
end

local function placeholders()
	local count = workspace:GetAttribute("BuildPlaceholders")
	if count == 0 then
		return nil
	end
	return `{count} Things line(s) with no model, placed as plain blocks: {workspace:GetAttribute("BuildPlaceholderList")}. Name a model in ReplicatedStorage/Assets/Models as each template: the import builds the ones in kit.json needs.models`
end

local function offGhost(player, ghost)
	local choice = player:GetAttribute("BuildChoice")
	if choice ~= test.id then
		return `build mode is on with BuildChoice "{tostring(choice)}", not the first piece {test.id}: keep the kit's own choice while you test`
	end
	return `build mode is on, but the ghost does not stand on Workspace.{Staging.SPOT}{if ghost then " (it stands at " .. where(ghost) .. ")" else ""}: the playtest clicks the spot before it presses Y, so the mouse points at it`
end

local function ghostProblem(player, place)
	local now = os.clock()
	if not player:GetAttribute("Building") then
		test.buildingSince = nil
		if test.stage == "ready" and now - test.readyAt > KEY_GRACE then
			return "build mode is off: this playtest presses Y (Config.Keys.build) once it has pointed at the spot; no screen or script of the game may take that key"
		end
		return nil
	end
	test.buildingSince = test.buildingSince or now
	local ghost = view.ghost
	local on = ghost and flat(ghost - place.spot).Magnitude < NEAR and math.abs(ghost.Y - place.spot.Y) < 1
	if on and view.reason then
		return `the ghost stands red on Workspace.{Staging.SPOT}: {WHY[view.reason] or view.reason}`
	end
	if on then
		setStage("ghost")
		return nil
	end
	return if now - test.buildingSince > GHOST_GRACE then offGhost(player, ghost) else nil
end

local function onPlaced(player, place, who, body)
	if who ~= player or test.placedAt then
		return
	end
	local at = body:GetAttribute("Spot")
	if flat(at - place.spot).Magnitude >= NEAR then
		test.denied = `{body.Name} was placed at {where(at)}, not on Workspace.{Staging.SPOT} at {where(place.spot)}`
		return
	end
	test.placedAt = os.clock()
	task.delay(PLACED_AFTER, function()
		setStage("placed")
		setProblem(placeholders())
		test.done = true
	end)
end

local function watch(player, place)
	local placedConnection = Things.placed.Event:Connect(function(who, body)
		onPlaced(player, place, who, body)
	end)
	local deniedConnection = Things.denied.Event:Connect(function(who, _, reason)
		if who == player and not test.placedAt then
			test.denied = `the click on the spot was refused: {WHY[reason] or reason}`
		end
	end)
	-- The player can leave mid-test: stop watching then instead of looping forever.
	while not test.done and player.Parent do
		if not test.placedAt then
			setProblem(test.denied or ghostProblem(player, place))
		end
		task.wait(TICK)
	end
	placedConnection:Disconnect()
	deniedConnection:Disconnect()
end

local function firstPiece(player)
	local choice = player:GetAttribute("BuildChoice")
	return if type(choice) == "string" and Config.Things[choice] then choice else Grid.order()[1]
end

local function play()
	local player = await(function()
		local found, _, root = partsOf()
		return root and found
	end)
	local id = firstPiece(player)
	test.id = id
	if not Rules.isUnderLimit(player, id) then
		setProblem(`the player already has Things.{id}.limit of {id} standing: none may be placed`)
		return
	end
	local since = os.clock()
	local place = await(function()
		return find(player, id, since)
	end, SEARCH_EVERY)
	mark(place)
	stand(place)
	local price = Config.Things[id].price or 0
	if Config.Stat and price > 0 then
		Money.give(player, price, nil)
	end
	test.readyAt = os.clock()
	setStage("ready")
	watch(player, place)
end

local function begin()
	if started or not workspace:GetAttribute("BuildPlaytest") then
		return
	end
	started = true
	workspace:SetAttribute("BuildPlaytestStage", "start")
	if Config.Keys.build ~= KEY then
		setProblem(`Config.Keys.build is "{Config.Keys.build}", but this playtest presses {KEY}: set Keys.build = "{KEY}" while you test`)
		return
	end
	setProblem(nil)
	task.spawn(play)
end

function Playtest.start(event)
	event.OnServerEvent:Connect(onView)
	workspace:GetAttributeChangedSignal("BuildPlaytest"):Connect(begin)
	begin()
end

return Playtest
