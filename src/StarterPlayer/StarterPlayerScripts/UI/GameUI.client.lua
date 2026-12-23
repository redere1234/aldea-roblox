-- ===== STYLE "cartoony": white rounded cards with a navy outline and hard shadow, navy-outlined gradient sticker buttons, white Fredoka titles straddling the card edge. Paste VERBATIM above the game body; change only content. =====
-- Every builder returns plain Roblox instances. Buttons are TextButtons with Text = "" and a child TextLabel named "Label".
-- Item tables for shopPanel are positional: { iconId, "Name", "Description", "price", priceIconId, model }.
-- Lemonade's Cartoony theme (simulator-rounded-cartoon): the panel builder always adds the straddling title + side icon
-- lockup and the straddling red X; shops are a row of bounded product cells (name, art, note, green price pill).
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local playerGui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")

-- The palette, fonts and goal-card sizes, shared with the tutorial layer: assemble.mjs keeps these lines in the
-- GameUI script and also wraps them with the TUTORIAL table into the tutorial's look, so both read the same constants.
local rgb = Color3.fromRGB
-- Navy is the only outline colour; text fills are only white or navy (SUBTLE for second lines on a card).
local NAVY, SUBTLE, WHITE, BLACK = rgb(42, 43, 49), rgb(84, 86, 98), rgb(255, 255, 255), rgb(0, 0, 0)
local CELL, TRACK, BADGE_EDGE = rgb(235, 240, 252), rgb(118, 119, 128), rgb(48, 0, 0)
-- Two-stop sticker gradients { bottom, top }: the colour says what the action does.
local SWATCH = {
	green = { rgb(92, 239, 0), rgb(163, 253, 28) }, -- primary, buy, confirm, done
	red = { rgb(255, 2, 61), rgb(255, 39, 125) }, -- close, back, destructive
	blue = { rgb(87, 216, 255), rgb(135, 255, 249) }, -- secondary, info, progress, selected
	grey = { rgb(147, 149, 168), rgb(208, 212, 238) }, -- inactive, disabled
	gold = { rgb(252, 240, 111), rgb(255, 255, 127) }, -- rare, achievement
}
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
-- Icon asset ids in this style's look (Lemonade's catalog). Every icon is one of these, e.g. icon(card, ICONS.Trophy, 56).
local ICONS = {
	Cash = "139269626030201", Coin = "84697600263846", Crystal = "73150429062000", Diamond = "113197443840402",
	Ticket = "123370754779214", Star = "112684829478873", Heart = "105091426466171", Settings = "119570973950437",
	House = "101953044632807", ShoppingCart = "123838677183783", ShoppingBag = "120628031716892",
	Stats = "92574857197960", Upgrade = "124300905660565", Rebirth = "80234316052758", Trade = "71704954911252",
	Codes = "83034712079665", Fire = "72614983175888", Lighting = "106435208314105",
	MagnifyingGlass = "124585991248748", SoundOn = "78863931900480", SoundOff = "130491537894606",
	MusicOn = "136121323044955", MusicOff = "94429222601544", Trophy = "77830885604568", Medal = "136770365348318",
	Crown = "78843852703854", Chest = "76137715921998", Gift = "122416766679510", Key = "96066489256923",
	Lock = "113981661296218", LocationPin = "108187453204701", Target = "120517988406723", Clock = "109014091086075",
	Calendar = "108944239950574", Backpack = "118915534669949", Sword = "94091032987086", Shield = "93114601642790",
	Potion = "71202349341308", Egg = "113316632422703", Rocket = "93379001930135", Teleporter = "121913397438916",
	Scroll = "76733867334368", Book = "117316658726625", Hammer = "95064026158349", Axe = "75127143522091",
	Shovel = "84998465111718", Torch = "121599159289303", Bomb = "96872034340553", LuckyBlock = "115410948249385",
	Checkmark = "128850290702187", Close = "109798318511632", Info = "119677199991519", Plus = "127726919558379",
	Minus = "115333097448632", QuestionMark = "80027380832882", Warning = "122437442880819", Player = "99097554161865",
	Friend = "87070401810152", Team = "135436588486118", Skull = "126528254643859", Leaf = "122842695290895",
	Clover = "133633878118883", Cloud = "104293709713395", Wheat = "117191338665794", Apple = "120786616810420",
	Thunderstorm = "72607541698873", Fish = "138447037000903", Car = "80811272679454", Flag = "107191050740879",
	Map = "98033300660305", Bell = "135855579513617", Chat = "94298126681415", Eye = "76885082460519",
	Moon = "129094792369625", Sun = "90253844349485", Snowflake = "115401500194950", Water = "118945920299736",
	Tree = "73721761984177", Mountain = "110103389544495", Speed = "100402338773449", Hourglass = "133100898503343",
	Wrench = "123612915994782", Paw = "88750231673471", Food = "131831653905006", Pickaxe = "123924274061106",
	Wand = "139039986564474", Battery = "119980495505953", Bandage = "78795612948964", Dice = "125278872428987",
	Magnet = "113237606120555", Camera = "85674404974922", Bed = "136268471882090", Door = "138171313386017",
	Robot = "97157851604884", Ghost = "130065982611694", Hand = "74333203701936", Palette = "89668273267052",
	Play = "116639967831876", List = "85134842708421", Anchor = "102826002173873",
}
local GOAL_EDGE_PX, GOAL_RADIUS = 4, 14
-- The tutorial layer's look in this style: its goal card (a white row card, navy outline), bars (grey track, cyan
-- fill, green when ready), step pips and reward pop (white Fredoka with a black outline).

-- MIN_TEXT and MIN_TAP are design sizes; the minimums are in real screen px after every UIScale (a phone, 844x390,
-- shows the canvas at 0.6): text 14 px, taps 44 px. So 24 and 76 are the smallest a phone shows as they are.
local MIN_TEXT, MIN_TAP = 24, 76
local MIN_TEXT_PX, MIN_TAP_PX = 14, 44
local GRADIENT = {}
for colorName, pair in SWATCH do
	GRADIENT[colorName] = ColorSequence.new(pair[1], pair[2])
