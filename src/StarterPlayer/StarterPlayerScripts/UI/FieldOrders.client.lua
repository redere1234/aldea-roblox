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
local function cell(obj, edgePx)
	obj.BackgroundColor3 = CELL
	obj.BorderSizePixel = 0
	round(obj, CELL_RADIUS)
	edge(obj, NAVY, edgePx)
end

local ICONS = {
	House = "101953044632807", Team = "135436588486118", Apple = "120786616810420",
	Flag = "107191050740879", Tree = "73721761984177", Mountain = "110103389544495",
}

local function icon(parent, assetId, px, props)
	assert(string.match(assetId, "^%d+$"), `Style: icon wants an asset id from ICONS, got "{assetId}"`)
	local image = new("ImageLabel", { BackgroundTransparency = 1, Image = "rbxassetid://" .. assetId, ScaleType = Enum.ScaleType.Fit, Size = UDim2.fromOffset(px, px) }, parent)
	for key, value in props or {} do
		image[key] = value
	end
	return image
end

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

local function sticker(obj, colorName)
	obj.BackgroundColor3 = WHITE
	obj.BorderSizePixel = 0
	roundShare(obj, STICKER_CORNER)
	new("UIGradient", { Color = assert(GRADIENT[colorName], `Style: no sticker colour {colorName}`), Rotation = -90 }, obj)
	edge(obj, NAVY, BUTTON_EDGE_PX)
end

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

local function stickerButton(parent, colorName, w, h)
	local b = tapTarget(parent, w, h)
	sticker(b, colorName)
	pressable(b)
	return b
end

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

-- ===== screen: scaled root, zone frames, live relayout =====
local live = nil -- { root, scale, currency, menu, action, actionList }
local panels = {} -- { wrap, scale, h }
local openWrap = nil

local function viewHeight()
	local camera = workspace.CurrentCamera
	return if camera then camera.ViewportSize.Y else 0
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
	local viewportChanged = nil
	local function followCamera()
		if viewportChanged then
			viewportChanged:Disconnect()
			viewportChanged = nil
		end
		local camera = workspace.CurrentCamera
		if camera then
			viewportChanged = camera:GetPropertyChangedSignal("ViewportSize"):Connect(relayout)
		end
	end
	followCamera()
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		followCamera()
		if viewHeight() > 1 then
			relayout()
		end
	end)
	return gui, root, HUD
end

local p = game:GetService("Players").LocalPlayer
local e = game:GetService("ReplicatedStorage"):WaitForChild("GameEvents")
local Balance = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Balance"))
local NAMES = Balance.Nombres
local function stageName(stage)
	return NAMES.Etapas[stage or ""] or tostring(stage or "")
end
local _, root = screen("FieldOrders", 1)
local toggleEvent = playerGui:FindFirstChild("ToggleCampControls") or new("BindableEvent", { Name = "ToggleCampControls" }, playerGui)
-- ===== Selección de aldeanos (puede ser múltiple) =====
-- El barra de mandos y el panel Aldeanos comparten esta selección por dos
-- BindableEvents: SelToBar (el panel avisa de un clic) y SelFromBar (este bar
-- republica la selección para que el panel la resalte).
local selection, primary = {[1] = true}, 1
local function selHas(i) return selection[i] == true end
local function selSet(i, v) selection[i] = if v then true else nil; if v then primary = i end end
local function selOnly(i) table.clear(selection); selSet(i, true) end
local function selRange(a, b) for n = math.min(a, b), math.max(a, b) do selSet(n, true) end end
local function selToggle(i) selSet(i, not selHas(i)) end
local selFromBar = playerGui:FindFirstChild("SelFromBar") or new("BindableEvent", { Name = "SelFromBar" }, playerGui)
local selToBar = playerGui:FindFirstChild("SelToBar") or new("BindableEvent", { Name = "SelToBar" }, playerGui)
local function broadcastSel()
	local list = {}
	for n in pairs(selection) do table.insert(list, n) end
	table.sort(list)
	selFromBar:Fire(list, primary)
