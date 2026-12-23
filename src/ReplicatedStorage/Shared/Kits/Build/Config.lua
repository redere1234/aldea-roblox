-- Build kit settings. This is the only file of the kit a game changes.
-- The kit's scripts read it at start and stop with an error that names the line at fault.

local Balance = require(script.Parent.Parent.Parent:WaitForChild("Balance"))

local Config = {
	-- How things snap.
	--   "grid": things stand on the floor (or on top of others, with stack) in cells of Cell studs.
	--   "blocks": a sandbox. Every thing is one block of Cell x Cell x Cell studs, placed face to face
	--     on the floor or on another block.
	Mode = "grid",

	-- Where players build.
	--   "areas": on the map's build areas (anchors with Role "build-area", or parts tagged BuildArea).
	--   "plot": on the player's own plot of the Bases kit, and nowhere else. Needs the Bases kit.
	--   "anywhere": on any ground ("grid" only).
	Where = "anywhere",

	-- The size of one grid cell, in studs. A thing's footprint is counted in cells.
	-- 1: a thing lands where the player points, a stud at a time.
	Cell = 1,

	-- How far from the player's character a thing may be placed, removed or moved, in studs.
	Reach = 1500,

	-- build: the key that enters and leaves build mode. turn: the key that turns the ghost a quarter.
	-- A screen may fire GameEvents.BuildToggle instead of the key (and BuildChoose to pick a thing).
	Keys = { build = "Y", turn = "U" },

	-- true: the kit's own picker at the screen's right edge (a Build button, then one slot per thing,
	-- Move and Remove). false: no picker; the build key takes the cheapest thing (the one thing, when
	-- Things has one), and your own screen may fire BuildToggle and BuildChoose.
	Picker = false,

	-- The stat prices are paid in. With the Economy kit it must be in Economy's Stats; without it,
	-- it is a number attribute on the Player (the kit sets it to 0 when your game sets none).
	-- nil: building is free.
	Stat = nil,

	-- The share of a thing's price a player gets back when they remove it (0.5 = half).
	Refund = 0.5,

	-- The kit's playtest (proof.json) sets the Workspace attribute BuildPlaytest: then the kit stages
	-- the proof itself (a spot ahead of the camera, the first piece's price). Never set it in a game.

	-- true or left out: a placed or moved thing drops onto its cell with a small bounce, on every screen.
	-- false: no settle, so an effects script can draw its own on BuildPlaced and BuildMoved.
	Effects = false,

	-- What players place, by id. The picker shows them from the cheapest.
	--   template: a model in ReplicatedStorage/Assets/Models or ServerStorage/Models. Absent: the model
	--     named as the id. The import builds the ones named here (kit.json needs.models).
	--     The thing's footprint and height come from the model's own box.
	--   size: Vector3 studs. Needed: the plain block the kit builds, marked Placeholder, when the model
	--     is missing (Workspace attribute BuildPlaceholders counts them).
	--   color: the plain block's Color3. footprint = { x, z }: cells it covers. Absent: worked out from
	--     the model's box, or from size.
	--   price: paid in Stat when placed (0 when absent). limit: most a player has standing at once.
	--   stack = true: it may stand on top of other placed things (a lamp on a table, a wall on a floor tile).
	--   pays: Stat each second to its builder while it stands (a machine in a tycoon).
	--   tags, attributes: what every placed copy carries, so another kit adopts it.
	--     { tags = { "Turret" }, attributes = { Kind = "Archer" } } is a Towers turret.
	-- House y Farm usan sus modelos; el resto de edificios de la aldea se leen de
	-- ReplicatedStorage/Shared/Balance (tamaño, color y límite) más abajo.
	Things = {
		Farm = { template = "Farm", size = Vector3.new(20, 7.7, 20), limit = Balance.Edificios.Farm.limite },
		House = { template = "House", size = Vector3.new(20, 22.4, 20), limit = Balance.Edificios.House.limite },
	},
}

-- Edificios nuevos (Pozo, Almacén, Empalizada...): no tienen modelo en Assets, así
-- que el kit coloca un bloque del tamaño de Balance y la aldea lo viste con piezas.
for id, info in Balance.Edificios do
	if not Config.Things[id] then
		Config.Things[id] = { size = info.size, color = info.color, limit = info.limite }
	end
end

return Config
