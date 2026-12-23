local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PLAIN = {
	font = Enum.Font.GothamBold,
	panel = Color3.fromRGB(24, 26, 32),
	panelTransparency = 0.15,
	text = Color3.fromRGB(240, 240, 245),
	muted = Color3.fromRGB(165, 170, 182),
	stroke = Color3.fromRGB(0, 0, 0),
	strokeThickness = 0,
	edge = Color3.fromRGB(255, 255, 255),
	edgeTransparency = 0.85,
	accent = Color3.fromRGB(255, 196, 70),
	good = Color3.fromRGB(80, 220, 120),
	warn = Color3.fromRGB(230, 70, 70),
	track = Color3.fromRGB(50, 54, 64),
	corner = 10,
}

local Look = {}

local function token(tokens, name)
	local value = tokens[name]
	if value == nil then
		return PLAIN[name]
	end
	local kind = typeof(value)
	local fits = kind == typeof(PLAIN[name]) or (name == "font" and kind == "Font") or (name == "corner" and kind == "UDim")
	if not fits then
		error(`Build: ReplicatedStorage.Shared.UILook.{name} is a {kind}, and the picker needs a {typeof(PLAIN[name])}`, 0)
	end
	return value
end

function Look.read()
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local module = shared and shared:FindFirstChild("UILook")
	local tokens = if module then require(module) else {}
	local read = {}
	for name in PLAIN do
		read[name] = token(tokens, name)
	end
	return read
end

function Look.words(label, look, color)
	if typeof(look.font) == "Font" then
		label.FontFace = look.font
	else
		label.Font = look.font
	end
	label.TextColor3 = color
	if look.strokeThickness > 0 then
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		stroke.Color = look.stroke
		stroke.Thickness = look.strokeThickness
		stroke.Parent = label
	end
end

function Look.card(frame, look, withEdge)
	local round = Instance.new("UICorner")
	round.CornerRadius = if typeof(look.corner) == "UDim" then look.corner else UDim.new(0, look.corner)
	round.Parent = frame
	if withEdge and look.edgeTransparency < 1 then
		local edge = Instance.new("UIStroke")
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		edge.Color = look.edge
		edge.Transparency = look.edgeTransparency
		edge.Thickness = 2
		edge.Parent = frame
	end
end

return Look