end
selToBar.Event:Connect(function(i, shift)
	if shift then selToggle(i) else selOnly(i) end
	broadcastSel()
end)
local keys = { One = 1, Two = 2, Three = 3, Four = 4, Five = 5, Six = 6, Seven = 7, Eight = 8, Nine = 9 }
local jobs = { Z = "Wood", X = "Stone", V = "Food", B = "Build", R = "Idle" }
-- What each stage asks for before it can grow into the next one.
local GOALS = Balance.Etapas

local BAR_W, BAR_H = 1152, 104
local shadow = new("Frame", {
	Name = "OrdersShadow", BackgroundColor3 = BLACK, BackgroundTransparency = SHADOW_ALPHA, BorderSizePixel = 0, ZIndex = 1,
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14 + SHADOW_DROP),
	Size = UDim2.fromOffset(BAR_W + SHADOW_GROW, BAR_H + SHADOW_GROW),
}, root)
round(shadow, CARD_RADIUS)

local dock = new("Frame", {
	Name = "Orders", BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 2,
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(BAR_W, BAR_H),
}, root)
round(dock, CARD_RADIUS)
edge(dock, NAVY, BUTTON_EDGE_PX)

local chips = {}
local function statChip(name, iconId, x, w)
	local chip = new("Frame", { Name = name, Position = UDim2.fromOffset(x, 8), Size = UDim2.fromOffset(w, 44) }, dock)
	cell(chip, CELL_EDGE_PX)
	icon(chip, iconId, 32, { Position = UDim2.fromOffset(6, 6) })
	local val = text(chip, "0", 26, {
		Name = "Value", TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(42, 0), Size = UDim2.fromOffset(w - 48, 44),
	})
	chips[name] = { frame = chip, value = val }
end
statChip("Wood", ICONS.Tree, 12, 114)
statChip("Stone", ICONS.Mountain, 134, 114)
statChip("Food", ICONS.Apple, 256, 114)
statChip("People", ICONS.Team, 378, 126)

icon(dock, ICONS.Flag, 34, { Name = "StageIcon", Position = UDim2.fromOffset(514, 13) })
local progTrack, setProgress = bar(dock, 378, 36, 24)
progTrack.Name = "Progress"
progTrack.Position = UDim2.fromOffset(556, 12)

local team = text(dock, "", 24, {
	Name = "Team", TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(14, 58), Size = UDim2.fromOffset(492, 38),
})
local goal = text(dock, "", 24, {
	Name = "Goal", TextColor3 = SUBTLE, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(514, 58), Size = UDim2.fromOffset(424, 38),
})

local controlsBtn = stickerButton(dock, "blue", 194, 76)
controlsBtn.Name = "Controls"
controlsBtn.Position = UDim2.fromOffset(946, 14)
local controlsLabel = label(controlsBtn, "Campamento [C]", 24, ICONS.House, 34)
controlsBtn.Activated:Connect(function()
	toggleEvent:Fire()
end)

local function syncButton()
	local isOpen = toggleEvent:GetAttribute("Open") == true
	local canAdv = p:GetAttribute("CanAdvance") == true
	local color = if isOpen then "red" elseif canAdv then "green" else "blue"
	controlsBtn.UIGradient.Color = GRADIENT[color]
	controlsLabel.Text = if isOpen then "Cerrar [C]" else stageName(p:GetAttribute("Stage") or "Camp") .. " [C]"
end
toggleEvent:GetAttributeChangedSignal("Open"):Connect(syncButton)

local UIS = game:GetService("UserInputService")
-- ===== Barra de mandos unificada =====
-- Arriba: franja de aldeanos (selección múltiple). Abajo: las órdenes, que actúan
-- sobre toda la selección. C abre el consejo, M el menú de construcción, Y cancela.
local quick = new("Frame", {
	Name = "QuickOrders", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1,1),
	Position = UDim2.new(1,-22,1,-22), Size = UDim2.fromOffset(520,196),
}, root)
local building = false
local function command(name, title, x, y, w, color, callback)
	local button = stickerButton(quick, color, w, 64)
	button.Name = name
	button.Position = UDim2.fromOffset(x,y)
	text(button,title,22,{Name="Caption",outlined=true,Size=UDim2.fromScale(1,1)})
	button.Activated:Connect(callback)
	return button
end