end
-- Card: radius, navy outline, hard shadow (drop, grow). Buttons: corner as a share of the short side, outline.
local CARD_RADIUS, CARD_EDGE_PX, SHADOW_DROP, SHADOW_GROW, SHADOW_ALPHA = 22, 7, 8, 6, 0.75
local STICKER_CORNER, BUTTON_EDGE_PX, CELL_RADIUS, CELL_EDGE_PX = 0.3, 4, 18, 3
-- Glyph outlines: 3 px on labels from 30 px up, 2 px below (3 px fills in Fredoka's counters at 24-26 px).
local LABEL_STROKE_PX, SMALL_STROKE_PX, SMALL_TEXT, TITLE_STROKE_PX = 3, 2, 30, 5
-- The straddle band: title (anchored 3/4 above the card's top edge), its side icon, and the X on the top-right corner.
local HEAD, PAD = 80, 28 -- card top to content (under the straddle band), content padding
local TITLE_X, TITLE_Y, TITLE_SIZE, TITLE_ICON, TITLE_ICON_GAP = 56, 6, 52, 88, 10
local CLOSE_W, CLOSE_H, CLOSE_INSET = 80, 76, 8 -- aspect 1.05, centred on the card's top-right corner
local PANEL_MIN_W, PANEL_MAX_W, PANEL_MAX_H = 520, 1100, 536
-- 4 cells fill the widest panel; the note has two lines (a 24 px line holds ~17 Fredoka characters in a cell).
local CELL_W, CELL_H, CELL_GAP, ART_PX, NOTE_H, PILL_MAX_W, SHOP_ROW = 244, 308, 16, 96, 56, 220, 4
local CHIP_W, CHIP_H, AMOUNT_W, AMOUNT_CORNER = 260, 52, 340, 0.45 -- HUD currency pill; a figure on a card
local GOAL_W, GOAL_H = 440, 88
local SLOT, SLOT_HELD = 84, 96
local RAIL_PX, MENU_W, MENU_H = 86, 120, 118
local TOAST_W, TOAST_H = 520, 64
-- A prompt card, in real px (a BillboardGui has no canvas scale): its tap area's width, the card's height, its key
-- badge, its inset, the tail's side, and the room below the tail's tip, where a tap on the prompt's point lands.
local PROMPT_W, PROMPT_H, PROMPT_KEY, PROMPT_GAP, PROMPT_TAIL, PROMPT_TAP = 360, 68, 44, 12, 18, 8
local PROMPT_TITLE, PROMPT_ACTION, POP_SECONDS = 18, 28, 0.25
local MIN_FILL, FILL_H = 0.04, 1.1 -- the fill pill is a little taller than its track
local PRESS = { hover = 1.06, rest = 1, down = 0.94 }
local SCALE_MIN, SCALE_MAX, DESIGN_H = 0.6, 1.3, 1080
local PREVIEW_FIELD, PREVIEW_ROOM, PREVIEW_SPIN, PREVIEW_FROM = 30, 1.05, 0.8, Vector3.new(0.55, 0.4, -1).Unit
-- The straddling title and side icon stand ~54 px above a panel's card, so panels keep 64 px at the canvas top.
local TOP_MARGIN, BOTTOM_KEEPOUT = 64, 110 -- panel top margin; room kept for the hotbar row
-- A phone keeps no hotbar row at the bottom, so its panels keep only a thin margin there: Roblox's iPhone 14
-- landscape reports a 368 px tall viewport (its safe area), a 613 canvas, and a 536 tall panel still fits unshrunk.
local PHONE_BOTTOM_KEEPOUT = 12
-- Roblox draws its menu button and chat/mic bar over the top-left corner: the currency stack starts 80 REAL px down
-- (the canvas scale is divided out, so a phone's 0.6 scale cannot slide the chips up under it).
local CORE_UI_PX = 80
local MENU_TOP_PC = 410 -- PC keeps the side menu clear of chat (top-left 500x400)
local PHONE_CANVAS_H = 900 -- a canvas shorter than this is a phone's
-- Phone hotbar: a column beside the currency stack, the menu column beside it. A phone's camera puts the prompt
-- under the player's feet at the bottom centre, where a centred hotbar slot covered its text.
local EDGE_X, ACTION_W, ZONE_GAP = 12, 110, 12
local MAX_TOASTS = 2

local HUD, CANVAS_H = nil, nil
local panelBottom = BOTTOM_KEEPOUT -- the room panels keep at the bottom of the canvas (relayout sets it)

local function new(className, props, parent)
	local inst = Instance.new(className)
	for key, value in props do
		inst[key] = value
	end
	inst.Parent = parent
	return inst
end

local function round(obj, px)
	new("UICorner", { CornerRadius = UDim.new(0, px) }, obj)
end

-- A corner as a share of obj's short side: 0.3 sticker, 0.45 near-pill, 1 full pill.
local function roundShare(obj, share)
	new("UICorner", { CornerRadius = UDim.new(share, 0) }, obj)
end

-- What one design px measures on screen at obj: every UIScale from obj up to its ScreenGui, multiplied.
local function screenScale(obj)
	local scale = 1
	while not obj:IsA("LayerCollector") do
		local uiScale = obj:FindFirstChildOfClass("UIScale")
		scale *= if uiScale then uiScale.Scale else 1
		obj = assert(obj.Parent, "Style: a size check needs the element inside a ScreenGui")
	end
	return scale
end

-- size, or when size shows under minPx on this screen at parent, the smallest design size that shows at minPx there.
-- A phone and a short window show the canvas at 0.6: what would be too small to read or tap there is grown, never
-- refused, since a refusal ends this script and the game has no UI on that screen. Each size it grows is warned once,
-- with the size to build at: what is grown may no longer fit the box it was given.
local grownSizes = {}
local function atLeast(size, minPx, parent)
	local scale = screenScale(parent)
	assert(scale > 0, "Style: a size is measured under a UIScale at 0")
	local least = math.ceil(minPx / scale)
	if size < least and not grownSizes[`{size}/{minPx}`] then
		grownSizes[`{size}/{minPx}`] = true
		warn(`Style: {if minPx == MIN_TAP_PX then "a button side" else "text"} of {size} is too small on this screen, so it is drawn at {least} and may no longer fit its box or may cover what is beside it. Build it at {math.max(least, math.ceil(minPx / 0.6))} or more: no screen grows that.`)
	end
	return math.max(size, least)
end

-- Border mode is load-bearing: the default (Contextual) draws nothing around an empty-text button.
local function edge(obj, color, px)
	new("UIStroke", { Color = color, Thickness = px, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, obj)
end

-- Navy on a card or cell (no outline); pass outlined = true for white glyphs with a black outline (on colour or the world).
local function text(parent, str, size, props)
	size = atLeast(size, MIN_TEXT_PX, parent)
	local outlined = props and props.outlined
	local label = new("TextLabel", {
		BackgroundTransparency = 1, FontFace = FONT, Text = str, TextSize = size, TextWrapped = true,
		TextColor3 = outlined and WHITE or NAVY, Size = UDim2.new(1, 0, 0, size + 6),
	}, parent)
	for key, value in props or {} do
		if key ~= "outlined" then
			label[key] = value
		end
	end
	if outlined then
		new("UIStroke", { Color = BLACK, Thickness = if size >= SMALL_TEXT then LABEL_STROKE_PX else SMALL_STROKE_PX }, label)
	end
	return label
end

local function icon(parent, assetId, px, props)
	assert(string.match(assetId, "^%d+$"), `Style: icon wants an asset id from ICONS, got "{assetId}"`)
	local image = new("ImageLabel", { BackgroundTransparency = 1, Image = "rbxassetid://" .. assetId, ScaleType = Enum.ScaleType.Fit, Size = UDim2.fromOffset(px, px) }, parent)
	for key, value in props or {} do
		image[key] = value
	end
	return image
end

local function preview(parent, source, iconId, px, props, spin)
	if not source then
		return icon(parent, iconId, px, props)
	end
	local viewport = new("ViewportFrame", {
		BackgroundTransparency = 1, Size = UDim2.fromOffset(px, px),
		Ambient = rgb(170, 170, 185), LightColor = WHITE, LightDirection = Vector3.new(-0.6, -1, -0.8),
	}, parent)
	for key, value in props or {} do
		viewport[key] = value
	end
	local archivable = source.Archivable
	source.Archivable = true
	local copy = source:Clone()
	source.Archivable = archivable
	for _, d in copy:GetDescendants() do
		if d:IsA("BaseScript") then
			d:Destroy()
		end
	end
	local model = copy
	if not copy:IsA("Model") then
		model = new("Model", {}, nil)
		copy.Parent = model
	end
	model.Parent = new("WorldModel", {}, viewport)
	local box, size = model:GetBoundingBox()
	local reach = math.max(math.sqrt(size.X ^ 2 + size.Z ^ 2), size.Y) / 2
	local away = reach * PREVIEW_ROOM / math.tan(math.rad(PREVIEW_FIELD / 2)) + reach
	local camera = new("Camera", { FieldOfView = PREVIEW_FIELD }, viewport)
	viewport.CurrentCamera = camera
	local turn = 0
	local function aim()
		local from = box:VectorToWorldSpace(CFrame.Angles(0, turn, 0):VectorToWorldSpace(PREVIEW_FROM))
		camera.CFrame = CFrame.lookAt(box.Position + from * away, box.Position)
	end
	aim()
	if spin then
		local stepped = RunService.RenderStepped:Connect(function(dt)
			turn += dt * PREVIEW_SPIN
			aim()
		end)
		viewport.Destroying:Connect(function()
			stepped:Disconnect()
		end)
	end
	return viewport
end

-- Hover grows, press squashes: a UIScale child tweened 0.1 s.
local function pressable(button)
	local scale = new("UIScale", {}, button)
	local info = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	local function to(value)
		TweenService:Create(scale, info, { Scale = value }):Play()
	end
	button.MouseEnter:Connect(function() to(PRESS.hover) end)
	button.MouseLeave:Connect(function() to(PRESS.rest) end)
	button.MouseButton1Down:Connect(function() to(PRESS.down) end)
	button.MouseButton1Up:Connect(function() to(PRESS.hover) end)
end

local function tapTarget(parent, w, h)
	w, h = atLeast(w, MIN_TAP_PX, parent), atLeast(h, MIN_TAP_PX, parent)
	return new("TextButton", { Text = "", AutoButtonColor = false, BorderSizePixel = 0, Size = UDim2.fromOffset(w, h), LayoutOrder = #parent:GetChildren() }, parent)
end

-- The sticker surface: white face under a two-stop vertical gradient, rounded, navy outline.
local function sticker(obj, colorName)
	obj.BackgroundColor3 = WHITE
	obj.BorderSizePixel = 0
	roundShare(obj, STICKER_CORNER)
	new("UIGradient", { Color = assert(GRADIENT[colorName], `Style: no sticker colour {colorName}`), Rotation = -90 }, obj)
	edge(obj, NAVY, BUTTON_EDGE_PX)
end

-- A bounded slot on a white card: pale blue-grey fill and a navy outline, never white on white.
local function cell(obj, edgePx)
	obj.BackgroundColor3 = CELL
	obj.BorderSizePixel = 0
	round(obj, CELL_RADIUS)
	edge(obj, NAVY, edgePx)
end

-- ===== screen: scaled root, zone frames, live relayout =====
local live = nil -- { root, scale, currency, menu, action, actionList }
local panels = {} -- { wrap, scale, h }
local openWrap = nil

local function viewHeight()
	return workspace.CurrentCamera.ViewportSize.Y
end

local function fitPanel(p)
	local fit = math.min(1, (CANVAS_H - TOP_MARGIN - panelBottom) / p.h)
	local shown = p.h * fit
	local centred = CANVAS_H / 2 + shown / 2 <= CANVAS_H - panelBottom and CANVAS_H / 2 - shown / 2 >= TOP_MARGIN
	p.scale.Scale = fit
	p.wrap.Position = UDim2.new(0.5, 0, 0, centred and CANVAS_H / 2 or TOP_MARGIN + shown / 2)
end

local function relayout()
	local s = math.clamp(viewHeight() / DESIGN_H, SCALE_MIN, SCALE_MAX)
	CANVAS_H = viewHeight() / s
	live.scale.Scale = s
	live.root.Size = UDim2.fromScale(1 / s, 1 / s)
	local phone = CANVAS_H < PHONE_CANVAS_H
	panelBottom = if phone then PHONE_BOTTOM_KEEPOUT else BOTTOM_KEEPOUT
	local top = CORE_UI_PX / s
	live.currency.Position = UDim2.fromOffset(EDGE_X, top)
	if phone then
		local actionX = EDGE_X + CHIP_W + ZONE_GAP
		live.menu.Position = UDim2.fromOffset(actionX + ACTION_W + ZONE_GAP, top)
		live.action.AnchorPoint, live.action.Position, live.action.Size = Vector2.zero, UDim2.fromOffset(actionX, top), UDim2.fromOffset(ACTION_W, 400)
		live.actionList.FillDirection, live.actionList.VerticalAlignment = Enum.FillDirection.Vertical, Enum.VerticalAlignment.Top
	else
		live.menu.Position = UDim2.fromOffset(EDGE_X, MENU_TOP_PC)
		live.action.AnchorPoint, live.action.Position, live.action.Size = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -16), UDim2.fromOffset(560, 110)
		live.actionList.FillDirection, live.actionList.VerticalAlignment = Enum.FillDirection.Horizontal, Enum.VerticalAlignment.Bottom
	end
	for _, p in panels do
		fitPanel(p)
	end
end

-- Zones: currency (top-left pills under Roblox's own corner buttons), menu (left column below chat), action (hotbar,
-- bottom centre; a column beside the currency on a phone), goals (right, below the tutorial band), toasts (above the
-- hotbar). Top-centre y 60-190 and the screen centre are left empty for other layers.
local function screen(name, order)
	assert(not live, "Style: screen() may be called once")
	local gui = new("ScreenGui", { Name = name, DisplayOrder = order, IgnoreGuiInset = true, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets }, playerGui)
	-- The client camera reports a 1 px tall viewport for its first frames (lemon-engine; Roblox can too), and the
	-- size checks read the real scale.
	while viewHeight() <= 1 do
		task.wait()
	end
	local root = new("Frame", { Name = "Root", BackgroundTransparency = 1 }, gui)
	local scale = new("UIScale", {}, root)
	local V, H = Enum.FillDirection.Vertical, Enum.FillDirection.Horizontal
	local VA, HA = Enum.VerticalAlignment, Enum.HorizontalAlignment
	local function zone(zoneName, anchor, pos, size, direction, align, halign)
		local frame = new("Frame", { Name = zoneName, BackgroundTransparency = 1, AnchorPoint = anchor, Position = pos, Size = size }, root)
		new("UIListLayout", { FillDirection = direction, Padding = UDim.new(0, ZONE_GAP), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = halign, VerticalAlignment = align }, frame)
		return frame
	end
	HUD = {
		-- relayout places it (its top is in real px).
		currency = zone("Currency", Vector2.zero, UDim2.new(), UDim2.fromOffset(CHIP_W, 4 * CHIP_H + 3 * ZONE_GAP), V, VA.Top, HA.Left),
		-- relayout places it (bottom centre, or a column beside the currency on a phone).
		action = zone("Action", Vector2.zero, UDim2.new(), UDim2.new(), H, VA.Bottom, HA.Center),
		goals = zone("Goals", Vector2.new(1, 0), UDim2.new(1, -20, 0, 200), UDim2.fromOffset(GOAL_W, 3 * GOAL_H + 2 * ZONE_GAP), V, VA.Top, HA.Right),
		toasts = zone("Toasts", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -(BOTTOM_KEEPOUT + 22)), UDim2.fromOffset(TOAST_W, 2 * TOAST_H + ZONE_GAP), V, VA.Bottom, HA.Center),
		menu = zone("Menu", Vector2.zero, UDim2.new(), UDim2.fromOffset(MENU_W, 400), V, VA.Top, HA.Center),
	}
	live = { root = root, scale = scale, currency = HUD.currency, menu = HUD.menu, action = HUD.action, actionList = HUD.action:FindFirstChildOfClass("UIListLayout") }
	relayout()
	local camera = workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(relayout)
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(relayout)
		relayout()
	end)
	return gui, root, HUD
end

-- ===== buttons =====
-- The visible text (and an optional icon LEFT of it) as one centred group: white Fredoka, black outline.
local function label(button, str, size, iconId, iconPx)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, button)
	if iconId then
		icon(button, iconId, iconPx, { LayoutOrder = 1 })
	end
	return text(button, str, size, {
		Name = "Label", outlined = true, TextWrapped = false, LayoutOrder = 2,
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, size + 6),
	})
end

-- Any sticker button: colour by action (green, red, blue, grey, gold), navy outline, press feedback. Add a label or icon.
local function stickerButton(parent, colorName, w, h)
	local b = tapTarget(parent, w, h)
	sticker(b, colorName)
	pressable(b)
	return b
end

-- Green sticker; optional icon (a price's currency) left of the label.
local function primaryButton(parent, str, w, h, iconId)
	local b = stickerButton(parent, "green", w, h)
	label(b, str, math.max(MIN_TEXT, math.floor(h * 0.5)), iconId, math.floor(h * 0.6))
	return b
end

-- Red sticker X, its centre ON the card's top-right corner (half in, half out).
local function closeButton(card, onClose)
	local b = stickerButton(card, "red", CLOSE_W, CLOSE_H)
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.new(1, -CLOSE_INSET, 0, 0)
	b.ZIndex = 6
	label(b, "X", 44)
	b.MouseButton1Click:Connect(onClose)
	return b
end

-- A side-rail button: square sticker with its icon, the name under it (white, outlined), optional red count badge.
-- Returns the button; its holder takes the next LayoutOrder in parent.
local function menuButton(parent, colorName, iconId, str, badge)
	assert(utf8.len(str) <= 8, "Style: menu label longer than 8 characters")
	local holder = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(MENU_W, MENU_H), LayoutOrder = #parent:GetChildren() }, parent)
	local b = stickerButton(holder, colorName, RAIL_PX, RAIL_PX)
	b.AnchorPoint, b.Position = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0)
	icon(b, iconId, 56, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	text(b, str, 24, { Name = "Label", outlined = true, TextWrapped = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 2), Size = UDim2.fromOffset(MENU_W, 30) })
	if badge then
		local dot = new("Frame", { BorderSizePixel = 0, BackgroundColor3 = WHITE, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(36, 36), ZIndex = 3 }, b)
		roundShare(dot, 1)
		new("UIGradient", { Color = GRADIENT.red, Rotation = -90 }, dot)
		edge(dot, BADGE_EDGE, 3)
		text(dot, tostring(badge), 24, { outlined = true, ZIndex = 3, Size = UDim2.fromScale(1, 1) })
	end
	return b
end

-- ===== HUD pieces =====
-- An icon poking past the left end of a rounded pill, the amount in navy beside it.
local function amountPill(parent, iconId, amount, w, fill, edgePx)
	local frame = new("Frame", { BackgroundColor3 = fill, BorderSizePixel = 0, Size = UDim2.fromOffset(w, CHIP_H), LayoutOrder = #parent:GetChildren() }, parent)
	roundShare(frame, AMOUNT_CORNER)
	edge(frame, NAVY, edgePx)
	icon(frame, iconId, CHIP_H + 4, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -10, 0.5, 0) })
	local amountLabel = text(frame, amount, 32, { TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, CHIP_H + 4, 0.5, 0), Size = UDim2.new(1, -(CHIP_H + 16), 0, 38) })
	return frame, amountLabel
