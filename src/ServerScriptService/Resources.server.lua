local ground=workspace:WaitForChild("Gameplay")
local meadow=workspace:WaitForChild("Map"):WaitForChild("Meadow")
local events=game:GetService("ReplicatedStorage"):WaitForChild("GameEvents")
local Balance=require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Balance"))
local players=game:GetService("Players")
local tags=game:GetService("CollectionService")
local V=Vector3.new

local function manage(part)
	if not part:IsDescendantOf(ground) then return end
	local k=part.Name
	local anchor=part.Parent
	local origin=anchor.Position
	local owner
	for _,p in players:GetPlayers() do
		if p:GetAttribute("Stage") then owner=p break end
	end
	if not owner then return end
	-- The village uses the spot as its work counter. The actual map shows the resource.
	part.Transparency=1
	part.CanQuery=false
	local list={}
	local pattern=if k=="Wood" then "^Grove%d+$" elseif k=="Stone" then "^Ore%d+$" else "^Patch%d+$"
	-- Berry patches are map marks: their visible bushes are the Placed copies under
	-- Map.Placed.Berries, shown while the patch lasts and taken away when picked bare.
	local placedBerries=nil
	if k=="Food" then
		local placed=workspace.Map:FindFirstChild("Placed")
		placedBerries=placed and placed:FindFirstChild("Berries")
	end
	for _,obj in meadow:GetChildren() do
		-- Only Models and parts have a position (a Folder with a matching name is skipped).
		if obj.Name:match(pattern) and (obj:IsA("Model") or obj:IsA("BasePart")) then
			local pos=if obj:IsA("Model") then obj:GetPivot().Position else obj.Position
			local copy=placedBerries and placedBerries:FindFirstChild(obj.Name)
			table.insert(list,{obj=obj,pos=V(pos.X,origin.Y,pos.Z),copy=copy,copyParent=copy and copy.Parent,available=true})
			obj:SetAttribute("Remaining",1)
		end
	end
	table.sort(list,function(a,b) return (a.pos-origin).Magnitude<(b.pos-origin).Magnitude end)
	local current=nil
	local depleted=0
	local alive=true
	owner:SetAttribute(k.."Depleted",0)
	local function selectNext()
		-- The nearest node still standing. Used nodes grow back after a while
		-- (Balance.Recursos.Regenerar), so the spot is only empty until then.
		current=nil
		for _,node in list do
			if node.available then current=node break end
		end
		if current then anchor.Position=current.pos end
		-- One pick per node (Remaining=1) so a single delivery depletes a node.
		part:SetAttribute("Remaining",current and 1 or 0)
		owner:SetAttribute(k.."Empty",current==nil)
	end
	local function regrow(node)
		if not alive or not part.Parent then return end
		node.available=true
		node.obj.Parent=meadow
		node.obj:SetAttribute("Remaining",1)
		if node.copy then node.copy.Parent=node.copyParent end
		if current==nil then selectNext() end
	end
	local function regrowDelay()
		local base=(Balance.Recursos.Regenerar and Balance.Recursos.Regenerar[k]) or 90
		local season=Balance.Estaciones[tonumber(owner:GetAttribute("SeasonIndex")) or 1] or Balance.Estaciones[1]
		return base*(season.regenerar or 1)
	end
	selectNext()
	part:GetAttributeChangedSignal("Remaining"):Connect(function()
		local node=current
		if not node or part:GetAttribute("Remaining")~=0 then return end
		node.available=false
		node.obj:SetAttribute("Remaining",0)
		node.obj.Parent=nil
		if node.copy then node.copy.Parent=nil end
		events.HarvestNode:FireAllClients(owner,node.pos,k)
		depleted+=1
		owner:SetAttribute(k.."Depleted",depleted)
		selectNext()
		task.delay(regrowDelay(),regrow,node)
	end)
	part.AncestryChanged:Connect(function()
		if part.Parent then return end
		alive=false
		anchor.Position=origin
		for _,node in list do
			node.available=true
			node.obj.Parent=meadow
			if node.copy then node.copy.Parent=node.copyParent end
		end
	end)
end
tags:GetInstanceAddedSignal("ResourceSpot"):Connect(function(part) task.defer(manage,part) end)
for _,part in tags:GetTagged("ResourceSpot") do task.spawn(manage,part) end