-- Franja de aldeanos: clic = uno; Shift+clic = alternar; arrastrar = rango.
local selChips, barralCount, dragging, dragStart = {}, 0, false, nil
local function refreshBarral()
	for i, chip in ipairs(selChips) do
		local seld = selHas(i)
		chip.UIGradient.Color = GRADIENT[if seld then "blue" else "grey"]
		local n = chip:FindFirstChild("N")
		if n then n.Text = (if seld then "▶" else "") .. i end
	end
end
local function buildBarral(count)
	for _, chip in ipairs(selChips) do chip:Destroy() end
	table.clear(selChips)
	local strip = new("Frame", { Name = "Barral", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -4, 0, 0), Size = UDim2.fromOffset(512, 44) }, quick)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, strip)
	for i = 1, count do
		local chip = stickerButton(strip, "grey", 50, 40)
		chip.Name = "Chip" .. i
		text(chip, tostring(i), 24, { Name = "N", outlined = true, TextWrapped = false, Size = UDim2.fromScale(1, 1) })
		chip.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				local shift = UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.RightShift)
				dragging, dragStart = true, i
				if shift then selToggle(i) else selOnly(i) end
				broadcastSel()
			end
		end)
		chip.MouseEnter:Connect(function()
			if dragging and dragStart then selRange(dragStart, i); broadcastSel() end
		end)
		selChips[i] = chip
	end
end
UIS.InputEnded:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		dragging, dragStart = false, nil
		broadcastSel()
	end
end)

local refresh
local mode = command("Mode","",4,120,512,"gold",function()
	building = not building
	refresh()
end)
local work, sites = {}, {}
for i, job in {"Wood","Stone","Food","Build","Idle"} do
	work[job] = command(job,NAMES.TrabajosCortos[job] or job,4+(i-1)*102,48,96,"grey",function()
		for n in pairs(selection) do e.AssignWorker:FireServer(n, job) end
	end)
end
for i, kind in {"House","Farm"} do
	sites[kind] = command(kind,NAMES.Edificios[kind] or kind,4+(i-1)*256,48,248,"green",function()
		if p:GetAttribute("Building") == true and p:GetAttribute("BuildChoice") == kind then
			e:WaitForChild("BuildToggle"):FireServer()
		else
			e:WaitForChild("BuildChoose"):FireServer(kind)
			e:WaitForChild("BuildToggle"):FireServer(true)
		end
	end)
end
local advance = command("Advance","Avanzar",4,120,168,"grey",function()
	if p:GetAttribute("CanAdvance") then e.AdvanceVillage:FireServer() end
end)
local buildMenu = command("BuildMenu","Construir [M]",176,120,168,"gold",function()
	local m = playerGui:FindFirstChild("ToggleBuildMenu")
	if m then m:Fire() end
end)
local cancel = command("Cancel","Cancelar [Y]",348,120,168,"red",function()
	e:WaitForChild("BuildToggle"):FireServer()
end)
local function showQuick()
	quick.Visible = toggleEvent:GetAttribute("Open") ~= true
end
toggleEvent:GetAttributeChangedSignal("Open"):Connect(showQuick)
toggleEvent:GetAttributeChangedSignal("Open"):Connect(showQuick)
showQuick()