end

-- White pill on the world. Returns the pill and its amount label.
local function currency(parent, iconId, amount)
	return amountPill(parent, iconId, amount, CHIP_W, WHITE, BUTTON_EDGE_PX)
end

-- An amount inside a panel: the same pill as a bounded cell (a white pill would vanish on the white card).
local function panelAmount(parent, iconId, amount)
	return amountPill(parent, iconId, amount, AMOUNT_W, CELL, CELL_EDGE_PX)
end

-- An idle slot is a bounded cell; the held one is a cyan sticker, lifted (taller, bottom-aligned in the row).
local function hotbarSlot(parent, iconId, index, countText, held, model)
	local px = held and SLOT_HELD or SLOT
	local b = tapTarget(parent, px, px)
	if held then
		sticker(b, "blue")
	else
		cell(b, BUTTON_EDGE_PX)
	end
	pressable(b)
	preview(b, model, iconId, px - 40, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	text(b, tostring(index), 24, { outlined = held, Position = UDim2.fromOffset(9, 2), Size = UDim2.fromOffset(30, 28), TextXAlignment = Enum.TextXAlignment.Left })
	text(b, countText, 24, { outlined = held, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -7, 1, -2), Size = UDim2.fromOffset(64, 30), TextXAlignment = Enum.TextXAlignment.Right })
	return b
