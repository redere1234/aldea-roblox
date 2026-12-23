local REPORT_EVERY = 0.1

local View = {}
local started = false

local function report(player, event)
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if camera and root then
		event:FireServer(camera.CFrame, root.Position, player:GetAttribute("BuildSpot"), player:GetAttribute("BuildReason"))
	end
end

local function begin(player, events)
	if started or not workspace:GetAttribute("BuildPlaytest") then
		return
	end
	started = true
	local event = events:WaitForChild("BuildPlaytestView")
	while workspace:GetAttribute("BuildPlaytest") and workspace:GetAttribute("BuildPlaytestStage") ~= "placed" do
		report(player, event)
		task.wait(REPORT_EVERY)
	end
end

function View.start(player, events)
	workspace:GetAttributeChangedSignal("BuildPlaytest"):Connect(function()
		task.spawn(begin, player, events)
	end)
	task.spawn(begin, player, events)
end

return View
