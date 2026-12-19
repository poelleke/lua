local API = require("api")
local SCRIPT_DIR = os.getenv("USERPROFILE") .. "\\MemoryError\\Lua_Scripts\\Fates_Colossi_Rewrite"
package.path = package.path .. ";" .. SCRIPT_DIR .. "\\?.lua"
package.loaded["GUI"], package.loaded["Data"] = nil, nil
local GUI, Data = require("GUI"), require("Data")

local STATE = { STOPPED="Stopped", START="Start", CHECK="Checking", COLOSSUS="Colossus_remnants", RETURN="Return_teleport", ENDING="Ending" }
for _, mural in ipairs({"Unicorn","Wolf","Bat","Tree","Fox","Millipede","Spider"}) do
    STATE[mural:upper()] = mural .. "_mural"
end
local CODE_MURAL, MURAL_CODE = Data.MuralByCode, {}
for code, mural in pairs(CODE_MURAL) do MURAL_CODE[mural] = code end

local state, phase, paused = STATE.STOPPED, "idle", false
local stats = { stoneLocate="—", completedRuns=0 }
local startedAt, xpStart, xpStartAt = nil, nil, nil
local completedRuns, runCompletePending = 0, false
local phaseAt, lastLog, lastChargeLog = 0, nil, nil
local mural, routePlan, routeSteps, routeIndex, afterIndex
local objectKey, objectPhase, objectAt, objectSawAnim, objectIdleAt
local walkOwner, walkGoal, walkRouteTargets, walkRouteIndex
local walkDiagAt, walkDiagKey = 0, nil
local mobilityNext, mobilityAt, mobilityX, mobilityY = "Surge", 0, nil, nil
local teleportOrigin, teleportAttempts, teleportDelay = nil, 0, 0
local canoeOrigin, canoeX, canoeY = nil, nil, nil
local chargeBeforeAction, chargeLast, chargeProgressAt, lastHarvestAt
local depositBefore, depositLast, depositProgressAt
local excalLastUse, healLastAction, foodLastUse = nil, 0, 0

local function Now() return (tonumber(API.SystemTime()) or 0) / 1000 end
local function Log(msg, key)
    if key and lastLog == key then return end
    lastLog = key
    print("[Fates of the Colossi] " .. tostring(msg))
    pcall(function() API.logInfo(tostring(msg)) end)
end
local function End(msg)
    if msg then Log(msg) end
    state, phase, paused = STATE.STOPPED, "idle", false
    Log("State -> Ending")
end
local function SetState(nextState)
    state, phase, phaseAt = nextState, "start", Now()
    lastLog, objectKey, objectPhase = nil, nil, "approach"
    walkOwner, walkGoal, walkRouteTargets, walkRouteIndex = nil, nil, nil, nil
    walkDiagAt, walkDiagKey = 0, nil
    routePlan, routeSteps, routeIndex, afterIndex = nil, nil, 1, 1
    chargeBeforeAction, chargeLast, chargeProgressAt, lastHarvestAt = nil, nil, nil, nil
    Log("State -> " .. nextState)
end

local function PlayerPos()
    local ok, p = pcall(function() return API.PlayerCoordfloat() end)
    if (not ok or not p) then ok, p = pcall(function() return API.PlayerCoord() end) end
    return ok and p or nil
end
local function TileDistance(a,b)
    if not a or not b or not tonumber(a.x) or not tonumber(a.y) or not tonumber(b.x) or not tonumber(b.y) then return nil end
    return math.max(math.abs(a.x-b.x), math.abs(a.y-b.y))
end
local function Where(p)
    if not p then return nil end
    for name, area in pairs(Data.Areas or {}) do
        if p.x >= area.x1 and p.x <= area.x2 and p.y >= area.y1 and p.y <= area.y2 then return name end
    end
    return nil
end
local function Charge()
    local ok, value = pcall(function() return tonumber(API.GetVarbitValue(Data.MemoryStone.ChargeVarbit)) end)
    return ok and value or nil
end
local function TargetMural()
    local ok, code = pcall(function() return tonumber(API.GetVarbitValue(Data.MemoryStone.MuralVarbit)) end)
    if not ok then return nil end
    return CODE_MURAL[code], code
end
local function Animating()
    local ok, name = pcall(function() return API.ReadLPNameP() end)
    if not ok or not name then return nil end
    local good, value = pcall(function() return API.IsPlayerAnimating_(name,1) end)
    return good and value == true or (good and false or nil)
end
local function Moving()
    local ok, name = pcall(function() return API.ReadLPNameP() end)
    if not ok or not name then return nil end
    local good, value = pcall(function() return API.IsPlayerMoving_(name) end)
    return good and value == true or (good and false or nil)
end