end

-- Pill progress bar: grey track, navy outline, a cyan (or green) fill pill with its own outline, the count ON the
-- bar. Returns the track and set(fraction, colorName, countText).
local function bar(parent, w, h, textSize)
	local track = new("Frame", { BackgroundColor3 = TRACK, BorderSizePixel = 0, Size = UDim2.fromOffset(w, h) }, parent)
	roundShare(track, 1)
	edge(track, NAVY, BUTTON_EDGE_PX)
	local fill = new("Frame", { BackgroundColor3 = WHITE, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5) }, track)
	roundShare(fill, 1)
	local shade = new("UIGradient", { Rotation = -90 }, fill)
	fill.Name = "Fill"
	edge(fill, NAVY, CELL_EDGE_PX)
	local count = text(track, "", textSize, { outlined = true, TextWrapped = false, Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	return track, function(fraction, colorName, countText)
		fill.Visible = fraction > 0
		fill.Size = UDim2.fromScale(math.clamp(fraction, MIN_FILL, 1), FILL_H)
		shade.Color = GRADIENT[colorName]
		count.Text = countText
	end
end

-- A goal: white row card, icon, navy name, progress bar with "current/target". Returns row, setProgress, setDone.
local function goalRow(parent, iconId, str)
	local row = new("Frame", { BackgroundColor3 = WHITE, BorderSizePixel = 0, Size = UDim2.fromOffset(GOAL_W, GOAL_H), LayoutOrder = #parent:GetChildren() }, parent)
	round(row, GOAL_RADIUS)
	edge(row, NAVY, GOAL_EDGE_PX)
	icon(row, iconId, 60, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0) })
	text(row, str, 26, { TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(86, 8), Size = UDim2.new(1, -100, 0, 32) })
	local track, setBar = bar(row, GOAL_W - 104, 30, 24)
	track.Position = UDim2.fromOffset(86, 46)
	-- Green only once done: a goal can need a purchase after its stat is reached, so only setDone says done.
	local function setDone()
		setBar(1, "green", "Done!")
	end
	local function setProgress(current, target)
		assert(target > 0, "Style: goal target must be positive")
		setBar(current / target, "blue", current .. "/" .. target)
	end
	return row, setProgress, setDone
end

-- A cyan sticker chip: icon left, one line of white outlined text. At most MAX_TOASTS; a new one pushes the oldest out.
local function toast(parent, iconId, str)
	local shown = {}
	for _, child in parent:GetChildren() do
		if child:IsA("Frame") then
			table.insert(shown, child)
		end
	end
	if #shown >= MAX_TOASTS then
		shown[1]:Destroy()
	end
	local t = new("Frame", { Size = UDim2.fromOffset(TOAST_W, TOAST_H), LayoutOrder = #parent:GetChildren() }, parent)
	sticker(t, "blue")
	icon(t, iconId, 46, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0) })
	text(t, str, 26, { outlined = true, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 70, 0.5, 0), Size = UDim2.new(1, -84, 0, 32) })
	return t
end

-- For a BillboardGui (about 150x46): the pill bar with the seconds left on it.
local function growthBar(billboard, w)
	local track, setBar = bar(billboard, w - 2 * BUTTON_EDGE_PX - 4, 32, 22)
	track.AnchorPoint, track.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	return function(fraction, secondsText)
		setBar(fraction, "blue", secondsText)
	end
end

-- For a BillboardGui (about 200x56): a sticker chip in the colour of the thing's state (a SWATCH name), an icon from
-- ICONS or a word, and the value beside it (its label Value). Returns the chip and set(value, colorName).
local function worldCard(billboard, iconOrWord, value, colorName)
	local chip = new("Frame", { Name = "Chip", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -2 * BUTTON_EDGE_PX, 1, -2 * BUTTON_EDGE_PX) }, billboard)
	sticker(chip, colorName)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, chip)
	if string.match(iconOrWord, "^%d+$") then
		icon(chip, iconOrWord, 36, { LayoutOrder = 1 })
	else
		text(chip, iconOrWord, 24, { outlined = true, TextWrapped = false, LayoutOrder = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30) })
	end
	local valueLabel = text(chip, value, 26, { Name = "Value", outlined = true, TextWrapped = false, LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 32) })
	local shade = chip:FindFirstChildOfClass("UIGradient")
	return chip, function(newValue, newColorName)
		valueLabel.Text = newValue
		if newColorName then
			shade.Color = assert(GRADIENT[newColorName], `Style: no sticker colour {newColorName}`)
		end
	end
end

-- For a ProximityPrompt Play no longer draws (its Style Custom on the client's copy before it shows): a BillboardGui
-- in the PlayerGui, its Adornee the prompt's parent, the tail's tip on the prompt's point. A white card with a navy key
-- badge (the key, or a tap mark for touch) left of the ObjectText, small, over the ActionText, big; it pops in, the
-- badge fills while a hold runs, and a tap on it holds the prompt (touch, or ClickablePrompt). Call it on
-- ProximityPromptService.PromptShown with the prompt and input type that passes; Destroy it on PromptHidden.
local function promptCard(prompt, inputType)
	local touch = inputType == Enum.ProximityPromptInputType.Touch
	local clickable = touch or prompt.ClickablePrompt
	local drop = math.ceil(PROMPT_TAIL * math.sqrt(2) / 2) -- the tail's tip below the card
	local h = PROMPT_H + drop + PROMPT_TAP
	local billboard = new("BillboardGui", {
		Name = "PromptCard", Adornee = prompt.Parent, Active = clickable, AlwaysOnTop = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Size = UDim2.fromOffset(PROMPT_W, h),
		-- Lifted by a share of its own height, so the tip stays on the point at every distance (a StudsOffset doesn't).
		SizeOffset = Vector2.new(0, 0.5 - PROMPT_TAP / h),
	}, nil)
	local root = tapTarget(billboard, PROMPT_W, h)
	root.Name, root.BackgroundTransparency = "Tap", 1
	root.AnchorPoint, root.Position = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1)
	local card = new("Frame", {
		Name = "Card", BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 2, AutomaticSize = Enum.AutomaticSize.X,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(PROMPT_H, PROMPT_H),
	}, root)
	round(card, GOAL_RADIUS)
	edge(card, NAVY, GOAL_EDGE_PX)
	new("UIPadding", { PaddingRight = UDim.new(0, PROMPT_GAP + 4) }, card)
	-- Behind the card, so only its lower half pokes out below it.
	local tail = new("Frame", { BackgroundColor3 = WHITE, BorderSizePixel = 0, Rotation = 45, ZIndex = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, PROMPT_H), Size = UDim2.fromOffset(PROMPT_TAIL, PROMPT_TAIL) }, root)
	edge(tail, NAVY, GOAL_EDGE_PX)
	local badge = new("Frame", { Name = "Key", BackgroundColor3 = NAVY, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, PROMPT_GAP, 0.5, 0), Size = UDim2.fromOffset(PROMPT_KEY, PROMPT_KEY) }, card)
	roundShare(badge, STICKER_CORNER)
	if touch then
		local ring = new("Frame", { BackgroundTransparency = 1, ZIndex = 2, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.55, 0.55) }, badge)
		roundShare(ring, 1)
		edge(ring, WHITE, CELL_EDGE_PX)
		local dot = new("Frame", { BackgroundColor3 = WHITE, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.4, 0.4) }, ring)
		roundShare(dot, 1)
	else
		local key = if inputType == Enum.ProximityPromptInputType.Gamepad then (string.gsub(prompt.GamepadKeyCode.Name, "^Button", "")) else prompt.KeyboardKeyCode.Name
		text(badge, key, if utf8.len(key) <= 2 then 26 else MIN_TEXT_PX, { outlined = true, TextWrapped = false, ZIndex = 2, Size = UDim2.fromScale(1, 1) })
	end
	local x = 2 * PROMPT_GAP + PROMPT_KEY
	local titled = prompt.ObjectText ~= ""
	if titled then
		text(card, prompt.ObjectText, PROMPT_TITLE, { Name = "ObjectText", TextColor3 = SUBTLE, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, AutomaticSize = Enum.AutomaticSize.X, Position = UDim2.fromOffset(x, 6), Size = UDim2.fromOffset(0, PROMPT_TITLE + 4) })
	end
	text(card, prompt.ActionText, PROMPT_ACTION, {
		Name = "ActionText", TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, AutomaticSize = Enum.AutomaticSize.X,
		AnchorPoint = Vector2.new(0, if titled then 1 else 0.5), Position = UDim2.new(0, x, if titled then 1 else 0.5, if titled then -6 else 0),
		Size = UDim2.fromOffset(0, PROMPT_ACTION + 6),
	})
	local connections = {}
	if prompt.HoldDuration > 0 then
		local fill = new("Frame", { BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0) }, badge)
		roundShare(fill, STICKER_CORNER)
		new("UIGradient", { Color = GRADIENT.blue, Rotation = -90 }, fill)
		local function fillTo(share, seconds)
			TweenService:Create(fill, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, share) }):Play()
		end
		table.insert(connections, prompt.PromptButtonHoldBegan:Connect(function() fillTo(1, prompt.HoldDuration) end))
		table.insert(connections, prompt.PromptButtonHoldEnded:Connect(function() fillTo(0, 0.1) end))
	end
	local held = false
	local function release()
		if held then
			held = false
			prompt:InputHoldEnd()
		end
	end
	if clickable then
		root.MouseButton1Down:Connect(function()
			held = true
			prompt:InputHoldBegin()
		end)
		root.MouseButton1Up:Connect(release)
		root.MouseLeave:Connect(release)
	end
	billboard.Destroying:Connect(function()
		release()
		for _, connection in connections do
			connection:Disconnect()
		end
	end)
	-- Last: the size checks above read every UIScale, and this one starts at 0.
	local pop = new("UIScale", { Scale = 0 }, root)
	TweenService:Create(pop, TweenInfo.new(POP_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	billboard.Parent = playerGui
	return billboard
end

-- ===== panels =====
local function openPanel(wrap)
	assert(HUD, "Style: call screen() before openPanel()")
	if openWrap and openWrap ~= wrap then
		openWrap.Visible = false
	end
	wrap.Visible = true
	openWrap = wrap
	HUD.action.Visible = false
	HUD.goals.Visible = false
end

local function closePanel(wrap)
	wrap.Visible = false
	if openWrap == wrap then
		openWrap = nil
		HUD.action.Visible = true
		HUD.goals.Visible = true
	end
end

-- Bare white title (navy outline) straddling the card's top edge from the left corner, its side icon locked to the
-- first glyph (a child of the title, so they move as one). Titles end with "!".
local function title(card, str, iconId)
	local t = text(card, if string.sub(str, -1) == "!" then str else str .. "!", TITLE_SIZE, {
		TextWrapped = false, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5,
		AnchorPoint = Vector2.new(0, 0.75), Position = UDim2.fromOffset(TITLE_X, TITLE_Y),
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, TITLE_SIZE + 6),
	})
	new("UIStroke", { Color = NAVY, Thickness = TITLE_STROKE_PX }, t)
	icon(t, iconId, TITLE_ICON, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0, -TITLE_ICON_GAP, 0.5, 0), ZIndex = 5 })
	return t
