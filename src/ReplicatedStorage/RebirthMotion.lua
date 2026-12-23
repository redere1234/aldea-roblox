-- In-place playback. Each client chooses its start.
-- Times are fractions. Angles use character-space degrees.
local Motion = {}
local Clip = {}
Clip.__index = Clip
local identity, rad = CFrame.identity, math.rad
local function X(d) return CFrame.Angles(rad(d),0,0) end
local function Y(d) return CFrame.Angles(0,rad(d),0) end
local function Z(d) return CFrame.Angles(0,0,rad(d)) end
local function finite(x) return type(x)=="number" and x==x and math.abs(x)<math.huge end
local channels={right=5,left=5,rightLeg=3,leftLeg=3,body=3,head=3}

-- Monotone Hermite interpolation.
local function curve(points)
 local first,last=points[1],points[#points]
 if first[1]>0 then table.insert(points,1,{0,0}) end
 if last[1]<1 then table.insert(points,{1,0}) end
 local constant=true
 for _,p in ipairs(points) do
  if p[2]~=points[1][2] then constant=false break end
 end
 if constant then
  local value=points[1][2]
  return function() return value end
 end
 for i,p in ipairs(points) do
  local a,b=points[i-1],points[i+1]
  p[3]=0
  if a and b then
   local d0,d1=p[1]-a[1],b[1]-p[1]
   local m0,m1=(p[2]-a[2])/d0,(b[2]-p[2])/d1
   if m0*m1>0 then p[3]=3*(d0+d1)/((d0+2*d1)/m0+(d1+2*d0)/m1) end
  end
 end
 return function(t)
  local lo,hi=1,#points
  while hi>lo+1 do
   local mid=math.floor((lo+hi)*0.5)
   if points[mid][1]<=t then lo=mid else hi=mid end
  end
  local p,q=points[lo],points[hi]
  local h=q[1]-p[1]
  local u=(t-p[1])/h
  local d=q[2]-p[2]
  local mix=u*u*(3-2*u)
  if p[3]==0 and q[3]==0 and math.abs(d)>1000*h then
   -- Soften a fast sweep without changing endpoint velocities.
   local w=u*(1-u)
   mix+=math.min(1.8,(math.abs(d)/h-1000)/350)*(1-2*u)*w*w
  end
  return p[2]+d*mix+h*u*(1-u)*((1-u)*p[3]-u*q[3])
 end
end
local function dense(t,n)
 if type(t)~="table" or #t>n or #t==0 then return false end
 local count=0
 for k in pairs(t) do
  if type(k)~="number" or k%1~=0 or k<1 or k>#t then return false end
  count+=1
 end
 return count==#t
end
-- R6 has no elbow or knee.
local arm={
 rest={0},
 pull={-36,8,45,10,3},
 ribs={-23,6,70,14,-7},
 guard={46,6,123,28,0},
 front={90,1,2,23,0},
 highFront={136,1,5,19},
 lowFront={53,1,3,18,0},
 wide={0,72,1},
 up={171,3,5,6,2},
 highOut={152,22,4},
 highIn={145,-19,4,0,0},
 across={88,-6,5,47,-2},
 lowAcross={66,-1,6,53,13},
 carry={12,4,85,36,0},
 behind={-43,10,5,3,1},
 cocked={26,38,104,12,-22},
}
local arm6={
 pull={-23,10,0,0},
 ribs={17,6,0,10},
 guard={142,10,0,30},
 carry={61,-2,0,29},
 cocked={84,34,0,7},
 across={90,-5,0,61},
 lowAcross={80,-7,0,61,10},
 highIn={146,-11,0,1,-16},
 highFront={150,-4,0,16,-14},
}
local leg={
 rest={0},
 back={-24,3,12},
 forward={80,1,3},
 lift={72,4,99},
 out={8,69,2},
 apart={0,17,6},
 stride={27,1,9},
 tuck={58,18,103},
}
local leg6={
 lift={42,5},
 tuck={34,23},
}

local function position(channel,label,r6)
 if channel=="right" or channel=="left" then return (r6 and arm6[label]) or arm[label] end
 if channel=="rightLeg" or channel=="leftLeg" then return (r6 and leg6[label]) or leg[label] end
 return nil
end
local function compile(frames,r6)
 assert(dense(frames,96),"Expected an array of 1 to 96 pose keys")
 local c,prev={},-1
 for i,f in ipairs(frames) do
  assert(type(f)=="table" and finite(f.t) and f.t>=0 and f.t<=1 and f.t>prev,"Pose "..i.." needs a strictly increasing t from 0 to 1")
  prev=f.t
  for name,values in pairs(f) do
   if name~="t" then
    local n=channels[name]
    if type(values)=="string" then
     local v=position(name,values,r6)
     assert(v,"Unknown position for "..tostring(name)..": "..values)
     values=v
    end
    assert(n and dense(values,n),"Invalid motion channel or length: "..tostring(name))
    local row=c[name] or {}
    c[name]=row
    for a=1,n do
     local v=values[a]
     if v==nil then v=0 end
     assert(finite(v) and math.abs(v)<=360,"Invalid degrees on "..name)
     if not row[a] then row[a]={} end
     table.insert(row[a],{f.t,v})
    end
   end
  end
 end
 assert(next(c),"Pose keys need at least one channel")
 for _,row in pairs(c) do for i,pts in ipairs(row) do row[i]=curve(pts) end end
 return c
end

local function findJoints(rig)
 local joints={}
 for _,j in ipairs(rig:GetDescendants()) do
  local f0,p0,p1
  if j:IsA("Motor6D") then
   p0,p1,f0=j.Part0,j.Part1,j.C0
  elseif j.ClassName=="AnimationConstraint" then
   local a,b=j.Attachment0,j.Attachment1
   if a and b and j.IsKinematic~=false then p0,p1,f0=a.Parent,b.Parent,a.CFrame end
  end
  if p0 and p1 and p0.Parent==rig and p1.Parent==rig and j.Enabled~=false then
   local key=p1.Name
   if joints[key] then error("Ambiguous incoming joints for "..key,3) end
   local a=f0.Rotation
   joints[key]={j=j,part=p1,parent=p0,axis=a,inv=a:Inverse(),frame=f0}
  end
 end
 return joints
end

-- Wait for a streamed rig within the timeout.
local limbs6={"Torso","Head","Right Arm","Left Arm","Right Leg","Left Leg"}
local limbs15={"UpperTorso","LowerTorso","Head","RightUpperArm","RightLowerArm","RightHand",
 "LeftUpperArm","LeftLowerArm","LeftHand","RightUpperLeg","RightLowerLeg","RightFoot",
 "LeftUpperLeg","LeftLowerLeg","LeftFoot"}
function Motion.ready(rig,timeout)
 timeout=if timeout==nil then 6 else timeout
 assert(finite(timeout) and timeout>=0 and timeout<=60,"Invalid ready timeout")
 local waited=0
 repeat
  local hum=rig:FindFirstChildOfClass("Humanoid")
  if rig.Parent and hum and rig:FindFirstChild("HumanoidRootPart") then
   local joints=findJoints(rig)
   local complete=true
   for _,p in ipairs(hum.RigType==Enum.HumanoidRigType.R6 and limbs6 or limbs15) do
    if not joints[p] then complete=false break end
   end
   if complete then return true end
  end
  if waited>=timeout then return false end
  waited+=math.max(task.wait(.08),.001)
 until false
end

local function bodyRot(v,t)
 return Y(-v[2](t))*Z(-v[3](t))*X(-v[1](t))
end

-- Short cues.
local function hand(v)
 assert(v=="L" or v=="R","Use L or R for a cue hand")
 return if v=="L" then "left" else "right"
end
local function direct(rig,plan)
 local key,v=next(plan)
 assert(not next(plan,key),"Use a single cue or a list of pose keys")
 if key=="hello" then
  assert(dense(v,2) and #v==2,"Use hello with hand and number of waves")
  return Motion.wave(rig,hand(v[1]),v[2])
 end
 assert(key=="boxing" and dense(v,5),"Use boxing with one to five beats")
 local beats={}
 for i,x in ipairs(v) do
  assert(dense(x,2) and #x==2,"Give hand and time of contact for each beat")
  beats[i]={hand=hand(x[1]),t=x[2]}
 end
 return Motion.strikes(rig,beats)
end

-- Bind only keyed tracks.
function Motion.bind(rig,frames)
 if type(frames)=="string" then
  assert(#frames<=32768,"Too much keyframe data")
  frames=game:GetService("HttpService"):JSONDecode(frames)
 end
 if type(frames)=="table" and (frames.hello~=nil or frames.boxing~=nil) then return direct(rig,frames) end
 local joins=findJoints(rig)
 local r6=rig:FindFirstChild("Torso")~=nil and rig:FindFirstChild("UpperTorso")==nil
 local keys=compile(frames,r6)
 local tracks,used={},{}
 local function add(name,parent,get,localSpace,layer)
  local item=joins[name]
  assert(item and item.parent.Name==parent,"Missing or miswired "..parent.." to "..name.." joint")
  local inv,a=item.inv,item.axis
  local sample=get
  if not localSpace then sample=function(t)return inv*get(t)*a end end
  table.insert(tracks,{joint=item.j,motor=item.j.ClassName=="Motor6D",part=item.part,parent=item.parent,sample=sample,layer=layer})
  used[item.j]=true
 end
 -- Both R6 hips compensate for the moving root.
 local lastTime,rotation,reverse
 local pivot=if r6 and keys.body then CFrame.new(0,rig.Torso.Size.Y*.42,0) else identity
 local unpivot=pivot:Inverse()
 local function torso(t)
  if lastTime~=t then
   lastTime=t
   rotation=bodyRot(keys.body,t)
   if r6 then
    rotation=unpivot*rotation*pivot
    reverse=rotation:Inverse()
   end
  end
  return rotation
 end
 if keys.body then add(r6 and "Torso" or "UpperTorso",r6 and "HumanoidRootPart" or "LowerTorso",torso,false,r6 and "torso") end
 if keys.head then add("Head",r6 and "Torso" or "UpperTorso",function(t)return bodyRot(keys.head,t) end) end
 for _,side in ipairs({"Right","Left"}) do
  local sign=side=="Right" and 1 or -1
  local arm,leg=keys[string.lower(side)],keys[string.lower(side).."Leg"]
  if arm then
   add(side..(r6 and " Arm" or "UpperArm"),r6 and "Torso" or "UpperTorso",function(t)
    local flex=arm[1](t)+(r6 and arm[3](t)*.5 or 0)
    local pose=CFrame.fromEulerAnglesYXZ(rad(flex),rad(sign*arm[4](t)),rad(sign*arm[2](t)))
    local twist=arm[5](t)
    return if twist==0 then pose else pose*Y(sign*twist)
   end)
   if not r6 then add(side.."LowerArm",side.."UpperArm",function(t) return X(arm[3](t)) end) end
  end
  if leg or (r6 and keys.body) then
   local upper=side..(r6 and " Leg" or "UpperLeg")
   local function legRot(t)
    if not leg then return identity end
    return X(leg[1](t)-(r6 and leg[3](t)*.5 or 0))*Z(sign*leg[2](t))
   end
   if r6 then
    local row=assert(joins[upper],"Missing "..upper.." joint")
    local unseat,seat=row.frame:Inverse(),row.frame*row.inv
    local anchor,offset,size
    if leg then
     -- Pivot at thigh center even on edge-mounted joints.
     local j=row.j
     local f=j.ClassName=="Motor6D" and j.C1 or j.Attachment1.CFrame
     size=row.part.Size
     local cap=(row.frame*f:Inverse())*Vector3.new(0,size.Y*.5,0)
     offset=cap-seat.Position
     anchor=cap
    end
    local function planted(t)
     if keys.body then torso(t) end
     if not leg then return unseat*reverse*seat*row.axis end
     local r=legRot(t)
     -- Blend lifted legs toward the tilted waist.
     local top=anchor
     if keys.body then
      local lift=math.max(0,1-r.UpVector.Y)
      local q=math.min(lift*5,1)
      q=q*q*(3-2*q)
      local hip=rotation*anchor
      top=anchor:Lerp(hip,q)
      -- Allow for projected cap width.
      local up=rotation.UpVector
      local localUp=r:VectorToObjectSpace(up)
      local edge=(math.abs(localUp.X)*size.X+math.abs(localUp.Z)*size.Z)*0.4
      local gap=math.max(0,(hip-top):Dot(up)-edge)
      -- Preserve a planted foot at rest.
      top+=up*math.min(gap,size.Y*lift*2)
     end
     local p=top-r:VectorToWorldSpace(offset)
     return unseat*(reverse or identity)*CFrame.new(p)*r*row.axis
    end
    add(upper,"Torso",planted,true,not leg and "hip")
   else add(upper,"LowerTorso",legRot) end
   if not r6 then add(side.."LowerLeg",side.."UpperLeg",function(t) return X(-leg[3](t)) end) end
  end
 end
 return setmetatable({rig=rig,tracks=tracks,r6=r6,used=used},Clip)
end

function Clip:pose(t)
 assert(finite(t),"Pose time must be finite")
 t=math.clamp(t,0,1)
 for _,track in ipairs(self.tracks) do track.joint.Transform=track.sample(t) end
end

-- Forward gait on flat ground. One cycle per stride.
local pi=math.pi
local function gaitJoint(joints,name,parent)
 local v=joints[name]
 assert(v and v.parent.Name==parent,"Missing or miswired gait joint to "..name)
 return v
end
local function endFrame(v)
 if v.j:IsA("Motor6D") then return v.j.C1 end
 return v.j.Attachment1.CFrame
end
function Motion.gait(rig,options)
 local opt=options or {}
 assert(opt.style==nil or opt.style=="walk" or opt.style=="run","Expected walk or run")
 local run=opt.style=="run"
 local joints=findJoints(rig)
 local old=rig:FindFirstChild("Torso")~=nil and rig:FindFirstChild("UpperTorso")==nil
 local torso=old and "Torso" or "UpperTorso"
 local lower=old and "Torso" or "LowerTorso"
 local root=gaitJoint(joints,lower,"HumanoidRootPart")
 local tracks,used={},{}
 local function track(item,sample,arm)
  local a,b=item.inv,item.axis
  table.insert(tracks,{joint=item.j,motor=item.j.ClassName=="Motor6D",parent=item.parent,part=item.part,arm=arm,sample=function(t) return a*sample(t)*b end})
  used[item.j]=true
 end
 local unit=math.huge
 local legs={}
 for _,right in ipairs({true,false}) do
  local side=right and "Right" or "Left"
  local up=side..(old and " Leg" or "UpperLeg")
  local hip=gaitJoint(joints,up,lower)
  local row={side=side,phase=right and 0 or .5,hip=hip}
  if old then
   row.len=endFrame(hip).Position.Y+hip.part.Size.Y*.5
  else
   row.knee=gaitJoint(joints,side.."LowerLeg",up)
   row.ankle=gaitJoint(joints,side.."Foot",side.."LowerLeg")
   -- Knee offsets vary across avatars.
   local a=endFrame(hip).Position-row.knee.frame.Position
   local b=endFrame(row.knee).Position-row.ankle.frame.Position
   assert(a.Y>.01 and b.Y>.01,"Expected upright R15 legs")
   row.len=a.Y+b.Y
   row.home=a.Z+b.Z
   row.a,row.b=math.sqrt(a.Y*a.Y+a.Z*a.Z),math.sqrt(b.Y*b.Y+b.Z*b.Z)
   row.upperRest,row.lowerRest=math.atan2(a.Z,a.Y),math.atan2(b.Z,b.Y)
  end
  assert(row.len>.05,"Leg is too short")
  table.insert(legs,row)
  unit=math.min(unit,row.len)
 end
 local duty=run and .32 or .52
 local stride=opt.stride or unit*(run and 3.10 or 1.68)
 local lift=opt.lift or unit*(old and (run and .13 or .09) or (run and .39 or .16))
 assert(finite(stride) and stride>.1 and stride<=unit*(run and 3.5 or 2.0),"Stride outside gait range")
 assert(finite(lift) and lift>=0 and lift<=unit*(old and .145 or .5),"Excessive foot lift")
 local need=unit-math.sqrt(unit^2-(stride*duty*.5)^2)
 local function drop(t)
  local wave=(1+math.cos((t-duty*.5)*4*pi))*.5
  if old then return -unit*.025*(.35+wave) end
  if run then return unit*.022+need*(1.08-.45*wave) end
  return unit*.025+need*(1-wave)
 end
 track(root,function(t) return CFrame.new(0,-drop(t),0) end)
 if not old and opt.torso~=false then
  local waist=gaitJoint(joints,"UpperTorso","LowerTorso")
  track(waist,function(t)
   return Y((run and 8 or 4)*math.cos(2*pi*t))*Z(-2*math.sin(2*pi*t))*X(run and -12 or -4)
  end)
 end
 for _,row in ipairs(legs) do
  local len=row.len
  local function target(t)
   local u=(t+row.phase)%1
   if u<=duty then return (duty*.5-u)*stride,0 end
   local p=(u-duty)/(1-duty)
   -- Match support velocity at both ends of the swing.
   return stride*(p*p*(3-2*p)-(1-duty)*p-duty*.5),lift*math.sin(p*pi)^2
  end
  if old then
   local half=row.hip.part.Size.Z*.5
   track(row.hip,function(t)
    local z,h=target(t)
    local s=math.clamp(z/len,-.96,.96)
    local y=h+drop(t)+len*(math.sqrt(1-s*s)-1)+half*math.abs(s)
    return CFrame.new(0,y,0)*CFrame.Angles(math.asin(s),0,0)
   end)
  else
   local a,b=row.a,row.b
   local time,hipAngle,kneeAngle
   local function solve(t)
    if time==t then return end
    time=t
    local z,h=target(t)
    z+=row.home
    local y=len-drop(t)-h
    local reach=math.clamp(math.sqrt(z*z+y*y),math.abs(a-b)+1e-5,a+b-1e-5)
    hipAngle=math.atan2(z,y)-row.upperRest+math.acos(math.clamp((a*a+reach*reach-b*b)/(2*a*reach),-1,1))
    kneeAngle=row.upperRest-row.lowerRest-math.acos(math.clamp((reach*reach-a*a-b*b)/(2*a*b),-1,1))
   end
   track(row.hip,function(t) solve(t) return CFrame.Angles(hipAngle,0,0) end)
   track(row.knee,function(t) solve(t) return CFrame.Angles(kneeAngle,0,0) end)
   track(row.ankle,function(t) solve(t) return CFrame.Angles(-hipAngle-kneeAngle,0,0) end)
  end
  if opt.arms~=false then
   local side=row.side
   local arm=side..(old and " Arm" or "UpperArm")
   local sh=gaitJoint(joints,arm,torso)
   local function swing(t) return -math.cos(2*pi*(t+row.phase-.018)) end
   track(sh,function(t)
    local angle=(run and 38 or 22)*swing(t)+(if old then 3 else (if run then -14 else -6))
    return X(angle)*Z(side=="Right" and 5 or -5)
   end,true)
   if not old then
    track(gaitJoint(joints,side.."LowerArm",arm),function(t)
     return X((if run then 64 else 17)+(if run then 12 else 9)*swing(t))
    end,true)
   end
  end
 end
 return setmetatable({rig=rig,tracks=tracks,used=used,r6=old,root=root.parent,stride=stride,duty=duty},Clip)
end

-- Read a standard equipped grip.
-- R6 ignores RightGripAttachment rotation.
local function gripPart(tool,hand)
 local p=tool:FindFirstChild("Handle")
 assert(p and p:IsA("BasePart") and not p.Anchored,"An unanchored Handle is required")
 local joint
 for _,j in ipairs(hand:GetChildren()) do
  if j.Name=="RightGrip" and j:IsA("Weld") and j.Part0==hand and j.Part1==p and j.Enabled~=false then
   assert(not joint,"More than one RightGrip joins the Tool")
   joint=j
  end
 end
 assert(joint,"Equip the Tool and wait for its standard RightGrip weld")
 return joint
end
local function validGripVec(v)
 return typeof(v)=="Vector3" and finite(v.Magnitude) and v.Magnitude<1e5
end
local function basis(axis,up)
 assert(validGripVec(axis) and axis.Magnitude>1e-5,"Expected a nonzero grip direction")
 axis=axis.Unit
 if up==nil then up=if math.abs(axis.Y)>.98 then Vector3.new(0,0,-1) else Vector3.yAxis end
 assert(validGripVec(up) and up.Magnitude>1e-5,"Expected a nonzero grip roll reference")
 local side=axis:Cross(up.Unit)
 assert(side.Magnitude>.001,"Grip direction and roll reference must not be parallel")
 local r=side.Unit
 local u=r:Cross(axis)
 return CFrame.new(0,0,0,r.X,u.X,-axis.X,r.Y,u.Y,-axis.Y,r.Z,u.Z,-axis.Z)
end
-- Solve Tool.Grip at contact without mutating the rig.
-- Handle space for axis/up/hold. Root space for aim/vertical.
function Clip:gripAt(tool,t,opts)
 assert(finite(t) and t>=0 and t<=1 and type(opts)=="table","Expected an action time and grip options")
 assert(tool:IsA("Tool") and tool.Parent==self.rig,"Expected this character's equipped Tool")
 local joins=findJoints(self.rig)
 local hand=self.rig:FindFirstChild(self.r6 and "Right Arm" or "RightHand")
 assert(hand,"Missing right hand")
 local joint=gripPart(tool,hand)
 local samples={}
 for _,track in ipairs(self.tracks) do samples[track.joint]=track.sample(t) end
 local chain=if self.r6 then {"Torso","Right Arm"} else {"LowerTorso","UpperTorso","RightUpperArm","RightLowerArm","RightHand"}
 local prev,pose="HumanoidRootPart",identity
 for _,name in ipairs(chain) do
  local link=joins[name]
  assert(link and link.parent.Name==prev,"Missing arm or torso link to "..name)
  pose=pose*link.frame*(samples[link.j] or identity)*endFrame(link):Inverse()
  prev=name
 end
 local point=opts.hold or Vector3.zero
 assert(validGripVec(point),"Invalid hold point in Handle coordinates")
 local rotation=basis(opts.aim,opts.vertical)*basis(opts.axis,opts.up):Inverse()
 -- Handle * Grip = Hand * RightGrip.C0
 return CFrame.new(point)*rotation:Inverse()*(pose*joint.C0).Rotation
end

-- Gestures share the ordinary clip player.
function Motion.wave(rig,side,cycles)
 side=side or "right"
 cycles=cycles or 2
 assert(side=="right" or side=="left","Choose right or left")
 assert(finite(cycles) and cycles%1==0 and cycles>=1 and cycles<=6,"Choose 1 to 6 wave cycles")
 local keys={}
 local function arm(t,v) table.insert(keys,{t=t,[side]=v}) end
 local old=rig:FindFirstChild("Torso")~=nil and rig:FindFirstChild("UpperTorso")==nil
 -- Steady the elbow through reversals.
 local near=if old then {140,-11,0,-1,-9} else {64,23,111,-4,36}
 local far=if old then {144,26,0,0,0} else {115,22,46,-2,-31}
 local ready=if old then {42,24} else {21,12,68,2,-9}
 arm(.09,ready)
 for i=0,2*cycles do
  local time=.235+.55*i/(2*cycles)
  arm(time,if i%2==0 then near else far)
 end
 arm(.925,ready)
 return Motion.bind(rig,keys)
end

-- Visual only. Game code owns hits.
function Motion.strikes(rig,beats)
 assert(dense(beats,5),"Give 1 to 5 strike times")
 local keys={}
 local last=0
 for _,b in ipairs(beats) do
  assert(type(b)=="table" and finite(b.t) and b.t>=.15 and b.t<=.85 and b.t-last>=.14999,"Space contacts by at least 0.15 and leave time for wind-up and release")
  assert(b.hand=="right" or b.hand=="left","Use right or left for each hand")
  last=b.t
 end
 for i,b in ipairs(beats) do
  local t,hand=b.t,b.hand
  local prev=if i==1 then 0 else beats[i-1].t
  local nextT=if i==#beats then 1 else beats[i+1].t
  local s=if hand=="right" then 1 else -1
  local other=if s==1 then "left" else "right"
  local load=t-math.min(.16,(t-prev)*(if i==1 then .57 else .46))
  local release=t+math.min(.17,(nextT-t)*(if i==#beats then .61 else .42))
  local reach=b.reach or "front"
  assert(reach=="front" or reach=="lowFront" or reach=="highFront" or reach=="across" or reach=="lowAcross","Choose a reach for the striking hand")
  local crossing=reach=="across" or reach=="lowAcross"
  local turn=if crossing then 20 else 11
  table.insert(keys,{t=load,[hand]=if crossing then "cocked" else "ribs",[other]="ribs",body={-1,6*s,2*s},head={0,-3*s,0}})
  table.insert(keys,{t=t,[hand]=reach,[other]="ribs",body={3,-turn*s,-2*s},head={-2,turn*s*.6,0}})
  table.insert(keys,{t=release,[hand]="ribs",[other]="ribs",body={2,-s,0},head={0}})
 end
 return Motion.bind(rig,keys)
end


-- Diagonal cut.
-- Aim uses blade direction at contact, 2.24 studs from palm to tip.
function Motion.slash(rig)
 local old=rig:FindFirstChild("Torso")~=nil and rig:FindFirstChild("UpperTorso")==nil
 local clip=Motion.bind(rig,if old then {
  {t=0.11,right={66,7,0,2,-12},left="ribs",body={-3,13,3},head={1,-8,-1}},
  {t=0.31,right={117,27,0,16,-4},left="carry",body={-8,23,6},head={2,-14,-3}},
  {t=0.39,right={114,30,0,17,0},left="pull",body={-6,19,5},head={2,-12,-3}},
  {t=0.54,right={64,22,0,32,22},left="ribs",body={6,-12,0},head={-2,7,0}},
  {t=0.69,right={36,14,0,50,31},left="pull",body={12,-28,-6},head={-4,18,3}},
  {t=0.76,right={32,12,0,51,34},left="pull",body={10,-26,-5},head={-4,16,3}},
  {t=0.9,right={30,5,0,19,8},left="ribs",body={4,-6,-2},head={-2,3,1}},
 } else {
  {t=0.11,right={48,2,27,3,-13},left="ribs",body={-3,13,3},head={1,-8,-1}},
  {t=0.31,right={113,27,5,15,-5},left="carry",body={-8,23,6},head={2,-14,-3}},
  {t=0.39,right={111,30,3,16,-1},left="pull",body={-6,19,5},head={2,-12,-3}},
  {t=0.54,right={47,29,23,29,21},left="ribs",body={6,-12,0},head={-2,7,0}},
  {t=0.69,right={12,23,42,45,25},left="pull",body={12,-28,-6},head={-4,18,3}},
  {t=0.76,right={12,23,38,48,28},left="pull",body={10,-26,-5},head={-4,16,3}},
  {t=0.9,right={4,9,39,18,7},left="ribs",body={4,-6,-2},head={-2,3,1}},
 })
 clip.contact=.54
 clip.fadeFraction=.14
 clip.aim=if old then Vector3.new(-0.34983,0.42664,-0.83402) else Vector3.new(-0.36504,0.45963,-0.80962)
 return clip
end

-- Quick Start
-- Fast single contacts. Time the strike, not the entire motion, to the hit.
-- Shoulder and wrist lead the recovery, the torso follows. Mirror in actor space.
local quickMoves={
 jab={.36,{7,8,42,8},{90,1,3,17},{29,9,60,9},11,3},
 cross={.42,{3,12,51,10},{91,2,6,26},{41,10,49,19},18,5},
 uppercut={.46,{2,12,27,10},{91,9,56,13},{67,11,51,12},13,-3},
 thrust={.38,{-7,10,45,7},{87,3,3,17},{31,8,62,12},12,4},
 slash={.46,{59,32,21,-8,-16},{74,10,12,20,4},{43,3,21,46,20},15,5},
 backhand={.46,{57,2,19,46,13},{72,10,16,16,-6},{51,35,12,-6,-19},-14,4},
 kick={.44,{33,4,44},{80,3,4},{42,3,44},-9,-7},
 slam={.52,{82,11,47,6},{56,3,3,13},{25,7,14,8},0,13},
}
function Motion.quick(rig,kind,side,contact)
 local spec=assert(quickMoves[kind],"Use jab, cross, uppercut, thrust, slash, backhand, kick or slam")
 side=side or "right"
 assert(side=="left" or side=="right","Choose left or right")
 local h=if contact==nil then .48 else contact
 assert(finite(h) and h>=.34 and h<=.64,"Use a contact fraction from .34 to .64")
 local sign=if side=="right" then 1 else -1
 local other=if side=="right" then "left" else "right"
 local turn=spec[5]*sign
 local lean=spec[6]
 local sweep=kind=="slash" or kind=="backhand"
 local keys={}
 local function key(t,v,bow,yaw,roll,guard)
  local f={t=t,body={bow,yaw,roll*sign},head={-.42*bow,-.55*yaw,-.34*roll*sign}}
  if kind=="kick" then
   f[side.."Leg"]=v
   f[side]={-bow*2,11,21}
   f[other]={bow*2,12,49}
  else
   f[side]=v
   f[other]=if kind=="slam" then v else guard
  end
  table.insert(keys,f)
 end
 local load=if sweep or kind=="slam" then .63 elseif kind=="kick" then .55 else .37
 key(h*load,spec[2],if kind=="slam" then -8 else -2,turn*.64,2,{6,8,44,12})
 key(h,spec[3],lean,-turn,-2,{1,12,56,7})
 key(h+(1-h)*(if sweep then .37 else .49),spec[4],lean*.68,-turn*(if sweep then 1.38 else .24),-1,{8,9,36,10})
 local clip=Motion.bind(rig,keys)
 -- Keep the same minimum time either side for off-center contacts.
 clip.duration=math.ceil(spec[1]*math.max(.48/h,.52/(1-h))*100-1e-6)/100
 clip.contact=h
 if kind=="slash" and side=="right" then clip.aim=Vector3.new(-.22,.67,-1).Unit end
 clip.quick=true
 return clip
end

-- Authoring check on the actual bind skeleton. No joint writes, connections or yields.
-- The neutral base isolates this clip from Animate and other running layers.
function Clip:check(seconds,options)
 local duration=seconds or self.duration
 assert(not self.stride and finite(duration) and duration>0 and duration<=10,"Check a pose clip lasting at most 10 seconds")
 local opt=options or {}
 local hit=opt.contact or self.contact or .5
 local fade=opt.fade
 if fade==nil then fade=if self.fadeFraction then math.min(.24,duration*self.fadeFraction) else math.min(.085,duration*.1) end
 local weight=opt.weight or 1
 assert(finite(hit) and hit>=0 and hit<=1 and finite(fade) and fade>=0 and finite(weight) and weight>=0 and weight<=1,"Check contact, fade and weight")
 local joints=findJoints(self.rig)
 local samples={}
 for _,track in ipairs(self.tracks) do samples[track.joint]=track.sample end
 local links,seen={},{}
 local function link(name)
  if name=="HumanoidRootPart" then return end
  assert(seen[name]~=false,"Cycle in skeleton")
  if seen[name] then return end
  seen[name]=false
  local row=assert(joints[name],"Missing joint for "..name)
  local parent=row.parent.Name
  link(parent)
  local joint=row.j
  local ending=if joint.ClassName=="Motor6D" then joint.C1 else joint.Attachment1.CFrame
  table.insert(links,{name=name,parent=parent,a=row.frame,b=ending:Inverse(),sample=samples[joint]})
  seen[name]=true
 end
 local probes={head="Head",body=if self.r6 then "Torso" else "UpperTorso"}
 local offsets={}
 for _,side in ipairs({"Left","Right"}) do
  local name=string.lower(side)
  probes[name]=side..(if self.r6 then " Arm" else "Hand")
  probes[name.."Foot"]=side..(if self.r6 then " Leg" else "Foot")
  if self.r6 then
   offsets[name]=Vector3.new(0,-self.rig[probes[name]].Size.Y*.445,0)
   offsets[name.."Foot"]=Vector3.new(0,-self.rig[probes[name.."Foot"]].Size.Y*.475,0)
  end
 end
 for _,name in pairs(probes) do link(name) end
 local transforms={HumanoidRootPart=identity}
 local function read(t,neutral)
  local w=if neutral then 0 else weight
  if fade>0 then
   local x=math.clamp(duration*math.min(t,1-t)/fade,0,1)
   w*=x*x*(3-2*x)
  end
  for _,v in ipairs(links) do
   local pose=if v.sample and w>0 then identity:Lerp(v.sample(t),w) else identity
   transforms[v.name]=transforms[v.parent]*v.a*pose*v.b
  end
  local points={}
  for k,name in pairs(probes) do points[k]=transforms[name]*(offsets[k] or Vector3.zero) end
  return points
 end
 local rest=read(0,true)
 local result={step=0,change=0,contact=read(hit,false),rest=rest,at=0,limb="",drift={}}
 local last,prev=rest,rest
 for i=0,math.ceil(duration*50)+1 do
  local t=i/(duration*50)
  local now=if t>=1 then rest else read(t,false)
  for k,p in pairs(now) do
   local dist=(p-last[k]).Magnitude
   if dist>result.step then result.step=dist result.at=math.min(1,t) result.limb=k end
   result.change=math.max(result.change,((p-last[k])-(last[k]-prev[k])).Magnitude)
   result.drift[k]=math.max(result.drift[k] or 0,(p-rest[k]).Magnitude)
  end
  prev,last=last,now
 end
 return result
end
-- Quick End
-- Remove our contribution before the Animator runs.
-- Blend once into its new result.
local active,background,resting,groups={},{},{},{}
local Player={}
Player.__index=Player

local function restore(player)
 for _,state in ipairs(player.states) do
  local joint=state.track.joint
  if state.written and joint.Parent and joint.Transform==state.written then
   joint.Transform=state.base
  end
  state.written=nil
 end
end
function Player:stop()
 if not self.running then return end
 self.running=false
-- Quick Start
 if self.sourceClip and self.sourceClip.latest==self then self.sourceClip.latest=nil end
 self.sourceClip=nil
-- Quick End
 local g=self.group
 if self==g.gait then g.gait=nil elseif self==g.idle then g.idle=nil else g.clips[self]=nil end
 if not g.idle and not g.gait and not next(g.clips) then
  g.before:Disconnect()
  g.after:Disconnect()
  groups[g.rig]=nil
 end
 restore(self)
 for _,state in ipairs(self.states) do
  local j=state.track.joint
  if self.owner[j]==self then self.owner[j]=nil end
 end
end
local function ramp(x)
 x=math.clamp(x,0,1)
 return x*x*(3-2*x)
end
local function attached(s)
 local j=s.joint
 if s.motor then return j.Part0==s.parent and j.Part1==s.part end
 local a,b=j.Attachment0,j.Attachment1
 return a and b and a.Parent==s.parent and b.Parent==s.part and j.IsKinematic~=false
end
local function connected(clip)
 if not clip.rig.Parent then return false end
 for _,s in ipairs(clip.tracks) do
  if not s.joint.Parent or s.part.Parent~=clip.rig or s.parent.Parent~=clip.rig or s.joint.Enabled==false or not attached(s) then return false end
 end
 return true
end
-- Order layers explicitly. Idle, gait, then actions.
-- Keep the original pose for independent release.
local function groupFor(rig,rs)
 local g=groups[rig]
 if g then return g end
 g={rig=rig,clips={},bases={}}
 groups[rig]=g
 g.before=rs.PreAnimation:Connect(function()
  for player in pairs(g.clips) do restore(player) end
  if g.gait then restore(g.gait) end
  if g.idle then restore(g.idle) end
 end)
 g.after=rs.PreSimulation:Connect(function(dt)
  table.clear(g.bases)
  if g.idle then g.idle.step(dt) end
  if g.gait then g.gait.step(dt) end
  for player in pairs(g.clips) do player.step(dt) end
 end)
 return g
end
local function start(self,duration,options,driver,idle)
 assert(finite(duration) and duration>0,"Duration must be positive seconds")
 local rs=game:GetService("RunService")
 assert(rs:IsClient(),"Start character motion on each viewing client")
 assert(connected(self),"Motion target removed or inactive")
 local opt=options or {}
 local fade=opt.fade
 if fade==nil then fade=if self.fadeFraction then math.min(.24,duration*self.fadeFraction) else math.min(.085,duration*.1) end
 local weight=opt.weight or 1
 local offset=opt.offset or 0
 assert(finite(fade) and fade>=0 and finite(weight) and weight>=0 and weight<=1 and finite(offset) and offset>=0,"Invalid playback options")
 local looping=driver~=nil or opt.looped==true
 local owner=if idle then resting elseif driver then background else active
 local hum=self.rig:FindFirstChildOfClass("Humanoid")
 local player=setmetatable({running=true,time=0,cycles=0,states={},owner=owner},Player)
 -- An expired cue must leave newer actions alone.
 local beat=opt.firstBeat
 assert(beat==nil or (not looping and finite(beat) and beat>0 and beat<1),"firstBeat needs a fraction inside a one-shot")
 if not looping and offset>=duration then player.running=false return player end
 -- Keep some anticipation on late cues.
 -- Hit timing stays with the game.
 local elapsed,rate=offset,1
 if beat and offset>0 then
  elapsed=math.min(offset,duration*math.min(.08,beat*.25))
  rate=math.min(1.85,(duration-elapsed)/(duration-offset))
 end
 player.rate=rate
-- Quick Start
 -- Crossfade shared joints and release any outgoing limb the next move omits.
 local entering,release
 if self.quick and not driver and not idle and offset==0 and weight==1 and fade>0 then
  local replaced,used={},{}
  for _,track in ipairs(self.tracks) do
   local prev=owner[track.joint]
   used[track.joint]=true
   if prev and prev.quick then replaced[prev]=true end
  end
  for prev in pairs(replaced) do
   entering=entering or {}
   for _,state in ipairs(prev.states) do
    local j=state.track.joint
    if owner[j]==prev and state.last then
     if used[j] then entering[j]=state.last
     else
      release=release or {}
      table.insert(release,{track=state.track,from=state.last,last=state.last})
     end
    end
   end
  end
 end
 player.quick=self.quick
-- Quick End
 for _,track in ipairs(self.tracks) do
  local j=track.joint
  if owner[j] then owner[j]:stop() end
  owner[j]=player
  table.insert(player.states,{track=track})
 end
-- Quick Start
 if release then
  for _,state in ipairs(release) do
   local j=state.track.joint
   if not owner[j] then
    owner[j]=player
    table.insert(player.states,state)
   end
  end
 end
-- Quick End
 if idle then
  local g=groups[self.rig]
  if g and g.idle then g.idle:stop() end
 end
 local group=groupFor(self.rig,rs)
 player.group=group
 if idle then group.idle=player
 elseif driver then group.gait=player
 else group.clips[player]=true end
 player.step=function(dt)
  if not player.running then return end
  if (hum and (not hum.Parent or hum.Health<=0)) or not connected(self) or (elapsed>=duration and not looping) then player:stop() return end
  local u,scale,arms=elapsed/duration,1,nil
  if driver then u,scale,arms=driver(dt,u) end
  local loops=math.floor(u)
  local t=looping and u-loops or u
  player.time=t
  player.cycles=loops
  local w=weight
  if fade>0 then w*=ramp((looping and elapsed or math.min(elapsed,duration-elapsed))/fade) end
  player.weight=w*scale
  for _,state in ipairs(player.states) do
   local track=state.track
   local j=track.joint
   local strength=w*(if track.arm and arms then arms else scale)
-- Quick Start
   if state.from then
    -- Usually an R15 leg. Return to the current walk or idle pose, never to a fixed pose.
    local span=math.min(.15,duration*.44)
    if owner[j]==player then
     if elapsed>=span or not j.Parent or not attached(track) then
      owner[j]=nil
      state.last=nil
     else
      local current=j.Transform
      state.base=group.bases[j] or current
      j.Transform=state.from:Lerp(current,ramp(elapsed/span))
      state.written=j.Transform
      state.last=state.written
     end
    end
    continue
   end
   if entering and elapsed>=math.min(.12,duration*self.contact*.79) then entering=nil end
   if entering and entering[j] then
    local current=j.Transform
    local v=track.sample(t)
    if track.layer=="torso" then v=current*v
    elseif track.layer=="hip" then v=v*current end
    state.base=group.bases[j] or current
    j.Transform=entering[j]:Lerp(v,ramp(elapsed/math.min(.12,duration*self.contact*.79)))
    state.written=j.Transform
    state.last=state.written
    continue
   end
-- Quick End
   if strength>0 then
    local v=track.sample(t)
    local current=j.Transform
    if driver and not group.bases[j] then group.bases[j]=current end
    if track.layer=="torso" then v=current*v
    elseif track.layer=="hip" then v=v*current end
    state.base=group.bases[j] or current
    j.Transform=if strength==1 then v else current:Lerp(v,strength)
    state.written=j.Transform
   end
-- Quick Start
   if self.quick then state.last=state.written end
-- Quick End
  end
  elapsed+=math.max(0,dt)*rate
 end
-- Quick Start
 -- Let the owner stop this replay without affecting a later clip on the same rig.
 player.sourceClip=self
 self.latest=player
-- Quick End
 return player
end
-- Quick Start
function Clip:stop()
 local current=self.latest
 if current then current:stop() end
end
-- Quick End
function Clip:play(duration,options)
-- Quick Start
 if duration==nil and self.quick then duration=self.duration end
-- Quick End
 return start(self,duration,options,nil)
end
local function grounded(hum)
 if not hum or not hum.Parent then return true end
 local state=hum:GetState().Name
 return state=="Running" or state=="RunningNoPhysics" or state=="Landed"
end
-- Fade idle out during movement and in air.
function Clip:idle(seconds,options)
 assert(not self.stride,"Use follow for locomotion")
 local root=assert(self.rig:FindFirstChild("HumanoidRootPart"),"Idle needs a HumanoidRootPart")
 local hum=self.rig:FindFirstChildOfClass("Humanoid")
 local last,mix,rest=root.Position,0,0
 return start(self,seconds,options,function(dt,t)
  local p=root.Position
  local d=p-last
  last=p
  local ground=root.Anchored or grounded(hum)
  local still=ground and d:Dot(d)<=(.28*dt)^2
  rest=if still then rest+dt else 0
  mix=math.clamp(mix+(if rest>.12 then 4 elseif ground then -2.8 else -6)*dt,0,1)
  return t,ramp(mix)
 end,true)
end

-- Release to Roblox for idle, air and strafing.
function Clip:follow(options)
 assert(self.stride,"follow needs a gait")
 local root=self.root
 local hum=self.rig:FindFirstChildOfClass("Humanoid")
 local last,cycles,mix,priorDt,arms=root.Position,0,0,0,0
 local priorOdd,correction,age=false,0,0
 return start(self,1,options,function(dt)
  local cf=root.CFrame
  local d=cf:VectorToObjectSpace(cf.Position-last)
  last=cf.Position
  local forward=-d.Z
  local interval=if priorDt>0 then priorDt else dt
  priorDt=dt
  local moving=dt>0 and forward>math.max(interval*.08,math.abs(d.X)*1.25) and forward<=self.stride*math.min(.45,interval*4.5+.024)
  local ground=grounded(hum)
  moving=moving and ground
  local lead=0
  if moving then
   cycles+=forward/self.stride
   -- Predict the next physics step without accumulating error.
   local speed=math.max(0,-cf:VectorToObjectSpace(root.AssemblyLinearVelocity).Z)
   -- At 120 Hz, odd counts of 240 Hz ticks can alternate step lengths.
   -- Learn the phase from travel. Predict at most one tick.
   -- Forget the lead on mismatch.
   local ticks=dt*240
   local odd=math.abs(ticks%2-1)<.001
   age+=dt
   if age>.4 then correction=0 end
   if priorOdd then
    local diff=if speed>1 then (interval-forward/speed)*240 else 0
    correction=if math.abs(math.abs(diff)-1)<.20 then math.sign(diff) else 0
    age=0
   end
   priorOdd=odd
   local step=if odd then dt+correction/240 else dt
   lead=math.min(.24,step*speed/self.stride)
  else
   priorOdd,correction=false,0
  end
  mix=math.clamp(mix+(moving and 1 or -1)*dt*9,0,1)
  arms=math.clamp(arms+(if moving then 3.5 elseif ground then -3.5 else -6)*dt,0,1)
  return cycles+lead,ramp(mix),ramp(arms)
 end)
end

-- Raycasts, damage and physical collision stay under game control. This is visual scenery only.
local Rigid={}
Rigid.__index=Rigid
local playing={}
local function sampledFrame(v,scale)
 assert(dense(v,12) and #v==12,"Bad rigid frame")
 for _,x in ipairs(v) do assert(finite(x) and math.abs(x)<=1e5,"Invalid sample value") end
 local m=CFrame.new(v[1]*scale,v[2]*scale,v[3]*scale,table.unpack(v,4,12))
 local a,b,c=m.XVector,m.YVector,m.ZVector
 assert((a:Cross(b)-c).Magnitude<.002 and math.abs(a.Magnitude-1)<.002 and math.abs(b.Magnitude-1)<.002 and math.abs(a:Dot(b))<.002,"Bad rigid rotation")
 return m
end
-- Read a compact offset once, shared across parts. The third row follows from
-- the cross product. Correct only the small roundoff from the export.
local function offsetFrame(v,scale)
 assert(dense(v,9) and #v==9,"Bad offset sample")
 for i,x in ipairs(v) do
  assert(finite(x) and x%1==0 and math.abs(x)<=(if i<=3 then 1e11 else 1001000),"Invalid packed offset")
 end
 local x=Vector3.new(v[4],v[5],v[6])/1e6
 local y=Vector3.new(v[7],v[8],v[9])/1e6
 assert(math.abs(x.Magnitude-1)<.001 and math.abs(y.Magnitude-1)<.001 and math.abs(x:Dot(y))<.001,"Bad offset rotation")
 x=x.Unit
 local z=x:Cross(y).Unit
 y=z:Cross(x)
 local s=scale/1e6
 return CFrame.new(v[1]*s,v[2]*s,v[3]*s,x.X,x.Y,x.Z,y.X,y.Y,y.Z,z.X,z.Y,z.Z)
end

-- A blade's center travels on an arc, not the chord between the samples.
-- Follow the screw axis of each relative pose, linearly along the axis.
local function segment(a,b)
 local delta=a:ToObjectSpace(b)
 local axis,angle=delta:ToAxisAngle()
 if angle>math.pi then axis=-axis angle=2*math.pi-angle end
 if not finite(angle) or angle<.01 or delta.Position.Magnitude<1e-7 then return nil end
 if not (axis.Magnitude>.99 and axis.Magnitude<1.01) then return nil end
 axis=axis.Unit
 local d=delta.Position
 local slide=axis*axis:Dot(d)
 local center=(d-slide+axis:Cross(d)/math.tan(angle*.5))*.5
 return {axis=axis,angle=angle,slide=slide,center=center}
end
local function between(group,i,u)
 local a,b=group.keys[i],group.keys[i+1]
 if u<=0 or a==b then return a end
 if u>=1 then return b end
 local s=group.segments[i]
 if not s then return a:Lerp(b,u) end
 local r=CFrame.fromAxisAngle(s.axis,u*s.angle)
 return a*(r+(s.center-r:VectorToWorldSpace(s.center)+s.slide*u))
end

local function still(part,model)
 return part.Parent==model and part.Anchored and not part.CanCollide and not part.CanTouch
end
function Motion.fromBlender(model)
 local source=model:FindFirstChild("RebirthAction")
 assert(source and source:IsA("StringValue") and #source.Value<=45056,"Expected model exported with Blender motion")
 local d=game:GetService("HttpService"):JSONDecode(source.Value)
 local n,fps=d.frames,d.fps
 local indexed=d.version==2
 assert((indexed or d.version==1) and finite(n) and n>=2 and n<=241 and n%1==0 and finite(fps) and fps>0 and fps<=240 and (n-1)/fps<=30,"Invalid clip length")
 assert(dense(d.pieces,40) and n*#d.pieces<=1200,"Too many sample points")
 local parts,tracks={},{}
 local missing=0
 for _,p in ipairs(model:GetChildren()) do
  if p:IsA("BasePart") then
   assert(not parts[p.Name],"Ambiguous part name")
   parts[p.Name]=p
  end
 end
 local factor,origin
 for _,item in ipairs(d.pieces) do
  local part=parts[item.name]
  assert(part and still(part,model),"Keep animated pieces anchored with CanCollide and CanTouch off")
  parts[item.name]=nil
  if part:IsA("MeshPart") then
   -- A local preview can keep its transforms and lose its vertices in Play.
   local supported,empty=pcall(function() return part.MeshContent.SourceType==Enum.ContentSourceType.None end)
   if supported and empty and part.MeshId=="" then missing+=1 end
  end
  assert(dense(item.size,3) and #item.size==3 and dense(item.keys,n) and #item.keys==n,"Incomplete piece")
  local sz=Vector3.new(table.unpack(item.size))
  local k=part.Size.Magnitude/sz.Magnitude
  assert(finite(k) and k>0 and k<1e5,"Bad scale")
  if not factor or sz.Magnitude>factor[1] then factor={sz.Magnitude,k} end
  table.insert(tracks,{piece=part,item=item,sz=sz})
 end
 assert(next(parts)==nil,"Unexpected extra piece in the model")
 local scale=factor[2]
 local shared,spans,lookup={},{},{}
 if indexed then
  assert(dense(d.samples,n*#tracks),"Missing offset table")
  for i,v in ipairs(d.samples) do shared[i]=offsetFrame(v,scale) end
 end
 for _,track in ipairs(tracks) do
  local item=track.item
  local part=track.piece
  local rest=sampledFrame(item.rest,scale)
  local goal=part.CFrame*rest:Inverse()
  if not origin then origin=goal end
  local tol=.015+.0003*math.max(part.Size.Magnitude,rest.Position.Magnitude)
  assert((part.Size-track.sz*scale).Magnitude<=tol and (goal.Position-origin.Position).Magnitude<=tol and goal.RightVector:Dot(origin.RightVector)>.9999 and goal.UpVector:Dot(origin.UpVector)>.9999,"An animated piece moved from its exported bind pose")
  local id
  if indexed then
   for _,v in ipairs(item.keys) do assert(type(v)=="number" and shared[v],"Bad offset reference") end
   id=table.concat(item.keys,",")
  end
  local span=id and lookup[id]
  if not span then
   span={keys={},segments={}}
   for i,v in ipairs(item.keys) do
    local key=if indexed then shared[v] else sampledFrame(v,scale)
    span.keys[i]=key
    if i>1 then span.segments[i-1]=segment(span.keys[i-1],key) end
   end
   table.insert(spans,span)
   if id then lookup[id]=span end
  end
  track.motion=span
  track.rest=rest
  track.home=part.CFrame
  track.item=nil
 end
 if missing>0 then warn("RebirthMotion: "..missing.." pieces have no mesh content. Verify the saved meshes in a new Play session.") end
 return setmetatable({model=model,missingMeshes=missing,origin=origin,tracks=tracks,spans=spans,fps=fps,count=n,duration=(n-1)/fps},Rigid)
end
function Rigid:seek(seconds,origin)
 assert(finite(seconds),"Invalid clip time")
 local u=math.clamp(seconds*self.fps,0,self.count-1)
 local i=math.min(math.floor(u)+1,self.count-1)
 local w=u-(i-1)
 local g=origin or self.origin
 for _,motion in ipairs(self.spans) do motion.current=g*between(motion,i,w) end
 for _,track in ipairs(self.tracks) do
  track.piece.CFrame=track.motion.current*track.rest
  track.written=track.piece.CFrame
 end
end
function Rigid:reset()
 for _,tr in ipairs(self.tracks) do
  if tr.written and tr.piece.Parent==self.model and tr.piece.CFrame==tr.written then tr.piece.CFrame=tr.home end
  tr.written=nil
 end
end
function Rigid:play(options)
 local rs=game:GetService("RunService")
 assert(rs:IsClient(),"Play Blender scenery on each viewing client")
 local opt,clip=options or {},self
 local speed,elapsed=opt.speed or 1,opt.offset or 0
 assert(finite(speed) and speed>0 and speed<=8 and finite(elapsed) and elapsed>=0,"Invalid clip speed or offset")
 if playing[self.model] then playing[self.model]:stop() end
 local p={running=true,time=0}
 function p:finish()
  self.running=false
  self.conn:Disconnect()
 end
 function p:stop()
  if self.stopped then return end
  self.stopped=true
  self:finish()
  clip:reset()
  if playing[clip.model]==self then playing[clip.model]=nil end
 end
 playing[self.model]=p
 p.conn=rs.PreSimulation:Connect(function(dt)
  if not p.running then return end
  if not clip.model.Parent then p:stop() return end
  if elapsed>=clip.duration and not opt.looped and p.time==clip.duration then p:finish() return end
  for _,t in ipairs(clip.tracks) do
   if not still(t.piece,clip.model) then p:stop() return end
  end
  p.time=if opt.looped then elapsed%clip.duration else math.min(elapsed,clip.duration)
  clip:seek(p.time)
  elapsed+=dt*speed
 end)
 return p
end

return Motion