-- One inventory/equipment read supplies the GUI and both healing checks.
local function RefreshStats()
    local hpOk,hp = pcall(function() return tonumber(API.GetHP_()) end)
    local maxOk,hpMax = pcall(function() return tonumber(API.GetHPMax_()) end)
    local pctOk,hpPct = pcall(function() return tonumber(API.GetHPrecent()) end)
    stats.hpMax = maxOk and hpMax or nil
    stats.hpPercent = pctOk and hpPct or (hpOk and maxOk and hpMax > 0 and hp*100/hpMax or nil)
    stats.hp = hpOk and hp or (stats.hpPercent and stats.hpMax and math.floor(stats.hpPercent*stats.hpMax/100+0.5) or nil)

    local invOk, inv = pcall(function() return Inventory:GetItems() end)
    local eqOk, eq = pcall(function() return Equipment:GetItems() end)
    inv, eq = invOk and inv or {}, eqOk and eq or {}
    local stoneOk,hasStone=pcall(function() return Inventory:Contains(Data.Items.MemoryStone) end)
    local invAmuletOk,invAmulet=pcall(function() return Inventory:Contains(Data.Items.StoneveinAmulet) end)
    local eqAmuletOk,eqAmulet=pcall(function() return Equipment:Contains(Data.Items.StoneveinAmulet) end)
    stats.hasStone=stoneOk and hasStone==true
    stats.hasAmulet=(invAmuletOk and invAmulet==true) or (eqAmuletOk and eqAmulet==true)
    stats.hasFood, stats.excaliburName = false, nil
    for _, item in ipairs(inv) do
        local name = string.lower(tostring(item.name or ""))
        local amount = tonumber(item.amount)
        if Data.Food.HealingByName[name] and (not amount or amount > 0) then stats.hasFood = true end
        if name == "enhanced excalibur" or name == "augmented enhanced excalibur" then stats.excaliburName = item.name end
    end
    if not stats.excaliburName then
        for _, item in ipairs(eq) do
            local name = string.lower(tostring(item.name or ""))
            if name == "enhanced excalibur" or name == "augmented enhanced excalibur" then stats.excaliburName = item.name break end
        end
    end
    stats.hasEnhancedExcalibur = stats.excaliburName ~= nil

    local c = Charge()
    stats.stoneChargePercent = c and math.min(100, c / 10) or nil
    local chosen, code = TargetMural()
    stats.stoneLocate = chosen or (code and code > 0 and ("Unknown ("..code..")") or "—")

    local levelOk, level = pcall(function() return tonumber(API.GetSkillsTableSkill(50)) end)
    if levelOk then stats.level = level end
    local xpOk, xp = pcall(function() return tonumber(API.GetSkillXP("DIVINATION")) end)
    if xpOk and xp then
        stats.xp = xp
        local function XpAt(n)
            local total=0
            for i=1,n-1 do total=total+math.floor(i+300*2^(i/7)) end
            return math.floor(total/4)
        end
        local v=1
        while v<120 and xp>=XpAt(v+1) do v=v+1 end
        stats.virtualLevel=v
        if startedAt then
            if not xpStart then xpStart,xpStartAt=xp,Now() end
            local elapsed=Now()-xpStartAt
            if elapsed>3 then stats.xpPerHour=math.max(0,(xp-xpStart)*3600/elapsed) end
            local total=Now()-startedAt
            stats.runsPerHour=total>0 and completedRuns*3600/total or nil
        end
        local base,nextBase=XpAt(v),v<120 and XpAt(v+1) or XpAt(120)
        stats.progressPercent=v>=120 and 100 or math.max(0,math.min(100,(xp-base)*100/math.max(1,nextBase-base)))
        stats.timeToLevelSeconds=(v<120 and stats.xpPerHour and stats.xpPerHour>0) and math.max(0,(nextBase-xp)*3600/stats.xpPerHour) or nil
    end
    stats.completedRuns = completedRuns
end