end

-- White card panel: hard shadow, navy outline, straddling title + side icon, straddling red X. Starts hidden;
-- openPanel(wrap) shows it. Content-fit: h = HEAD + content height + PAD. opts: icon (required), onClose.
-- Returns content (inside the padding, under the straddle band), wrap.
local function panel(parent, titleText, w, h, opts)
	assert(CANVAS_H, "Style: call screen() before panel()")
	assert(opts and opts.icon, "Style: a panel's title needs its side icon (opts.icon)")
	assert(w >= PANEL_MIN_W and w <= PANEL_MAX_W and h <= PANEL_MAX_H, `Style: panels are {PANEL_MIN_W}-{PANEL_MAX_W} wide and at most {PANEL_MAX_H} tall to fit a phone`)
	local wrap = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(w, h), Visible = false }, parent)
	local scale = new("UIScale", {}, wrap)
	-- Fitted before anything is built in it: the size checks read the fitted scale.
	local p = { wrap = wrap, scale = scale, h = h }
	table.insert(panels, p)
	fitPanel(p)
	local shadow = new("Frame", {
		Name = "Shadow", BackgroundColor3 = BLACK, BackgroundTransparency = SHADOW_ALPHA, BorderSizePixel = 0, ZIndex = 1,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, SHADOW_DROP), Size = UDim2.new(1, SHADOW_GROW, 1, SHADOW_GROW),
	}, wrap)
	round(shadow, CARD_RADIUS)
	local card = new("Frame", { Name = "Card", BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 2, Size = UDim2.fromScale(1, 1) }, wrap)
	round(card, CARD_RADIUS)
	edge(card, NAVY, CARD_EDGE_PX)
	title(card, titleText, opts.icon)
	closeButton(card, opts.onClose or function() closePanel(wrap) end)
	local content = new("Frame", { Name = "Content", BackgroundTransparency = 1, ZIndex = 3, Position = UDim2.fromOffset(PAD, HEAD), Size = UDim2.new(1, -2 * PAD, 1, -HEAD - PAD) }, card)
	return content, wrap
end

-- ===== shop =====
-- Product cell: navy name, art, grey note, green price pill (currency icon left of the amount) at the bottom.
local function itemCard(parent, w, item)
	local iconId, name, desc, price, priceIconId, model = table.unpack(item)
	local card = new("Frame", {}, parent)
	cell(card, CELL_EDGE_PX)
	text(card, name, 28, { TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(10, 12), Size = UDim2.new(1, -20, 0, 34) })
	preview(card, model, iconId, ART_PX, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 52) }, true)
	local note = text(card, desc, 24, { TextColor3 = SUBTLE, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(10, 152), Size = UDim2.new(1, -20, 0, NOTE_H) })
	-- Roblox ignores this on unscaled text; the look-check renderer fits text to its box and would blow a one-line note up.
	new("UITextSizeConstraint", { MaxTextSize = 24 }, note)
	local buy = primaryButton(card, price, math.min(w - 28, PILL_MAX_W), MIN_TAP, priceIconId)
	buy.AnchorPoint, buy.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -14)
	return buy
end

