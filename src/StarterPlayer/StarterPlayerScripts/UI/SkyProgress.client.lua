local gui=game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
local meters=gui:WaitForChild("WorkProgress")
local function show(meter)
	if meter:IsA("BillboardGui") then
		meter.MaxDistance=320
		meter.AlwaysOnTop=true
	end
end
meters.ChildAdded:Connect(show)
for _,meter in meters:GetChildren() do show(meter) end