local function FindObject(key)
    local def=Data.Objects[key]
    if not def then return nil end
    local types=def.types or { tonumber(def.type) or 12 }
    local function Search(ids)
        local ok,objects=pcall(function() return API.ReadAllObjectsArray(types,ids,{},-1) end)
        if not ok or not objects then return nil end
        local countOk,count=pcall(function() return #objects end)
        if not countOk then return nil end
        for index=1,count do
            local itemOk,obj=pcall(function() return objects[index] end)
            if itemOk and obj then
                local idOk,id=pcall(function() return tonumber(obj.Id) end)
                local nameOk,name=pcall(function() return tostring(obj.Name or "") end)
                if ((tonumber(def.id) or 0)>0 and idOk and id==tonumber(def.id))
                    or (def.name and nameOk and name:lower():find(def.name:lower(),1,true)) then
                    return obj
                end
            end
        end
        return nil
    end
    local id=tonumber(def.id) or 0
    if id>0 then
        local byId=Search({id})
        if byId then return byId end
    end
    -- Some murals are exposed with a different object ID; retry unfiltered
    -- and match the configured name, as the earlier working script did.
    return Search({})
end
local function ObjectPos(obj)
    if not obj then return nil end
    local ok,t=pcall(function() return obj.Tile_XYZ end)
    if ok and t and tonumber(t.x) and tonumber(t.y) then return FFPOINT.new(t.x,t.y,tonumber(t.z) or 0) end
    local x,y=tonumber(obj.TileX),tonumber(obj.TileY)
    if x and y then return FFPOINT.new(x/512,y/512,tonumber(obj.TileZ) and math.floor(obj.TileZ/512) or 0) end
    return nil
end

-- Plan once, then choose random 30-35 tile targets from that exact StarPath.
local function BuildWalkTargets(start,goal)
    local straightDistance=TileDistance(start,goal)
    Log("Planning route from player tile "..math.floor(start.x)..", "..math.floor(start.y)
        .." to "..math.floor(goal.x)..", "..math.floor(goal.y)
        .."; straight tile distance="..tostring(straightDistance)..".")
    local routeGoal=goal
    local ok,plan=pcall(function() return API.StarPathPlan(start,routeGoal,true) end)
    if not ok or not plan or plan.found~=true then
        local radius=math.max(1,tonumber(Data.Pathfinding.ApproachSearchRadius) or 3)
        local found=false
        for r=1,radius do
            for dx=-r,r do
                for dy=-r,r do
                    if math.max(math.abs(dx),math.abs(dy))==r then
                        local candidate=FFPOINT.new(goal.x+dx,goal.y+dy,goal.z or 0)
                        local canOk,reachable=pcall(function() return API.StarPathCanReach(candidate,true,0) end)
                        if canOk and reachable==true then
                            local planOk,candidatePlan=pcall(function() return API.StarPathPlan(start,candidate,true) end)
                            if planOk and candidatePlan and candidatePlan.found==true then
                                routeGoal,plan,found,ok=candidate,candidatePlan,true,true
                                Log("Exact goal is not walkable; selected API-verified approach tile "
                                    ..math.floor(candidate.x)..", "..math.floor(candidate.y)..".")
                                break
                            end
                        end
                    end
                end
                if found then break end
            end
            if found then break end
        end
        if not found then
            -- A distant goal can lie outside StarPathPlan's local scanned
            -- slice. StarPathFind uses the precomputed StarPath web for that
            -- case; keep its route points for the same 30-35 tile selection.
            local findOk,findPlan=pcall(function() return API.StarPathFind(goal,true) end)
            if findOk and findPlan and findPlan.found==true then
                routeGoal,plan,ok=goal,findPlan,true
                Log("Local StarPathPlan could not reach the goal; using StarPathFind's long-range route.")
            else
                local planError=tostring(plan and plan.report or plan)
                local findError=tostring(findPlan and findPlan.report or findPlan)
                return nil,"StarPathPlan failed: "..planError.."; StarPathFind failed: "..findError
            end
        end
    end
    if not ok or not plan or plan.found~=true then
        return nil,"StarPath did not return a complete route: "..tostring(plan and plan.report or plan)
    end

    Log("Route calculation result: found="..tostring(plan.found)
        ..", direct="..tostring(plan.direct)
        ..", cost="..tostring(plan.cost)
        ..", report="..tostring(plan.report)..".")

    local pathOk,path=pcall(function() return plan.path or plan.points end)
    local countOk,count=pcall(function() return #path end)
    if not pathOk or not countOk or type(count)~="number" or count<1 then
        return nil,"StarPath returned no readable path points."
    end
    Log("Route calculation returned "..tostring(count).." points; endpoint="
        ..math.floor(routeGoal.x)..", "..math.floor(routeGoal.y)
        .."; start-to-end straight distance="..tostring(TileDistance(start,routeGoal)).." tiles.")
    local max=tonumber(Data.Pathfinding.MaximumWaypointDistance) or 35
    local min=tonumber(Data.Pathfinding.MinimumWaypointDistance) or 30
    local targets,anchor,cursor={},start,1
    for _=1,count do
        local remaining=TileDistance(anchor,routeGoal)
        if not remaining then return nil,"Could not measure the planned StarPath." end
        if remaining<=max then break end
        local candidates={}
        -- Search all remaining points on the same StarPath; array index is not
        -- treated as distance. Keep only points 30-35 tiles from this anchor.
        for index=cursor,count-1 do
            local pointOk,point=pcall(function() return path[index] end)
            if pointOk and point then
                local distance=TileDistance(anchor,point)
                if distance and distance>=min and distance<=max then
                    candidates[#candidates+1]={index=index,point=point,distance=distance}
                end
            end
        end
        if #candidates==0 then
            return nil,"No remaining StarPath point is "..min.."-"..max
                .." tiles from the previous point while more than "..max.." tiles remain."
        end
        local selected=candidates[math.random(1,#candidates)]
        targets[#targets+1]=selected.point
        anchor,cursor=selected.point,selected.index+1
    end
    local remaining=TileDistance(anchor,routeGoal)
    if not remaining or remaining>max then
        return nil,"Could not divide the complete StarPath into points within "..max.." tiles."
    end
    targets[#targets+1]=routeGoal
    Log("StarPath route selected: "..count.." path points, "..(#targets-1).." intermediate targets, max "..max.." tiles.")
    local previous=start
    for index=1,#targets do
        Log("StarPath target "..index..": "..math.floor(targets[index].x)..", "
            ..math.floor(targets[index].y).." ("..tostring(TileDistance(previous,targets[index]))
            .." tiles from previous point).")
        previous=targets[index]
    end
    return targets
end

-- Walk each selected point in order, then walk the final leg to the destination.
local function WalkTo(goal,owner)
    -- StarPath route planning and waypoint distances must use the discrete
    -- server tile, matching the working Spider route test. PlayerCoordfloat()
    -- is the render position and can produce points that the tile walker
    -- rejects as out of range.
    local startOk,start=pcall(function() return API.PlayerCoord() end)
    if not startOk or not start then return false,"Could not read the player's tile coordinates." end
    local changed=walkOwner~=owner or not walkGoal or TileDistance(walkGoal,goal)~=0
    if changed then
        local targets,err=BuildWalkTargets(start,goal)
        if not targets then return false,err end
        walkOwner,walkGoal,walkRouteTargets,walkRouteIndex=owner,goal,targets,1
        Log("Walking "..owner.." along the selected StarPath ("..#targets.." targets).")
    end
    local target=walkRouteTargets and walkRouteTargets[walkRouteIndex]
    if not target then return false,"Selected StarPath route has no next point." end
    local targetKey=tostring(owner)..":"..tostring(walkRouteIndex)..":"
        ..tostring(math.floor(target.x))..":"..tostring(math.floor(target.y))
    if walkDiagKey~=targetKey then
        walkDiagKey,walkDiagAt=targetKey,Now()
        Log("Movement target "..tostring(walkRouteIndex).."/"..tostring(#walkRouteTargets)
            ..": player="..math.floor(start.x)..", "..math.floor(start.y)
            .." target="..math.floor(target.x)..", "..math.floor(target.y)
            .." distance="..tostring(TileDistance(start,target)).." tiles.")
    end

    if GUI.SurgeDiveEnabled() and TileDistance(start,target)>10 then
        local moved=mobilityX and TileDistance(start,FFPOINT.new(mobilityX,mobilityY,start.z or 0)) or 99
        if not mobilityAt or moved>=6 or Now()-mobilityAt>=3 then
            local dx,dy=target.x-start.x,target.y-start.y
            local span=math.max(math.abs(dx),math.abs(dy))
            local aim=FFPOINT.new(math.floor(start.x+dx/span*math.min(8,span)+0.5),math.floor(start.y+dy/span*math.min(8,span)+0.5),target.z or 0)
            local first,used=mobilityNext,false
            if first=="Surge" then
                local ok,v=pcall(function() return API.DoAction_Surge_Tile2(aim,2) end); used=ok and v==true
            else
                local ok,v=pcall(function() return API.DoAction_Dive_Tile2(aim,2,0) end); used=ok and v==true
            end
            if not used then
                if first=="Surge" then local ok,v=pcall(function() return API.DoAction_Dive_Tile2(aim,2,0) end); used=ok and v==true
                else local ok,v=pcall(function() return API.DoAction_Surge_Tile2(aim,2) end); used=ok and v==true end
            end
            if used then
                mobilityNext=first=="Surge" and "Dive" or "Surge"
                mobilityAt,mobilityX,mobilityY=Now(),start.x,start.y
                Log((mobilityNext=="Dive" and "Surge" or "Dive").." used toward the next selected path point.")
                return false
            end
        end
    end

    local ok,arrived=pcall(function() return API.StarPathWalker(target) end)
    RefreshStats()
    if not ok then
        return false,"StarPathWalker failed for target "..math.floor(target.x)..", "
            ..math.floor(target.y).." at distance "..tostring(TileDistance(start,target))
            .." tiles: "..tostring(arrived)
    end
    if arrived==true then
        walkDiagAt,walkDiagKey=0,nil
        if walkRouteIndex>=#walkRouteTargets then
            walkOwner,walkGoal,walkRouteTargets,walkRouteIndex=nil,nil,nil,nil
            return true
        end
        walkRouteIndex=walkRouteIndex+1
        Log("Reached a selected StarPath point for "..owner.."; continuing to point "..walkRouteIndex..".")
    elseif Now()-walkDiagAt>=2 then
        local posOk,current=pcall(function() return API.PlayerCoord() end)
        local currentText=posOk and current
            and (math.floor(current.x)..", "..math.floor(current.y)) or "unknown"
        local currentDistance=posOk and current and TileDistance(current,target) or nil
        Log("StarPathWalker has not arrived at target "..math.floor(target.x)..", "
            ..math.floor(target.y).."; player="..currentText
            ..", remaining="..tostring(currentDistance).." tiles, return="..tostring(arrived)..".")
        walkDiagAt=Now()
    end
    return false
end

local function Heal()
    local hp=tonumber(stats.hpPercent)
    if paused or (state==STATE.STOPPED or state==STATE.ENDING) or not hp then return false end
    local h=Data.Healing or {}
    local critical=hp<(tonumber(h.CriticalPercent) or 30)
    local now=Now()
    if now-healLastAction<(tonumber(h.ActionSettleSeconds) or 3) then return true end
    if hp>=(tonumber(h.TriggerPercent) or 50) then return false end
    local excalOnCooldown=true
    if stats.hasEnhancedExcalibur then
        local ok,cd=pcall(function() return API.DeBuffbar_GetIDstatus(tonumber(h.ExcaliburCooldownDebuffID),false) end)
        excalOnCooldown=not ok or not cd or cd.found==true
    end
    if not critical and GUI.EnhancedExcaliburEnabled and stats.excaliburName and not excalOnCooldown
       and (not excalLastUse or now-excalLastUse>=(tonumber(h.ExcaliburRetrySeconds) or 30)) then
        local ok,ab=pcall(function() return API.GetABs_name1(stats.excaliburName) end)
        if ok and ab then
            local sent,used=pcall(function() return API.DoAction_Ability_Direct(ab,1,API.OFF_ACT_GeneralInterface_route) end)
            if sent and used==true then
                excalLastUse,healLastAction=now,now
                Log("Enhanced Excalibur used at "..math.floor(hp).."% HP.")
                return true
            end
        end
    end
    if not critical and excalLastUse and now-excalLastUse<(tonumber(h.ExcaliburRetrySeconds) or 30) then return true end
    if GUI.FoodEnabled and stats.hasFood and now-foodLastUse>=(tonumber(h.FoodRetrySeconds) or 5) then
        local ok,ab=pcall(function() return API.GetABs_name1("Eat Food") end)
        if ok and ab then
            local sent,used=pcall(function() return API.DoAction_Ability_Direct(ab,1,API.OFF_ACT_GeneralInterface_route) end)
            if sent and used==true then
                foodLastUse,healLastAction=now,now
                Log("Eat Food used at "..math.floor(hp).."% HP.")
                return true
            end
        end
        return true
    end
    return GUI.FoodEnabled and stats.hasFood or false
end

local function ClickObject(key, obj)
    local def=Data.Objects[key]
    if not obj or not def then return false,"Object not found." end
    if def.action and not string.lower(tostring(obj.Action or "")):find(string.lower(def.action),1,true) then
        return false,"Expected action "..def.action.."; saw "..tostring(obj.Action)
    end
    local ok,clicked=pcall(function() return API.DoAction_Object_Direct(0x29,API.OFF_ACT_GeneralObject_route0,obj) end)
    if not ok or clicked~=true then return false,"Object action was rejected." end
    return true
end

local function ObjectStep(key)
    if objectKey~=key then objectKey,objectPhase,objectAt,objectSawAnim,objectIdleAt=key,"approach",Now(),false,nil end
    if objectPhase=="anim" then
        local anim=Animating()
        local moving=Moving()
        if anim==true or moving==true then
            objectSawAnim=true
            objectIdleAt=nil
        elseif objectSawAnim then
            objectIdleAt=objectIdleAt or Now()
        end
        if (objectSawAnim and objectIdleAt and Now()-objectIdleAt>=1.2)
            or (not objectSawAnim and Now()-objectAt>15) then
            objectKey,objectPhase=nil,"approach"
            objectIdleAt=nil
            if phase=="after_route" then
                afterIndex=afterIndex+1
                phase="after_route"
            elseif key=="RiverCrossing" and routePlan.mode=="canoe" then
                phase,phaseAt="river_delay",Now()
            else
                routeIndex=routeIndex+1
                phase="route"
            end
            Log("Route object complete: "..key..".")
            return true
        end
        if Now()-objectAt>90 then End("Timed out waiting for "..key.." action.") end
        return false
    end
    local obj=FindObject(key)
    local target=ObjectPos(obj) or Data.RouteTiles[key]
    local pos=PlayerPos()
    if not target then
        if Now()-objectAt>60 then End("Could not locate route object "..key.." or its route tile.") end
        Log("Waiting for route object "..key.." to load.","object-missing:"..key)
        return false
    end
    local d=TileDistance(pos,target)
    if not d then return false end
    if d>20 then
        local goal=FFPOINT.new(target.x,target.y,target.z or pos.z or 0)
        local arrived,err=WalkTo(goal,"route-"..key)
        if err then End("Could not walk to "..key..": "..err) end
        return false
    end
    if not obj then
        if Now()-objectAt>60 then End("At the known "..key.." tile but the object did not load.") end
        Log("Near "..key.." tile; waiting for its object to load.","object-near:"..key)
        return false
    end
    local ok,err=ClickObject(key,obj)
    if not ok then End(key..": "..err); return false end
    objectPhase,objectAt,objectSawAnim,objectIdleAt="anim",Now(),false,nil
    Log("Clicked "..key.." once; monitoring movement and animation.")
    return false
end

local function BeginReturn()
    teleportAttempts=0
    teleportDelay=math.random(tonumber(Data.Timing.ReturnTeleportDelayMinSeconds) or 3,
        tonumber(Data.Timing.ReturnTeleportDelayMaxSeconds) or 6)
    SetState(STATE.RETURN)
    phase,phaseAt="delay",Now()
    Log("Stone empty; waiting "..teleportDelay.." seconds before amulet teleport.")
end
local function StepReturn()
    if not stats.hasAmulet then End("Stonevein amulet is missing; cannot return to the Colossus."); return end
    if phase=="delay" then
        if Now()-phaseAt>=teleportDelay then phase,phaseAt="activate",Now() end
        return
    elseif phase=="activate" then
        local t=Data.Teleport
        local ok,used=pcall(function() return API.DoAction_Ability(t.AbilityName,1,API.OFF_ACT_GeneralInterface_route,true) end)
        if not ok or used~=true then End("Could not activate the Stonevein amulet."); return end
        phase,phaseAt="option",Now()
        Log("Amulet activated; waiting before option "..tostring(t.Option)..".")
        return
    elseif phase=="option" then
        local wait=teleportAttempts==0 and (tonumber(Data.Timing.TeleportOptionDelaySeconds) or 1.5)
            or (tonumber(Data.Timing.TeleportRetryOptionDelaySeconds) or 3)
        if Now()-phaseAt<wait then return end
        local ok,pressedKey=pcall(function() return API.KeyboardPress2(0x30+tonumber(Data.Teleport.Option),60,100) end)
        if not ok or pressedKey~=true then End("Could not press amulet option "..tostring(Data.Teleport.Option).."."); return end
        teleportAttempts=teleportAttempts+1
        teleportOrigin=PlayerPos()
        phase,phaseAt="wait",Now()
        Log("Pressed amulet option "..Data.Teleport.Option.." (attempt "..teleportAttempts.."/2).")
        return
    elseif phase=="wait" then
        local pos=PlayerPos()
        if pos and teleportOrigin and TileDistance(pos,teleportOrigin)>10 then
            if runCompletePending then completedRuns=completedRuns+1; runCompletePending=false end
            phase,phaseAt="settle",Now()
            Log("Colossus teleport arrived; waiting for the area to load.")
        elseif Now()-phaseAt>(teleportAttempts==1 and Data.Timing.TeleportTimeoutSeconds or Data.Timing.TeleportRetryTimeoutSeconds) then
            if teleportAttempts==1 then
                teleportDelay=math.random(Data.Timing.TeleportRetryDelayMinSeconds,Data.Timing.TeleportRetryDelayMaxSeconds)
                phase,phaseAt="delay",Now()
                Log("First amulet attempt failed; waiting "..teleportDelay.." seconds before retry.")
            else End("Amulet teleport failed twice.") end
        end
        return
    elseif phase=="settle" then
        if Now()-phaseAt>=(tonumber(Data.Timing.TeleportArrivalSettleSeconds) or 5) then SetState(STATE.CHECK) end
    end
end

local function StepColossus()
    local charge=Charge()
    if not charge then End("Could not read Memory stone charge."); return end
    stats.stoneChargePercent=math.min(100,charge/10)
    if charge>=Data.MemoryStone.FullCharge then
        local anim=Animating()
        if anim==true then return end
        local target,code=TargetMural()
        if not target then End("Stone is full but mural varbit "..tostring(code).." is unknown."); return end
        stats.stoneLocate=target
        SetState(STATE[target:upper()])
        Log("Stone full; mural varbit selects "..target..".")
        return
    end
    local pos=PlayerPos()
    local obj=FindObject("Colossus")
    local dest=ObjectPos(obj) or Data.Locations.Colossus
    if not pos or not dest then End("Colossus coordinates unavailable."); return end
    if Where(pos)~="Colossus" then
        local arrived,err=WalkTo(FFPOINT.new(dest.x,dest.y,dest.z or 0),"Colossus")
        if err then End("Could not reach Colossus: "..err) end
        return
    end
    if phase=="harvest" then
        local anim=Animating()
        if charge>(chargeLast or charge) then
            chargeLast,chargeProgressAt=charge,Now()
            if charge%10==0 then Log("Memory stone: "..charge.."/1000 ("..math.floor(charge/10).."%).","charge:"..charge) end
        end
        if GUI.TwoTickEnabled() and Now()-(lastHarvestAt or 0)>=1.2 and obj then
            local ok,err=ClickObject("Colossus",obj)
            if not ok then End("2-tick harvest action failed: "..err); return end
            lastHarvestAt=Now()
        end
        if charge>=Data.MemoryStone.FullCharge and anim==false then phase="approach"; return end
        if Now()-(chargeProgressAt or phaseAt)>90 then End("Colossus charge made no progress for 90 seconds.") end
        return
    end
    if not obj then
        if Now()-phaseAt>60 then End("Could not find Colossus remnants object.") end
        Log("Waiting for Colossus remnants object.","colossus-object")
        return
    end
    local objPos=ObjectPos(obj)
    if objPos and TileDistance(pos,objPos)>20 then
        local arrived,err=WalkTo(objPos,"Colossus")
        if err then End("Could not approach Colossus: "..err) end
        return
    end
    local ok,err=ClickObject("Colossus",obj)
    if not ok then End("Colossus: "..err); return end
    chargeBeforeAction,chargeLast,chargeProgressAt,lastHarvestAt=charge,charge,Now(),Now()
    phase,phaseAt="harvest",Now()
    Log("Harvest action sent once; waiting for animation and stone charge.")
end

local function BeginMural(name)
    mural=name
    routePlan=Data.MuralRoutes[name]
    if not routePlan then End("No route data for "..name.."."); return end
    if Where(PlayerPos())==name then
        phase="deposit"
        phaseAt=Now()
        Log("Already at "..name.."; skipping its travel route.")
        return
    end
    local route=routePlan.mode=="direct" and {} or Data.Routes[routePlan.route or "ToCanoe"]
    routeSteps=route or {}
    routeIndex,afterIndex=1,1
    phase=(routePlan.mode=="direct") and "final" or "route"
    objectKey,objectPhase=nil,"approach"
    Log("Mural route selected: "..name..".")
end

local function StepMural()
    local charge=Charge()
    if charge==nil then End("Could not read Memory stone charge at "..tostring(mural).."."); return end
    stats.stoneChargePercent=math.min(100,charge/10)
    if charge<=0 and phase~="deposit_start" and phase~="deposit_anim" and phase~="returning" then
        runCompletePending=true
        local where=Where(PlayerPos())
        if where=="Colossus" then SetState(STATE.COLOSSUS) else BeginReturn() end
        return
    end
    if phase=="start" then BeginMural(state:gsub("_mural$","")); return end
    if phase=="route" or phase=="after_route" then
        local list=phase=="route" and routeSteps or (routePlan.afterCanoe or {})
        local idx=phase=="route" and routeIndex or afterIndex
        if idx<=#list then ObjectStep(list[idx]); return end
        if phase=="route" then
            if routePlan.mode=="canoe" then phase="river_delay"; phaseAt=Now()
            else phase="final" end
        else phase="final" end
        return
    end
    if phase=="mural_wait" then
        if FindObject(mural) then
            phase,phaseAt="final",Now()
            Log("Mural object appeared in the object scan; checking its interaction range.")
        elseif Now()-phaseAt>60 then
            End("Reached the mural destination, but the mural object was not found: "..mural..".")
        else
            Log("At the mural destination; waiting for the mural object to appear.","mural-wait:"..mural)
        end
        return
    end
    if phase=="river_delay" then
        if Now()-phaseAt>=(tonumber(Data.Timing.RiverCrossingSettleSeconds) or 3) then phase="canoe_approach" end
        return
    end
    if phase=="canoe_approach" then
        local obj=FindObject("CanoeStation")
        local pos=PlayerPos()
        if not obj then if Now()-phaseAt>60 then End("Canoe station did not load.") end; return end
        local tile=ObjectPos(obj)
        local distance=tile and TileDistance(pos,tile) or tonumber(obj.Distance)
        if distance and distance>20 and tile then
            local arrived,err=WalkTo(tile,"CanoeStation")
            if err then End("Could not reach canoe station: "..err) end
        elseif distance and distance<=20 then
            local ok,used=ClickObject("CanoeStation",obj)
            if not ok then End("Canoe station: "..used); return end
            canoeOrigin=pos; canoeX,canoeY=tile and tile.x or nil,tile and tile.y or nil
            phase,phaseAt="canoe_arrive",Now()
            Log("Canoe interaction sent; waiting until player reaches station.")
        elseif Now()-phaseAt>60 then End("Could not approach canoe station.") end
        return
    end
    if phase=="canoe_arrive" then
        local pos=PlayerPos()
        local station=FindObject("CanoeStation")
        local distance=(pos and canoeX and canoeY) and TileDistance(pos,FFPOINT.new(canoeX,canoeY,pos.z or 0))
            or (station and tonumber(station.Distance) or nil)
        if distance and distance<=3 then
            phase,phaseAt="canoe_option",Now()
            Log("At canoe station; waiting before option "..routePlan.option..".")
        elseif Now()-phaseAt>60 then End("Player did not reach canoe station.") end
        return
    end
    if phase=="canoe_option" then
        if Now()-phaseAt<1.5 then return end
        local ok,key=pcall(function() return API.KeyboardPress2(0x30+tonumber(routePlan.option),60,100) end)
        if not ok or key~=true then End("Could not press canoe option "..tostring(routePlan.option).."."); return end
        canoeOrigin=PlayerPos()
        phase,phaseAt="canoe_travel",Now()
        Log("Pressed canoe option "..routePlan.option.."; waiting for arrival.")
        return
    end
    if phase=="canoe_travel" then
        local pos=PlayerPos()
        if pos and canoeOrigin and TileDistance(pos,canoeOrigin)>20 then
            phase,phaseAt="canoe_settle",Now()
            Log("Canoe arrival detected; waiting for area load.")
        elseif Now()-phaseAt>90 then End("Canoe travel timed out for "..mural..".") end
        return
    end
    if phase=="canoe_settle" then
        if Now()-phaseAt>=(tonumber(Data.Timing.CanoeArrivalSettleSeconds) or 5) then
            phase,afterIndex="after_route",1
            objectKey=nil
            Log("Area loaded; continuing "..mural.." route.")
        end
        return
    end
    if phase=="final" or phase=="deposit_approach" then
        local obj=FindObject(mural)
        local pos=PlayerPos()
        local tile=ObjectPos(obj) or Data.Locations[routePlan.destination]
        if not tile then End("No configured destination for "..mural.."."); return end
        local clickDistance=tonumber(Data.Pathfinding.MuralClickDistanceTiles) or 20
        local objectDistance=obj and tonumber(obj.Distance) or (obj and TileDistance(pos,tile))
        if obj and objectDistance and objectDistance<=clickDistance then
            phase,phaseAt="deposit",Now()
            Log(mural.." is in interaction range; preparing the deposit click.")
            return
        end
        if not pos then End("Could not read player coordinates near "..mural.." mural."); return end
        local goal=FFPOINT.new(tile.x,tile.y,tile.z or pos.z or 0)
        local arrived,err=WalkTo(goal,mural.."_mural")
        if err then End("Could not plan route to "..mural..": "..err)
        elseif arrived then
            if not obj then
                phase,phaseAt="mural_wait",Now()
                walkOwner,walkGoal,walkRouteTargets,walkRouteIndex=nil,nil,nil,nil
                Log("Reached the configured mural tile; waiting for the object scan before clicking.")
            else
                walkOwner,walkGoal,walkRouteTargets,walkRouteIndex=nil,nil,nil,nil
                Log("Reached the StarPath mural approach for "..mural.."; checking the object again.")
            end
        end
        return
    end
    if phase=="deposit" then
        local obj=FindObject(mural)
        if not obj then if Now()-phaseAt>60 then End("Mural object did not load: "..mural) end; return end
        local pos=PlayerPos()
        local tile=ObjectPos(obj)
        local distance=tonumber(obj.Distance) or (tile and TileDistance(pos,tile))
        if not distance then
            if Now()-phaseAt>15 then End("Could not read interaction distance to "..mural.." mural.") end
            return
        end
        if distance>(tonumber(Data.Pathfinding.MuralClickDistanceTiles) or 20) then
            phase="final"; walkOwner,walkGoal,walkRouteTargets,walkRouteIndex=nil,nil,nil,nil; return
        end
        local ok,err=ClickObject(mural,obj)
        if not ok then End("Deposit at "..mural.." failed: "..err); return end
        depositBefore,depositLast,depositProgressAt=charge,charge,Now()
        phase,phaseAt="deposit_start",Now()
        Log("Deposited once at "..mural.."; waiting for the stone to drain automatically.")
        return
    end
    if phase=="deposit_start" or phase=="deposit_anim" then
        local anim=Animating()
        if charge<depositBefore then
            phase,depositLast,depositProgressAt="deposit_drain",charge,Now()
            Log("Automatic stone draining started at "..math.floor(charge/10).."%.")
        elseif phase=="deposit_start" and anim==true then phase="deposit_anim"
        elseif phase=="deposit_anim" and anim==false then phase="deposit_drain"; depositProgressAt=Now()
        elseif Now()-phaseAt>30 then End("Mural deposit did not start; no repeat click sent.") end
        return
    end
    if phase=="deposit_drain" then
        if charge<depositLast then
            depositLast,depositProgressAt=charge,Now()
            Log("Memory stone drain: "..math.floor(charge/10).."%.","drain:"..charge)
        elseif Now()-depositProgressAt>30 and charge>0 then End("Stone draining stopped; no extra mural click sent.") end
    end
end

local function Step()
    if state==STATE.STOPPED or state==STATE.ENDING or paused then return end
    if state==STATE.START then
        local ok,level=pcall(function() return tonumber(API.GetSkillsTableSkill(50)) end)
        if not ok or not level then End("Could not read Divination level.")
        elseif level<Data.RequiredDivinationLevel then End("Divination level "..level.."; level 77 is required.")
        else Log("Divination level check passed: "..level.."."); SetState(STATE.CHECK) end
        return
    end
    if state==STATE.CHECK then
        if not stats.hasStone then End("Memory stone is missing from inventory."); return end
        if not stats.hasAmulet then End("Stonevein amulet is missing from inventory and equipment."); return end
        local charge=Charge()
        local pos=PlayerPos()
        local where=Where(pos)
        if charge==nil then End("Memory stone charge could not be read."); return end
        Log("Checking: location="..tostring(where or "unknown")..", charge="..charge.."/1000.")
        if not where then End("Player location is unknown; stopping safely."); return end
        if charge>=Data.MemoryStone.FullCharge then
            local target,code=TargetMural()
            if not target then End("Full stone has unknown mural varbit "..tostring(code).."."); return end
            stats.stoneLocate=target
            SetState(STATE[target:upper()])
        elseif where=="Colossus" then SetState(STATE.COLOSSUS)
        elseif MURAL_CODE[where] and charge>0 then
            mural=where
            SetState(STATE[where:upper()])
        elseif charge<=0 then
            runCompletePending=true
            BeginReturn()
        else End("Stone is partly charged at "..where.."; no safe task was inferred.") end
        return
    end
    if state==STATE.RETURN then StepReturn(); return end
    if state==STATE.COLOSSUS then StepColossus(); return end
    if state:match("_mural$") then StepMural(); return end
end

local function StartRun()
    math.randomseed(os.time()+math.floor(Now()*1000))
    completedRuns,runCompletePending=0,false
    startedAt,xpStart,xpStartAt=Now(),nil,nil
    stats.xpPerHour,stats.timeToLevelSeconds=nil,nil
    SetState(STATE.START)
end

ClearRender()
DrawImGui(function() RefreshStats(); GUI.Draw(paused and "Paused" or state,stats) end)
API.TurnOffMrHasselhoff(false)
API.SetDrawLogs(true)
API.SetDrawTrackedSkills(true)
API.ClearLog()

while API.Read_LoopyLoop() do
    if GUI.ExitPressed() then break end
    if GUI.StartPressed() and state==STATE.STOPPED then StartRun()
    elseif GUI.PausePressed() and state~=STATE.STOPPED then paused=true
    elseif GUI.ResumePressed() then paused=false
    elseif GUI.StopPressed() then End("Stopped by user.") end
    pcall(function() API.DoRandomEvents() end)
    RefreshStats()
    if not Heal() then Step() end
    API.RandomSleep2(100,100,100)
end
ClearRender()