-- A shop: product cells, four to a row filling the card width, scrolling past the first row. Returns wrap and the
-- buy buttons in item order.
local function shopPanel(parent, titleText, headerIconId, items)
	local n = #items
	assert(n >= 1, "Style: a shop panel holds at least one item")
	local perRow = math.min(n, SHOP_ROW)
	local w = math.max(PANEL_MIN_W, 2 * PAD + perRow * CELL_W + (perRow - 1) * CELL_GAP)
	local cellW = math.floor((w - 2 * PAD - (perRow - 1) * CELL_GAP) / perRow)
	local h = if n > SHOP_ROW then PANEL_MAX_H else HEAD + CELL_H + PAD
	local content, wrap = panel(parent, titleText, w, h, { icon = headerIconId })
	local grid = new("ScrollingFrame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 8, ScrollBarImageColor3 = NAVY, ZIndex = 3,
	}, content)
	new("UIGridLayout", { CellSize = UDim2.fromOffset(cellW, CELL_H), CellPadding = UDim2.fromOffset(CELL_GAP, CELL_GAP), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, grid)
	local buys = {}
	for i, item in items do
		buys[i] = itemCard(grid, cellW, item)
		buys[i].Parent.LayoutOrder = i
	end
	return wrap, buys
end

-- ===== END STYLE =====

local player = game:GetService("Players").LocalPlayer
local events = game:GetService("ReplicatedStorage"):WaitForChild("GameEvents")
local Balance = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Balance"))
local NAMES = Balance.Nombres
local tags = game:GetService("CollectionService")
local sounds = game:GetService("SoundService"):WaitForChild("Sfx")
local audio = require(sounds.SfxKit)
local UIS = game:GetService("UserInputService")
-- Puente de selección compartido con la barra de mandos (FieldOrders): este panel
-- avisa de un clic con SelToBar y resalta con lo que llega por SelFromBar.
local selFromBar = playerGui:FindFirstChild("SelFromBar") or new("BindableEvent", { Name = "SelFromBar" }, playerGui)
local selToBar = playerGui:FindFirstChild("SelToBar") or new("BindableEvent", { Name = "SelToBar" }, playerGui)
local councilSel = {}
local function applyCouncilHighlight()
	for i, row in ipairs(rows) do
		local on = councilSel[i] == true
		local st = row.chip:FindFirstChildOfClass("UIStroke")
		if st then st.Color = if on then SWATCH.blue[1] else NAVY; st.Thickness = if on then 5 else 3 end
	end
end
selFromBar.Event:Connect(function(list)
	table.clear(councilSel)
	for _, n in ipairs(list or {}) do councilSel[n] = true end
	applyCouncilHighlight()
end)
-- Un solo panel compacto a la vez: si otro guion abre el suyo, cerramos este.
local panelBridge = playerGui:FindFirstChild("PanelBridge") or new("BindableEvent", { Name = "PanelBridge" }, playerGui)
panelBridge.Event:Connect(function(which)
	if which ~= "Council" and wrap and wrap.Visible then close() end
end)
local gui, root = screen("Civilization", 5)
local toggleEvent = playerGui:FindFirstChild("ToggleCampControls") or new("BindableEvent", { Name = "ToggleCampControls" }, playerGui)
local wrap
local function close()
	if not wrap or not wrap.Visible then return end
	closePanel(wrap)
	local field = playerGui:FindFirstChild("FieldOrders")
	if field then field.Enabled = true end
	toggleEvent:SetAttribute("Open", false)
	audio.play(sounds.ControlScreenClose)
end
local function open()
	if not wrap or wrap.Visible then return end
	local field = playerGui:FindFirstChild("FieldOrders")
	if field and CANVAS_H < PHONE_CANVAS_H then field.Enabled = false end
	openPanel(wrap)
	panelBridge:Fire("Council")
	toggleEvent:SetAttribute("Open", true)
	audio.play(sounds.ControlScreenOpen)
end
local function toggle()
	if wrap and wrap.Visible then close() else open() end
end
local body
body, wrap = panel(root, "¡Civilización!", 1100, 536, {icon=ICONS.House, onClose=close})
wrap.Name = "Council"
toggleEvent:SetAttribute("Open", false)
toggleEvent.Event:Connect(toggle)
game:GetService("UserInputService").InputBegan:Connect(function(input, handled)
	if handled or input.KeyCode ~= Enum.KeyCode.C then return end
	toggle()
end)

local function stageName(stage)
	return NAMES.Etapas[stage or ""] or tostring(stage or "")
end
local function buildingName(kind)
	return NAMES.Edificios[kind or ""] or tostring(kind or "")
end
local function jobName(job)
	return NAMES.Trabajos[job or ""] or tostring(job or "")
end
local function resourceName(k)
	return NAMES.Recursos[k or ""] or tostring(k or "")
end

local pos = UDim2.fromOffset
local function caption(parent, name, x,y,w,h,size)
	return text(parent,"",size,{Name=name,Position=pos(x,y),Size=pos(w,h)})
end
local function action(name,x,y,w,fn)
	local b = stickerButton(body,"grey",w,76)
	b.Name = name
	b.Position = pos(x,y)
	local title = text(b,"",25,{Name="Label",outlined=true,Size=UDim2.fromScale(1,1)})
	b.Activated:Connect(function()
		if b.Active then fn() end
	end)
	return function(value,color,active)
		b.Active = active
		b.UIGradient.Color = GRADIENT[color]
		title.Text = value
	end
end

local totals = {}
for i, pair in ipairs({{"Stage","Flag"},{"Wood","Tree"},{"Stone","Mountain"},{"Food","Apple"},{"People","Team"}}) do
	local x = (i-1)*211
	local tile = new("Frame",{Name=pair[1],Position=pos(x,-35),Size=pos(198,62)},body)
	cell(tile,3)
	icon(tile,ICONS[pair[2]],48,{Position=pos(6,7)})
	totals[pair[1]] = caption(tile,"Value",56,0,136,62,28)
	totals[pair[1]].TextXAlignment = Enum.TextXAlignment.Left
	totals[pair[1]].TextTruncate = Enum.TextTruncate.AtEnd
end

-- Every job, in two rows of five buttons per villager.
local jobs = Balance.OrdenTrabajos
-- What each stage asks for before it can grow into the next one (Balance.Etapas).
local GOALS = Balance.Etapas
local rows = {}
-- The villagers live in a scrolling list so any number of them can be given a
-- job by hand without the panel growing.
local rowArea = new("ScrollingFrame", {
	Name = "Workers", Position = pos(0, 46), Size = pos(684, 246),
	BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollingEnabled = true, ScrollingDirection = Enum.ScrollingDirection.Y,
	ScrollBarThickness = 8, ScrollBarImageColor3 = Color3.fromRGB(42, 43, 49),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, body)
local BUTTON_ROW = 82
local ROW_H = 116
-- Cada aldeano es una tarjeta de información: su carácter (rasgo, habilidad, ánimo,
-- heridas) y su estado. Sin botones de trabajo duplicados: esas órdenes ya están en la
-- barra de mandos unificada. Clic en la tarjeta = seleccionar ese aldeano.
local function buildRows(count)
	for _, row in ipairs(rows) do
		row.chip:Destroy()
	end
	table.clear(rows)
	for i = 1, count do
		local y = (i - 1) * ROW_H
		local chip = new("Frame", {Name = "Worker" .. i, Position = pos(0, y), Size = pos(660, ROW_H - 8)}, rowArea)
		cell(chip, 3)
		local nameLabel = text(chip, "Aldeano " .. i, 24, {Name = "Name", TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Position = pos(8, 6), Size = pos(320, 28)})
		local job = text(chip, "", 22, {Name = "Job", TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = SUBTLE, Position = pos(8, 38), Size = pos(320, 24)})
		local trait = text(chip, "", 20, {Name = "Trait", TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Position = pos(8, 68), Size = pos(320, 22)})
		local ability = text(chip, "", 20, {Name = "Ability", TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = SUBTLE, Position = pos(8, 94), Size = pos(320, 22)})
		-- Ánimo (mood): barra a la derecha.
		local moodTrack = new("Frame", {Name = "MoodTrack", BackgroundColor3 = TRACK, BorderSizePixel = 0, Position = pos(346, 10), Size = pos(180, 18)}, chip)
		roundShare(moodTrack, 1)
		edge(moodTrack, NAVY, CELL_EDGE_PX)
		local moodFill = new("Frame", {Name = "MoodFill", BackgroundColor3 = WHITE, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromScale(1, 1)}, moodTrack)
		roundShare(moodFill, 1)
		new("UIGradient", {Rotation = -90, Color = GRADIENT.blue}, moodFill)
		edge(moodFill, NAVY, CELL_EDGE_PX)
		local mood = text(chip, "", 18, {Name = "Mood", TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Position = pos(346, 32), Size = pos(180, 20)})
		local wounds = text(chip, "", 20, {Name = "Wounds", TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Position = pos(344, 58), Size = pos(300, 22)})
		local health = text(chip, "", 22, {Name = "Health", TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Position = pos(540, 6), Size = pos(120, 24)})
		local status = text(chip, "", 22, {Name = "Status", TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = SWATCH.red[1], Position = pos(540, 36), Size = pos(120, 24)})
		local row = {chip = chip, name = nameLabel, job = job, trait = trait, ability = ability, mood = mood, moodFill = moodFill, wounds = wounds, health = health, status = status}
		rows[i] = row
		-- Clic (o toque) en la tarjeta: selecciona este aldeano en la barra de mandos.
		chip.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				local shift = UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.RightShift)
				selToBar:Fire(i, shift)
			end
		end)
	end
end
-- (sin sites/manual: esas órdenes están en la barra de mandos unificada de FieldOrders)
local placement = new("Frame",{Name="Placement",Visible=false,AnchorPoint=Vector2.new(.5,0),
	Position=UDim2.new(.5,0,0,128),Size=pos(780,86)},root)
cell(placement,3)
local cue = text(placement,"",24,{Name="Hint",TextWrapped=false,TextTruncate=Enum.TextTruncate.AtEnd,Size=pos(450,86),Position=pos(8,0)})
local function placementButton(name, x, colorName, title, fn)
	local b = stickerButton(placement, colorName, 140, 76)
	b.Name = name
	b.Position = pos(x, 5)
	local titleText = text(b, "", 24, {Name="Label", outlined=true, TextWrapped=false, Size=UDim2.fromScale(1,1)})
	titleText.Text = title
	b.Activated:Connect(function()
		if b.Active then fn() end
	end)