refresh = function()
	local a = p:GetAttributes()
	if not (a.Stage and a.Population and a.PopulationLimit and a.Wood and a.Stone and a.Food and a.Houses and a.Farms) then return end
	local total = math.clamp(tonumber(a.Population) or 3, 1, 9)
	if primary > total then primary = total end
	for n in pairs(selection) do if n > total then selection[n] = nil end end
	if next(selection) == nil then selOnly(math.min(primary, total)) end
	if barralCount ~= total then
		barralCount = total
		buildBarral(total)
	end
	mode.Caption.Text = if building then "Trabajos" else "Edificios"
	for job, button in work do
		button.Visible = not building
		local active = false
		for n in pairs(selection) do if a["Worker" .. n .. "Job"] == job then active = true end end
		button.UIGradient.Color = GRADIENT[if active then "green" else "grey"]
	end
	for kind, button in sites do
		button.Visible = building
		local empty = a[kind] == "Empty"
		local placing = a.Building == true and a.BuildChoice == kind
		button.Active = empty
		button.Caption.Text = if placing then "Cancelar" else (NAMES.Edificios[kind] or kind)
		button.UIGradient.Color = GRADIENT[if placing then "green" elseif empty then "blue" else "grey"]
	end
	advance.Visible = building
	advance.Active = a.CanAdvance == true
	advance.UIGradient.Color = GRADIENT[if advance.Active then "green" else "grey"]
	buildMenu.Visible = building
	cancel.Visible = building and a.Building == true
	chips.Wood.value.Text = tostring(a.Wood)
	chips.Stone.value.Text = tostring(a.Stone)
	chips.Food.value.Text = tostring(a.Food)
	chips.People.value.Text = a.Population .. "/" .. a.PopulationLimit
	local names = {}
	local SHORT = NAMES.TrabajosLetra
	for i = 1, total do
		names[i] = (if selHas(i) then "▶" else "") .. i .. ":" .. (SHORT[a["Worker" .. i .. "Job"] or "Idle"] or "-")
	end
	team.Text = "Aldeanos  " .. table.concat(names, "  ")
	local chapter = GOALS[a.Stage]
	local done = chapter == nil
	local met, needed = 0, 0
	local firstMissing = nil
	if chapter then
		for _, k in ipairs(Balance.OrdenRequisitos) do
			local target = chapter[k]
			if target then
				needed += 1
				local have = tonumber(a[k]) or 0
				if have >= target then
					met += 1
				elseif not firstMissing then
					firstMissing = (target - have) .. " " .. (NAMES.Requisitos[k] or k)
				end
			end
		end
	end
	if done then met, needed = 1, 1 end
	setProgress(met / math.max(1, needed), if done or a.CanAdvance then "green" else "blue",
		if done then "Capital • ¡completa!" elseif a.CanAdvance then "¡Listo! Avanzar (G)" else stageName(a.Stage) .. " • " .. met .. "/" .. needed)
	goal.Text = if a.GameOver then "La aldea ha caído • pulsa Reiniciar"
		elseif a.Food == 0 then "Sin comida • manda a alguien a Comida (V)"
		elseif done then "¡Capital fundada! Sobrevive y crece"
		elseif a.CanAdvance then "¡Pulsa G para avanzar a " .. stageName(chapter.stage) .. "!"
		elseif a.House == "Ordered" or a.House == "Delivering" or a.Farm == "Ordered" or a.Farm == "Delivering" then "Obra en marcha • asigna Obra (B)"
		else "Falta: " .. (firstMissing or "")
	syncButton()
	refreshBarral()
end
p.AttributeChanged:Connect(refresh)
refresh()
broadcastSel()

for _, key in { "Wood", "Stone", "Food" } do
	local prev = p:GetAttribute(key)
	p:GetAttributeChangedSignal(key):Connect(function()
		local cur = p:GetAttribute(key)
		if prev and cur and cur > prev then
			local f = chips[key].frame
			f.BackgroundColor3 = SWATCH.gold[1]
			TweenService:Create(f, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.2), { BackgroundColor3 = CELL }):Play()
		end
		prev = cur
	end)
end

game:GetService("UserInputService").InputBegan:Connect(function(input, processed)
	if processed then return end
	local k = input.KeyCode.Name
	if keys[k] then
		selOnly(keys[k])
		local total = math.clamp(tonumber(p:GetAttribute("Population")) or 3, 1, 9)
		if primary > total then primary = total end
		broadcastSel()
		refresh()
	elseif jobs[k] then
		for n in pairs(selection) do e.AssignWorker:FireServer(n, jobs[k]) end
	elseif k == "H" or k == "F" then
		local kind = if k == "H" then "House" else "Farm"
		if p:GetAttribute("Building") == true and p:GetAttribute("BuildChoice") == kind then
			e:WaitForChild("BuildToggle"):FireServer()
		else
			e:WaitForChild("BuildChoose"):FireServer(kind)
			e:WaitForChild("BuildToggle"):FireServer(true)
		end
	elseif k == "G" and p:GetAttribute("CanAdvance") then e.AdvanceVillage:FireServer() end
end)