end
placementButton("Rotate",470,"blue","Girar",function()
	local rotate = playerGui:FindFirstChild("BuildRotate")
	if rotate then
		rotate:Fire()
	end
end)
placementButton("Cancel",624,"red","Cancelar",function()
	audio.play(sounds.PlacementCancelled)
	events:WaitForChild("BuildToggle"):FireServer()
end)
local REASONS = {
	blocked = "El espacio está ocupado",
	busy = "Ya se está construyendo o está bloqueado",
	far = "Demasiado lejos",
	limit = "Límite alcanzado",
	price = "Faltan recursos",
	outside = "Fuera del terreno",
	unknown = "No se puede colocar aquí",
	mode = "Activa el modo construcción",
}
local touchMode = game:GetService("UserInputService").TouchEnabled
local function showPlacement()
	placement.Visible = player:GetAttribute("Building")==true
	local kind = player:GetAttribute("BuildChoice") or ""
	local status
	if player:GetAttribute("BuildAllowed") then
		status = if touchMode then "Toca dos veces para colocar" else "Clic para colocar  •  U girar"
	else
		status = REASONS[player:GetAttribute("BuildReason") or ""] or "Busca terreno libre"
	end
	cue.Text = buildingName(kind).."   •   "..status
end
for _,key in {"Building","BuildChoice","BuildAllowed","BuildReason"} do
	player:GetAttributeChangedSignal(key):Connect(showPlacement)
end
game:GetService("UserInputService").InputBegan:Connect(function(input,processed)
	if not processed and input.KeyCode==Enum.KeyCode.Y and placement.Visible then
		audio.play(sounds.PlacementCancelled)
	end
end)
for _,k in ipairs(Balance.OrdenEdificios) do
	player:GetAttributeChangedSignal(k.."Spot"):Connect(function()
		local spot = player:GetAttribute(k.."Spot")
		if spot then
			audio.play(sounds.BuildingPlaced,spot)
		end
	end)
end
-- (las órdenes de construcción y avanzar se dieron en la barra de mandos unificada)
local track, progress = bar(body,670,36,24)
track.Name = "Progress"
track.Position = pos(4,302)
local needs = caption(body,"Needs",0,344,687,36,24)
needs.TextTruncate = Enum.TextTruncate.AtEnd
needs.TextWrapped = false
local help = caption(body,"Construction",0,384,687,40,24)
help.TextTruncate = Enum.TextTruncate.AtEnd
help.TextWrapped = false

local function refresh()
	local a = player:GetAttributes()
	if not (a.Stage and a.PopulationLimit and a.Population and a.Wood and a.Stone and a.Food) then return end
	a.Houses, a.Farms = a.Houses or 0, a.Farms or 0 -- missing on the first frames: never compare nil
	local cap = tonumber(a.Capacity) or 0
	totals.Stage.Text = stageName(a.Stage)
	totals.People.Text = a.Population.." / "..a.PopulationLimit
	for _,k in ipairs({"Wood","Stone","Food"}) do
		totals[k].Text = tostring(a[k]) .. (if cap > 0 then "/" .. cap else "")
	end
	-- One row per villager: su carácter (rasgo, habilidad, ánimo, heridas) y su estado.
	local count = math.clamp(tonumber(a.Population) or 0, 0, Balance.Poblacion.MaxFilasPanel)
	if #rows ~= count then buildRows(count) end
	for i,row in ipairs(rows) do
		local current = a["Worker"..i.."Job"] or "Idle"
		row.name.Text = a["Worker"..i.."Name"] or ("Aldeano " .. i)
		row.job.Text = "Trabajo: " .. jobName(current)
		row.trait.Text = "Rasgo: " .. (a["Worker"..i.."Trait"] or "—")
		row.ability.Text = "Habilidad: " .. (a["Worker"..i.."Ability"] or "—")
		local hp = tonumber(a["Worker"..i.."Health"]) or 100
		row.health.Text = "Salud " .. hp
		row.health.TextColor3 = if hp < 35 then SWATCH.red[1] elseif hp < 70 then SUBTLE else NAVY
		local mood = math.clamp(tonumber(a["Worker"..i.."Mood"]) or 50, 0, 100)
		row.mood.Text = "Ánimo " .. mood
		row.moodFill.Size = UDim2.fromScale(mood / 100, 1)
		row.moodFill.UIGradient.Color = GRADIENT[if mood < 35 then "red" elseif mood < 70 then "gold" else "green"]
		local wounds = tonumber(a["Worker"..i.."Wounds"]) or 0
		row.wounds.Text = if wounds > 0 then "Heridas: " .. wounds else ""
		row.wounds.TextColor3 = if wounds > 0 then SWATCH.red[1] else NAVY
		row.status.Text = a["Worker"..i.."Status"] or ""
	end
	applyCouncilHighlight()
	local chapter = GOALS[a.Stage]
	local missing, queued = {},0
	for _,k in ipairs(Balance.OrdenEdificios) do
		if a[k]=="Ordered" then queued+=1 end
	end
	local cost = Balance.Edificios.House.costo
	help.Text = if a.Food==0 then "¡Sin comida! Asigna Comida o construye una Granja."
		elseif queued>0 then "Asigna Obra para llevar los materiales a la construcción."
		elseif not chapter then "¡Tu aldea es una Capital! Sigue creciendo y sobrevive."
		elseif (a.Wood or 0)<cost.Wood or (a.Stone or 0)<cost.Stone then "Junta " .. Balance.textoCosto(cost) .. " y encarga un edificio."
		else "Coloca un edificio y asigna Obra."
	local total, met = 0, 0
	if chapter then
		for _,k in ipairs(Balance.OrdenRequisitos) do
			local target = chapter[k]
			if target then
				total += 1
				local have = tonumber(a[k]) or 0
				if have >= target then
					met += 1
				else
					table.insert(missing,(target-have).." "..(NAMES.Requisitos[k] or k))
				end
			end
		end
	end
	local done = chapter==nil
	if done then total, met = 1, 1 end
	progress(met/math.max(1,total),if met==total then "green" else "blue",stageName(a.Stage).."  •  "..met.." / "..total)
	needs.Text = if done then "¡Has fundado una Capital! Récord: " .. (a.RecordPopulation or 0) .. " habitantes."
		elseif met==total then "¡Todo listo para avanzar!" else "Falta: "..table.concat(missing,", ")
end
player.AttributeChanged:Connect(refresh)
refresh()

local feedback = workspace:FindFirstChild("Feedback") or new("Folder",{Name="Feedback"},workspace)
local function pulse(k)
	local tile = totals[k].Parent
	tile.BackgroundColor3 = SWATCH.gold[1]
	TweenService:Create(tile,TweenInfo.new(.65,Enum.EasingStyle.Quad,Enum.EasingDirection.Out,0,false,.2),{BackgroundColor3=CELL}):Play()
end
for _,key in ipairs({"Wood","Stone","Food"}) do
	local previous = player:GetAttribute(key)
	player:GetAttributeChangedSignal(key):Connect(function()
		local current = player:GetAttribute(key)
		if previous and current and current>previous then pulse(key) end
		previous = current
	end)
end
HUD.toasts.ZIndex = 20
HUD.toasts.Position = UDim2.new(.5,0,1,-24)
local function notice(name,message,image)
	local item = toast(HUD.toasts,image,message)
	item.Name = name
	task.delay(2.4,function() item:Destroy() end)
end
events.ResourceGathered.OnClientEvent:Connect(function(owner)
	if owner~=player then return end
	audio.play(sounds.ResourceDelivered)
	feedback:SetAttribute("LastMoment","ResourceDelivered")
end)
local BUILDING_ICONS = {Farm = ICONS.Apple, House = ICONS.House, Well = ICONS.Water, Warehouse = ICONS.Chest,
	Wall = ICONS.Shield, Watchtower = ICONS.Eye, Healer = ICONS.Bandage, Forge = ICONS.Hammer, Mine = ICONS.Pickaxe, Tavern = ICONS.Star}
events.BuildingComplete.OnClientEvent:Connect(function(owner,point,kind)
	if owner~=player then return end
	notice(tostring(kind),"¡Construcción terminada: "..buildingName(kind).."!",BUILDING_ICONS[kind] or ICONS.House)
	audio.play(sounds.BuildingComplete,point)
	feedback:SetAttribute("LastMoment","ConstructionComplete")
end)
local celebrated = {}
events.VillageAdvance.OnClientEvent:Connect(function(owner,_,stage)
	stage = stage or "Village"
	if owner~=player or celebrated[stage] then return end
	celebrated[stage] = true
	pulse("Stage")
	notice(stage,"¡Ahora eres "..(if stage=="Village" then "una " elseif stage=="City" or stage=="Capital" then "una " else "un ")..stageName(stage).."!",ICONS.Flag)
	audio.play(sounds.VillageReached)
	feedback:SetAttribute("LastMoment","VillageReached")
end)
-- A restart begins the chapters again.
player:GetAttributeChangedSignal("GameOver"):Connect(function()
	if player:GetAttribute("GameOver") == false then table.clear(celebrated) end
end)

local folder = new("Folder",{Name="WorkCards"},playerGui)
local meters = new("Folder",{Name="WorkProgress"},playerGui)
local function meter(part,name,height,width,thickness,color)
	local gui = new("BillboardGui",{Name=name,Adornee=part,Enabled=false,
		AlwaysOnTop=false,StudsOffset=Vector3.new(0,height,0),MaxDistance=95,
		Size=UDim2.fromScale(width,thickness)},meters)
	local track,paint = bar(gui,160,24,24)
	track.Name="Track"
	track.Size=UDim2.fromScale(1,1)
	local function render(amount)
		paint(amount,color,"")
		track.Fill.Size=UDim2.fromScale(amount,FILL_H)
		track:SetAttribute("Percent",math.round(amount*100))
	end
	render(0)
	return gui,render
end
local gather={Wood=true,Food=true,Stone=true,Water=true,Iron=true,Heal=true,Smith=true}
local function markWorker(worker)
	if not worker:IsDescendantOf(workspace) then return end
	local head = worker:WaitForChild("Head",5)
	if not head or folder:FindFirstChild(worker.Name) then return end
	local card = new("BillboardGui",{Name=worker.Name,Adornee=head,Enabled=false,
		AlwaysOnTop=false,StudsOffset=Vector3.new(0,2.5,0),MaxDistance=130,
		Size=UDim2.fromScale(3.4,1.15)},folder)
	local chip = new("Frame",{Name="Chip",Size=UDim2.fromScale(1,1)},card)
	sticker(chip,"green")
	local shade = chip:FindFirstChildOfClass("UIGradient")
	local label = text(chip,"",24,{Name="Job",TextScaled=true,TextWrapped=false,
		Size=UDim2.fromScale(.9,.84),Position=UDim2.fromScale(.05,.08)})
	local gauge,render=meter(head,worker.Name,3.65,3.4,.52,"gold")
	local previous=0
	local function update()
		local job = worker:GetAttribute("Job") or "Idle"
		local amount=worker:GetAttribute("GatherProgress") or 0
		local status = worker:GetAttribute("Status") or ""
		local a = player:GetAttributes()
		local depleted = gather[job]==true and (a[job.."Empty"]==true or (job=="Food" and (a.Food or 0)==0))
		gauge.Enabled=gather[job]==true and not depleted and amount>0
		render(if depleted then 0 else amount)
		if gauge.Enabled and previous<.6 and amount>=.6 then
			audio.play(sounds.VillagerProgressFill)
		end
		previous=amount
		label.Text = if status ~= "" then status else jobName(job)
		if shade then shade.Color = GRADIENT[if status ~= "" then "red" else "green"] end
		card.Enabled = job~="Idle" or status ~= ""
	end
	worker:GetAttributeChangedSignal("Job"):Connect(update)
	worker:GetAttributeChangedSignal("GatherProgress"):Connect(update)
	worker:GetAttributeChangedSignal("Status"):Connect(update)
	update()
end
tags:GetInstanceAddedSignal("Worker"):Connect(markWorker)
tags:GetInstanceRemovedSignal("Worker"):Connect(function(worker)
	local card = folder:FindFirstChild(worker.Name)
	local gauge=meters:FindFirstChild(worker.Name)
	if gauge then gauge:Destroy() end
	if card then card:Destroy() end
end)
for _,worker in tags:GetTagged("Worker") do task.spawn(markWorker,worker) end
local cards = {}
local notices = new("Folder",{Name="DepletedSpots"},playerGui)
local function depletionNotice(part)
	local kind = part.Name
	-- The marker follows the last harvested node even after its model disappears.
	local anchor = part.Parent
	local board = new("BillboardGui",{
		Name=kind, Adornee=anchor, Enabled=false, AlwaysOnTop=false,
		Size=UDim2.fromScale(19,4.6), StudsOffsetWorldSpace=Vector3.new(0,10,0),
	},notices)
	local chip = new("Frame",{Name="Chip",Size=UDim2.fromScale(1,1)},board)
	sticker(chip,"red")
	local label = text(chip,resourceName(kind).." agotada: vuelve a crecer",26,{Name="Value",TextScaled=true,
		TextWrapped=false,Size=UDim2.fromScale(.92,.82),Position=UDim2.fromScale(.04,.09)})
	local outline = chip:FindFirstChildOfClass("UIStroke")
	local empty, opacity = false, 0
	return board,function(a)
		local garden = kind=="Food" and anchor:FindFirstChild("Garden")
		local target = garden or anchor
		board.Adornee = target
		local depleted = a[kind.."Empty"]==true or (kind=="Food" and (a.Food or 0)==0)
		if depleted and not empty then audio.play(sounds.DepletedSpotNotice) end
		empty = depleted
		local camera = workspace.CurrentCamera
		local radius = math.clamp((camera:GetAttribute("ZoomDistance") or 60)*.6,24,68)
		local near = ((camera.Focus.Position-target.Position)*Vector3.new(1,0,1)).Magnitude<=radius
		opacity = math.clamp(opacity + (if near and empty then .5 else -.5),0,1)
		board.Enabled = opacity>0
		chip.BackgroundTransparency = 1-opacity
		label.TextTransparency = 1-opacity
		if outline then outline.Transparency = 1-opacity end
	end
end
local function attach(part)
	if cards[part] or not part:IsDescendantOf(workspace) then return end
	local node = part:HasTag("ResourceSpot")
	local card = new("BillboardGui",{Name=part.Name,Adornee=part,Enabled=false,AlwaysOnTop=false,
		StudsOffset=Vector3.new(0,part.Size.Y/2+1.6,0),
		MaxDistance=260,Size=UDim2.fromScale(if node then 6 else 12,1.65)},folder)
	local chip = new("Frame",{Name="Chip",Size=UDim2.fromScale(1,1)},card)
	sticker(chip,if node then "blue" else "gold")
	local value = text(chip,"",24,{Name="Value",TextScaled=true,TextWrapped=false,
		Size=UDim2.fromScale(.92,.86),Position=UDim2.fromScale(.04,.07)})
	cards[part]={gui=card,value=value,node=node}
	if node then
		cards[part].notice,cards[part].updateNotice = depletionNotice(part)
	end
	if not node then
		local gauge,render=meter(part,part.Name,part.Size.Y/2+3.2,10,.82,"green")
		local function refreshGauge()
			render(if player:GetAttribute(part.Name)=="Ordered" then 0 else part:GetAttribute("Delivery") or 0)
		end
		gauge.Enabled=true
		part:GetAttributeChangedSignal("Delivery"):Connect(refreshGauge)
		refreshGauge()
		cards[part].gauge=gauge
		cards[part].refresh=refreshGauge
	end
end
for _,tag in ipairs({"ResourceSpot","ConstructionSite"}) do
	tags:GetInstanceAddedSignal(tag):Connect(attach)
	tags:GetInstanceRemovedSignal(tag):Connect(function(part)
		if cards[part] then
			if cards[part].notice then cards[part].notice:Destroy() end
			if cards[part].gauge then cards[part].gauge:Destroy() end
			cards[part].gui:Destroy()
			cards[part]=nil
		end
	end)
	for _,part in tags:GetTagged(tag) do attach(part) end
end
for _,kind in ipairs(Balance.OrdenEdificios) do
	tags:GetInstanceAddedSignal(kind):Connect(function(part)
		if not part:IsDescendantOf(workspace) or not part:IsA("BasePart") then return end
		local gauge,render=meter(part,kind,part.Size.Y/2+2,10,.82,"green")
		render(1)
		gauge.Enabled=true
		task.delay(.85,function() gauge:Destroy() end)
	end)
end
while gui.Parent do
	local a = player:GetAttributes()
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	-- The sky camera has no body, so "near" is measured from where the camera
	-- looks (wider when zoomed out), and from the character only if there is one.
	local camera = workspace.CurrentCamera
	local look = camera and camera.Focus.Position
	local radius = math.clamp(((camera and camera:GetAttribute("ZoomDistance")) or 60)*.8,30,120)
	local population = tonumber(a.Population) or 3
	for part,data in pairs(cards) do
		local k = part.Name
		local active = false
		if data.node then
			data.updateNotice(a)
			local workers = {}
			for i=1,population do
				if a["Worker"..i.."Job"]==k then table.insert(workers,"#"..i) end
			end
			active = #workers>0 and (part:GetAttribute("Remaining") or 0)>0
			data.value.Text = resourceName(k).."  "..table.concat(workers," ")
		else
			active = a[k]=="Ordered" or a[k]=="Delivering"
			data.refresh()
			local cost = Balance.Edificios[k] and Balance.Edificios[k].costo
			data.value.Text = buildingName(k)..(if a[k]=="Delivering" then " • En camino" elseif cost then " • "..Balance.textoCosto(cost) else "")
		end
		local near = look~=nil and ((part.Position-look)*Vector3.new(1,0,1)).Magnitude<=radius
		if hrp and (hrp.Position-part.Position).Magnitude<=40 then near = true end
		data.gui.Enabled = active and near
	end
	task.wait(.15)
end
