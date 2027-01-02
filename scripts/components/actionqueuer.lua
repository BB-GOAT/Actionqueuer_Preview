local GeoUtil = require("utils/geoutil")
local Image = require("widgets/image")
local headings = {[0] = true, [45] = false, [90] = false, [135] = true, [180] = true, [225] = false, [270] = false, [315] = true, [360] = true}
local easy_stack = {minisign_item = "structure", minisign_drawn = "structure", spidereggsack = "spiderden"}
local entity_morph = {spiderhole = "spiderhole_rock"}
local moving_target = {tumbleweed = true}
local beaver_work = {[ACTIONS.CHOP] = true, [ACTIONS.MINE] = true, [ACTIONS.DIG] = true, [ACTIONS.HAMMER] = true, [ACTIONS.REMOVELUNARBUILDUP] = true}
local deploy_spacing = {wall = 1, fence = 1, trap = 2, mine = 2, turf = 4, moonbutterfly = 4}
local drop_spacing = {trap = 2}
local unselectable_tags = {"DECOR", "FX", "INLIMBO", "NOCLICK", "player"}
local selection_thread_id = "actionqueue_selection_thread"
local action_thread_id = "actionqueue_action_thread"
local allowed_actions = {}
for _, category in pairs({"allclick", "leftclick", "rightclick", "single", "noworkdelay", "tools", "autocollect", "collect"}) do
    allowed_actions[category] = {}
end
local offsets = {}
for i, offset in pairs({{0,0},{0,1},{1,1},{1,0},{1,-1},{0,-1},{-1,-1},{-1,0},{-1,1}}) do
    offsets[i] = Point(offset[1] * 1.5, 0, offset[2] * 1.5)
end

local farm_grid = "3x3"

local farm_spacing = 4/3
local double_snake = false

local offsets_4x4 = {
    [0] = {x = 3, z = 3},
    [45] = {x = 1, z = 3},
    [90] = {x = -1, z = 3},
    [135] = {x = -1, z = 1},
    [180] = {x = -1, z = -1},
    [225] = {x = 1, z = -1},
    [270] = {x = 3, z = -1},
    [315] = {x = 3, z = 1},
    [360] = {x = 3, z = 3}}

local mod_cherrypick_fns = {}

local function DebugPrint(...)
    if TUNING.ACTION_QUEUE_DEBUG_MODE then print("[ActionQueue]", ...) end
end

local function AddAction(category, action, testfn)
    if type(category) ~= "string" or not allowed_actions[category] then
        DebugPrint("Category doesn't exist:", category)
        return
    end
    local action_ = type(action) == "string" and ACTIONS[action] or action
    if type(action_) ~= "table" or not action_.id then
        DebugPrint("Action doesn't exist:", action)
        return
    end
    if testfn ~= nil and testfn ~= true and type(testfn) ~= "function" then
        DebugPrint("testfn should be true, a function that returns a boolean, or nil:", testfn, "type:", type(testfn))
        return
    end
    local modifier = allowed_actions[category][action_] and (testfn and "modified" or "removed") or (testfn and "added")
    if not modifier then return end
    allowed_actions[category][action_] = testfn
    DebugPrint("Successfully", modifier, action_.id, "action in", category, "category.")
end

local function AddActionList(category, ...)
    for _, action in pairs({...}) do
        AddAction(category, action, true)
    end
end

local function RemoveActionList(category, ...)
    for _, action in pairs({...}) do
        AddAction(category, action)
    end
end

AddActionQueuerAction = AddAction
RemoveActionQueuerAction = AddAction
AddActionQueuerActionList = AddActionList
RemoveActionQueuerActionList = RemoveActionList

AddActionList("allclick", "CHOP", "MINE", "NET", "EAT")

AddAction("allclick", "ATTACK", function(target)
    return target:HasTag("wall")
end)

AddActionList("leftclick", "ADDFUEL", "ACTIVATE", "ADDWETFUEL", "CHECKTRAP", "COMBINESTACK", "COOK", "DECORATEVASE", "DIG", "DRAW", "DRY",
"FERTILIZE", "FILL", "GIVE", "HAUNT", "LOWER_SAIL_BOOST", "PLANT", "RAISE_SAIL", "REPAIR_LEAK", "SEW", "TAKEITEM", "UPGRADE",
"PLANTSOIL", "INTERACT_WITH", "ERASE_PAPER", "BOTTLE", "ADD_CARD_TO_DECK", "REMOVELUNARBUILDUP")

local function IsWinonaCatapult(target)
    return target ~= nil and target.prefab == "winona_catapult"
end

AddAction("single", "ACTIVATE", IsWinonaCatapult)

AddAction("leftclick", "HARVEST", function(target)
    return target.prefab ~= "birdcage"
end)
AddAction("leftclick", "HEAL", function(target)
    return target == ThePlayer or not target:HasTag("player")
end)
AddAction("leftclick", "PICKUP", function(target)
    return target.prefab ~= "trap" and target.prefab ~= "birdtrap"
       and not target:HasTag("mineactive") and not target:HasTag("minesprung")
end)
AddAction("leftclick", "SHAVE", function(target)
    return target:HasTag("brushable")
end)

AddAction("leftclick", "PLANTREGISTRY_RESEARCH", function(target)
    local equip_item = ThePlayer.replica.inventory:GetEquippedItem(EQUIPSLOTS.HEAD)
    return equip_item and (equip_item.prefab == "plantregistryhat" or equip_item.prefab == "nutrientsgoggleshat") and
           target.prefab ~= "farm_plant_randomseed"
end)

AddAction("leftclick", "FEED", function(target)
    return target.prefab == "wobysmall" or target.prefab == "wobybig" or target == ThePlayer or not target:HasTag("player")
end)

AddAction("leftclick", "READ", function(target)
    local active_item = ThePlayer.replica.inventory:GetActiveItem()
    return active_item and active_item.AnimState and active_item.AnimState:GetBuild() == "books" and
           target == ThePlayer
end)

local racks = {meatrack = true, meatrack_hermit = true, meatrack_hermit_multi = true}
local function RackAction(target, open)
    if not racks[target.prefab] then return false end
    if open and (target._aq_rummage_until or 0) > GetTime() then return false end
    local container = target.replica.container
    if not container then return false end
    local opened = open and container:IsOpenedBy(ThePlayer)
    for i = 1, container:GetNumSlots() do
        local item = container:GetItemInSlot(i)
        if (not item and not opened) or (item and not item:HasTag("dryable")) then return true end
    end
    return false
end

AddAction("leftclick", "STORE", function(target) return RackAction(target, false) end)
AddAction("leftclick", "RUMMAGE", function(target) return RackAction(target, true) end)

AddAction("leftclick", "TEACH", function(target)
    local active_item = ThePlayer.replica.inventory:GetActiveItem()
    return active_item and active_item:HasTag("mapspotrevealer") and
           target == ThePlayer
end)

AddAction("leftclick", "ADDCOMPOSTABLE", true)
AddAction("leftclick", "PICK", function(target)
    return target.prefab ~= "compostingbin" or (target._aq_pick_until or 0) <= GetTime()
end)

AddActionList("rightclick", "CASTSPELL", "COOK", "DIG", "DISMANTLE", "FEEDPLAYER", "HAMMER", "REPAIR", "RESETMINE", "TURNON",
"TURNOFF", "UNWRAP", "TAKEITEM", "POUR_WATER", "DEPLOY_TILEARRIVE", "OCEAN_TRAWLER_LOWER", "OCEAN_TRAWLER_RAISE",
"SCYTHE", "START_PUSHING", "DRAW_FROM_DECK")

local function PlantInteraction()
    if ThePlayer:HasTag("plantkin") then return true end
    local hat = ThePlayer.replica.inventory:GetEquippedItem(EQUIPSLOTS.HEAD)
    return hat and (hat.prefab == "plantregistryhat" or hat.prefab == "nutrientsgoggleshat")
end

AddAction("rightclick", "PICK", function(target)
    return target.prefab == "otterden" or PlantInteraction()
end)
AddAction("rightclick", "INTERACT_WITH", PlantInteraction)

AddAction("rightclick", "PICKUP", function(target)
    return target:HasTag("spider")
end)

AddAction("rightclick", "NABBAG", function(target)
    return target.prefab ~= "trap" and target.prefab ~= "birdtrap"
       and not target:HasTag("mineactive") and not target:HasTag("minesprung")
end)

AddActionList("single", "CASTSPELL", "DECORATEVASE", "REPAIR_LEAK")

AddActionList("noworkdelay", "ADDFUEL", "ADDWETFUEL", "CHOP", "COOK", "DIG", "DRY", "EAT", "FERTILIZE", "FILL", "HAMMER",
"HARVEST", "HEAL", "MINE", "PLANT", "REPAIR", "TERRAFORM", "ADDCOMPOSTABLE", "DEPLOY_TILEARRIVE", "PICKUP", "NABBAG",
"REMOVELUNARBUILDUP")

AddAction("noworkdelay", "GIVE", function(target)
    return target:HasTag("trader")
end)
AddAction("noworkdelay", "NET", function(target)
    return not ThePlayer.components.locomotor or not target:HasTag("butterfly")
end)

AddActionList("tools", "ATTACK", "CHOP", "DIG", "HAMMER", "MINE", "NET", "SCYTHE", "REMOVELUNARBUILDUP")

AddActionList("autocollect", "CHOP", "DIG", "HAMMER", "HARVEST", "MINE", "PICK", "PICKUP", "RESETMINE", "SCYTHE", "REMOVELUNARBUILDUP")
local function IsRepeatGiveTarget(target)
    return target.prefab ~= "mushroom_farm" and target.prefab ~= "moonbase" and not target:HasTag("gemsocket")
end

AddAction("autocollect", "GIVE", IsRepeatGiveTarget)

local function CanCollect(target)
    return not ( target:HasTag("INLIMBO") or target:HasTag("NOCLICK") or target:HasTag("irreplaceable") or target:HasTag("knockbackdelayinteraction") or
          target:HasTag("event_trigger") or target:HasTag("catchable") or target:HasTag("fire") or target:HasTag("light") or target:HasTag("spider") or
          target:HasTag("cursed") or target:HasTag("paired") or target:HasTag("bundle") or target:HasTag("heatrock") or target:HasTag("deploykititem") or
          target:HasTag("boatbuilder") or target:HasTag("singingshell") or target:HasTag("archive_lockbox") or target:HasTag("simplebook") or
          target:HasTag("donotautopick") ) and target:HasTag("_inventoryitem") and target.prefab ~= "amulet"
end

AddAction("collect", "PICKUP", CanCollect)

local function IsValidEntity(ent)
    return ent and ent.Transform and ent:IsValid() and not ent:HasTag("INLIMBO")
end

local function IsAlive(self)
    return not self.removed and not self.cancel_requested and self.inst == ThePlayer
        and self.inst:IsValid() and self.inst.components.playercontroller
        and not self.inst:HasTag("dead") and (not self.action_thread or self.ghost == self.inst:HasTag("playerghost"))
end

local function StopThread(task)
    if not task or type(task.co) ~= "thread" then return true end
    local state = coroutine.status(task.co)
    if state == "running" or state == "normal" then return false end
    if state == "suspended" then
        if KillThread then KillThread(task) else KillThreadsWithID(task.id) end
    end
    return true
end

local ActionQueuer = Class(function(self, inst)
    self.inst = inst
    self.selection_widget = Image("images/selection_square.xml", "selection_square.tex")
    self.selection_widget:Hide()
    self.clicked = false
    self.TL, self.TR, self.BL, self.BR = nil, nil, nil, nil

    self.cells = {}
    self.entries = {}
    self.mobile = {}
    self.grid = {}
    self.selected_ents = {}
    self.selection_thread = nil
    self.action_thread = nil
    self.action_delay = FRAMES * 3
    self.work_delay = FRAMES * 6
    self.color = {x = 1, y = 1, z = 1}
    self.deploy_on_grid = false
    self.auto_collect = false
    self.endless_deploy = false
    self.last_click = {time = 0}
    self.double_click_speed = 0.4
    self.double_click_range = 15
    self.AddAction = AddAction
    self.RemoveAction = AddAction
    self.AddActionList = AddActionList
    self.RemoveActionList = RemoveActionList
end)

local function IsHUDEntity()
    local ent = TheInput:GetWorldEntityUnderMouse()
    return ent and ent:HasTag("INLIMBO") or TheInput:GetHUDEntityUnderMouse()
end

local function CheckAllowedActions(category, action, target)
    local allowed_action = allowed_actions[category][action]
    return allowed_action and (allowed_action == true or allowed_action(target))
end

local function GetWorldPosition(x, y)
    local px, py, pz = TheSim:ProjectScreenPos(x, y)
    if px and pz then return Point(px, py or 0, pz) end
end

local function GetDeploySpacing(item)
    for key, spacing in pairs(deploy_spacing) do
        if item.prefab:find(key) or item:HasTag(key) then return spacing end
    end
    local spacing = item.replica.inventoryitem:DeploySpacingRadius()
    return spacing and spacing > 0 and spacing or 1
end

local function GetDropSpacing(item)
    for key, spacing in pairs(drop_spacing) do
        if item.prefab:find(key) or item:HasTag(key) then return spacing end
    end
    return 1
end

local function CompareDeploySpacing(item, spacing)
    return item and item.replica.inventoryitem and item.replica.inventoryitem.classified
       and item.replica.inventoryitem.classified.deployspacing:value() == spacing
end

local function GetHeadingDir()
    local heading = (TheCamera.heading or 0) % 360
    local nearest = math.floor((heading + 22.5) / 45) * 45
    if heading % 90 == 67.5 then nearest = nearest - 45 end
    return nearest, headings[nearest]
end

local function GetAccessibleTilePosition(pos)
    local ent_blockers = TheSim:FindEntities(pos.x, 0, pos.z, 4, {"blocker"})
    for _, offset in pairs(offsets) do
        local offset_pos = offset + pos
        for _, ent in pairs(ent_blockers) do
            local ent_radius = ent:GetPhysicsRadius(0) + 0.6
            if offset_pos:DistSq(ent:GetPosition()) < ent_radius * ent_radius then
                offset_pos = nil
                break
            end
        end
        if offset_pos then return offset_pos end
    end
    return nil
end

function ActionQueuer:SetDoubleSnake(bool)
    double_snake = bool
end

function ActionQueuer:SetFarmGrid(type)
    farm_grid = type
end

function ActionQueuer:SetToothTrapSpacing(num)
    deploy_spacing.trap = num
end

local function SuppressPlacer(self, ent)
    local placer = ent and ent.components and ent.components.placer
    if placer and not placer.disabled then
        self.placers[placer] = {value = placer.disabled}
        placer.disabled = true
    end
end

local function PositionJumped(x, z, time, nx, nz, now)
    local dx, dz = nx - x, nz - z
    local limit = 8 + 24 * math.max(0, now - time)
    return dx * dx + dz * dz > limit * limit
end

local function CheckJobPosition(self)
    local x, _, z = self.inst.Transform:GetWorldPosition()
    local now = GetTime()
    if self.job_time and PositionJumped(self.job_x, self.job_z, self.job_time, x, z, now) then
        self.stalled = true
        self.last_click = {time = 0}
        DebugPrint("Position changed during queue", self.job_x, self.job_z, x, z)
        return false
    end
    self.job_x, self.job_z, self.job_time = x, z, now
    return true
end

local function ControlsReady(inst, pc)
    if inst:HasTag("INLIMBO") or inst:HasTag("teleporting") then return false end
    if pc.IsEnabled then
        local enabled, limited = pc:IsEnabled()
        if not enabled and not limited then return false end
    end
    if pc.locomotor and pc.CanLocomote then return pc:CanLocomote() end
    return not pc.IsBusy or not pc:IsBusy()
end

local function StopJobMovement(self)
    local act = self.pending_action
    self.pending_action = nil
    if not act or self.inst ~= ThePlayer or not self.inst:IsValid() then return end
    local pc = self.inst.components.playercontroller
    local loco = self.inst.components.locomotor
    if not pc or pc.directwalking or not loco or loco.bufferedaction ~= act then return end
    loco:Stop()
    if loco.bufferedaction == act then loco:Clear() end
    if not pc.ismastersim and pc.RemoteStopWalking and not loco.bufferedaction and not pc.directwalking then
        pc:RemoteStopWalking()
    end
end

local function ReadyForJob(self, pc)
    if not IsAlive(self) or self.inst.components.playercontroller ~= pc or not CheckJobPosition(self) then
        return false
    end
    if ControlsReady(self.inst, pc) then return true end
    local item, hand, recipe = self:GetActiveItem(), self:GetEquippedItemInHand(), pc.placer_recipe
    local deadline = GetTime() + 2
    DebugPrint("Waiting for player control")
    repeat
        Sleep(self.action_delay)
        if not IsAlive(self) or self.inst.components.playercontroller ~= pc or not CheckJobPosition(self)
            or item ~= self:GetActiveItem() or hand ~= self:GetEquippedItemInHand() or recipe ~= pc.placer_recipe then
            return false
        end
        if ControlsReady(self.inst, pc) then return true end
    until GetTime() >= deadline
    return false
end

function ActionQueuer:BeginJob(fn, crafting)
    if self.action_thread or not IsAlive(self) then return false end
    self.ghost = self.inst:HasTag("playerghost")
    self.placers = {}
    self.failed = setmetatable({}, {__mode = "k"})
    self.budget = 0
    self.stalled = false
    local controller = self.inst.components.playercontroller
    SuppressPlacer(self, controller.placer)
    SuppressPlacer(self, controller.deployplacer)
    self.job_time = nil
    if not crafting then CheckJobPosition(self) end
    local job
    job = StartThread(function()
        if self.action_thread ~= job then return end
        if IsAlive(self) and (crafting or ReadyForJob(self, controller)) then
            self.inst:ClearBufferedAction()
            if IsAlive(self) then fn() end
        else
            self.stalled = true
        end
        if self.action_thread == job then self:FinishJob() end
    end, action_thread_id)
    self.action_thread = job
    return true
end

function ActionQueuer:FinishJob()
    local interrupted = not IsAlive(self)
    self.action_thread = nil
    StopJobMovement(self)
    self.cancel_requested, self.job_time = nil, nil
    self.auto_fishing = false
    self.failed, self.last_pickup_scan = nil, nil
    if self.beaver_hold then self:SetBeaverHold(nil) end
    if self.placers then
        for placer, previous in pairs(self.placers) do
            if placer.disabled == true then placer.disabled = previous.value end
        end
        self.placers = nil
    end
    if self.stalled or interrupted then self:ClearSelectedEntities() end
    self.stalled = false
end

function ActionQueuer:Step(cost)
    self.budget = (self.budget or 0) + cost
    if self.budget >= 64 then
        self.budget = 0
        Sleep(FRAMES)
    end
    return not self.stalled and IsAlive(self)
end

local function Moving(inst)
    return (inst.sg and inst.sg:HasStateTag("moving")) or inst:HasTag("moving")
end

local function Busy(inst)
    local pc = inst.components.playercontroller
    return not inst:HasTag("idle") or (pc and pc:IsDoingOrWorking())
end

local function WaitForAction(self, fast, track, delay, target, point)
    self.budget = 0
    local pc = self.inst.components.playercontroller
    local wait_until = track and not fast and pc and not pc.ismastersim and not pc.locomotor
        and (Moving(self.inst) or not Busy(self.inst)) and GetTime() + 0.5
    if delay then Sleep(delay) end
    local start, deadline, pos, best
    repeat
        Sleep(self.action_delay)
        if not IsAlive(self) or self.stalled or (self.job_time and not CheckJobPosition(self)) then
            self.stalled = true
            return false
        end
        if not Moving(self.inst) then
            if fast then return true end
            if Busy(self.inst) then
                wait_until = nil
            elseif not wait_until or GetTime() >= wait_until then
                return true
            end
            start, deadline, pos, best = nil, nil, nil, nil
        else
            if not start then
                start = GetTime()
                deadline = start + 120
            end
            if target and not IsValidEntity(target) then
                StopJobMovement(self)
                return true
            end
            if self.job_time and (target or point) then
                local x, _, z
                if target then x, _, z = target.Transform:GetWorldPosition() else x, z = point.x, point.z end
                local dx, dz = x - self.job_x, z - self.job_z
                local distance = dx * dx + dz * dz
                if not best or distance < best - 0.25 then best, start = distance, GetTime() end
            else
                local now = self.inst:GetPosition()
                if not pos or pos:DistSq(now) > 0.25 then pos, start = now, GetTime() end
            end
        end
    until start and (GetTime() - start >= 15 or GetTime() >= deadline)
    self.stalled = true
    return false
end

function ActionQueuer:Wait(action, target, point)
    local fast = action and CheckAllowedActions("noworkdelay", action, target)
    return WaitForAction(self, fast, target ~= nil, not fast and self.work_delay, target, point)
end

function ActionQueuer:GetAction(target, rightclick, pos)
    local pos = pos or target:GetPosition()
    local playeractionpicker = self.inst.components.playeractionpicker
    if not playeractionpicker then return nil end
    if rightclick then
        for _, act in ipairs(playeractionpicker:GetRightClickActions(pos, target)) do
            if CheckAllowedActions("rightclick", act.action, target) then
                DebugPrint("Allowed rightclick action:", act)
                return act, true
            end
        end
    end
    for _, act in ipairs(playeractionpicker:GetLeftClickActions(pos, target)) do
        if not rightclick and CheckAllowedActions("leftclick", act.action, target)
          or CheckAllowedActions("allclick", act.action, target) then
            DebugPrint("Allowed leftclick action:", act)
            return act, false
        end
    end
    DebugPrint("No allowed action for:", target)
    return nil
end

function ActionQueuer:SetBeaverHold(control)
    local playercontroller = self.inst.components.playercontroller
    if not playercontroller then
        self.beaver_hold = nil
        return
    end
    if not playercontroller.ismastersim then
        if self.beaver_hold and self.beaver_hold ~= control then
            playercontroller:RemoteStopControl(self.beaver_hold)
        end
        if control and playercontroller.remote_controls[control] == nil then
            playercontroller.remote_controls[control] = 0
            SendRPCToServer(control == CONTROL_PRIMARY and RPC.LeftClick or RPC.RightClick)
        end
    end
    self.beaver_hold = control
end

function ActionQueuer:SendAction(act, rightclick, target)
    DebugPrint("Sending action:", act)
    local playercontroller = self.inst.components.playercontroller
    if not playercontroller then return end
    local beaver_hold = self.inst:HasTag("beaver") and beaver_work[act.action] and
        ((act.action == ACTIONS.HAMMER or (act.action == ACTIONS.DIG and target and target:HasTag("sign"))) and CONTROL_SECONDARY or CONTROL_PRIMARY) or nil
    self:SetBeaverHold(beaver_hold)

    if target then
        if act.action == ACTIONS.STORE and racks[target.prefab] then
            target._aq_rummage_until = GetTime() + 1.5
        elseif act.action == ACTIONS.ADDCOMPOSTABLE and target.prefab == "compostingbin" then
            target._aq_pick_until = GetTime() + 1.5
        end
    end
    if playercontroller.ismastersim then
        self.inst.components.combat:SetTarget(nil)
        playercontroller:DoAction(act)
        return
    end
    local pos = act:GetActionPoint() or self.inst:GetPosition()
    local controlmods = act.action == ACTIONS.ACTIVATE and IsWinonaCatapult(target) and 0 or 10
    local left_released = beaver_hold ~= CONTROL_PRIMARY or nil
    local right_released = beaver_hold ~= CONTROL_SECONDARY or nil

    if act.action == ACTIONS.STORE and target and racks[target.prefab] and target.replica.container then
        local container = target.replica.container
        for i = 1, container:GetNumSlots() do
            local item = container:GetItemInSlot(i)
            if item and not item:HasTag("dryable") then
                SendRPCToServer(RPC.MoveItemFromAllOfSlot, i, target)
                break
            end
        end
    end

    if act.action == ACTIONS.RUMMAGE and target and racks[target.prefab] and target.replica.container then
        local container = target.replica.container
        for i = 1, container:GetNumSlots() do
            local item = container:GetItemInSlot(i)
            if item and not item:HasTag("dryable") then
                SendRPCToServer(RPC.MoveItemFromAllOfSlot, i, target)
                return
            end
        end
    end

    if playercontroller.locomotor then
        local job = self.action_thread
        local trade = job and act.action == ACTIONS.GIVE and self.entries[target]
        local serial = trade and (trade.serial or 0) + 1
        if trade then trade.serial = serial end
        act.preview_cb = function()
            if job and (self.action_thread ~= job or self.stalled or not IsAlive(self)
                or self.inst.components.playercontroller ~= playercontroller or not CheckJobPosition(self)) then return end
            if trade then
                if self.entries[target] ~= trade or trade.serial ~= serial then return end
                trade.serial = serial + 1
                if not IsValidEntity(target) or (act.invobject and self:GetActiveItem() ~= act.invobject) then return end
            end
            if rightclick then
                SendRPCToServer(RPC.RightClick, act.action.code, pos.x, pos.z, target, act.rotation, right_released, nil, nil, act.action.mod_name)
            else
                SendRPCToServer(RPC.LeftClick, act.action.code, pos.x, pos.z, target, left_released, controlmods, nil, act.action.mod_name)
            end
        end
        playercontroller:DoAction(act)
    else
        if rightclick then
            SendRPCToServer(RPC.RightClick, act.action.code, pos.x, pos.z, target, act.rotation, right_released, nil, act.action.canforce, act.action.mod_name)
        else
            SendRPCToServer(RPC.LeftClick, act.action.code, pos.x, pos.z, target, left_released, controlmods, act.action.canforce, act.action.mod_name)
        end
    end
end

function ActionQueuer:SendActionAndWait(act, rightclick, target)
    if self.stalled or not IsAlive(self) or (target and not IsValidEntity(target)) then return false end
    if self.job_time and not CheckJobPosition(self) then return false end
    local point = not target and act:GetActionPoint() or nil
    self.pending_action = act
    self:SendAction(act, rightclick, target)
    local ok = self:Wait(act.action, target, point)
    if ok then self.pending_action = nil else StopJobMovement(self) end
    return ok
end

function ActionQueuer:SetSelectionColor(r, g, b, a)
    self.selection_widget:SetTint(r, g, b, a)
    self.color.x = r * 0.5
    self.color.y = g * 0.5
    self.color.z = b * 0.5
end

local function ReadBox(self, x, y)
    local sx, sy = self.start_x, self.start_y
    if x == self.screen_x and y == self.screen_y then return end
    self.screen_x, self.screen_y = x, y
    if not self.dragging and math.abs(sx - x) + math.abs(sy - y) < 32 then return end
    self.dragging = true
    local left, right = math.min(sx, x), math.max(sx, x)
    local bottom, top = math.min(sy, y), math.max(sy, y)
    self.selection_widget:SetPosition((left + right) / 2, (bottom + top) / 2)
    self.selection_widget:SetSize(right - left + 2, top - bottom + 2)
    self.selection_widget:Show()
    self.TL, self.TR = GetWorldPosition(left, top), GetWorldPosition(right, top)
    self.BL, self.BR = GetWorldPosition(left, bottom), GetWorldPosition(right, bottom)
    self.box_dirty = true
end

local function ScanBox(self, rightclick, final)
    self.box_dirty = false
    self.moved_during_scan = false
    local a, b, c, d = self.TL, self.TR, self.BR, self.BL
    if not (a and b and c and d) then
        self.TL = nil
        for ent, marker in pairs(self.drag_seen) do
            if marker > 0 then self:DeselectEntity(ent) end
            self.drag_seen[ent] = nil
        end
        return
    end
    local x, z = (a.x+b.x+c.x+d.x)*0.25, (a.z+b.z+c.z+d.z)*0.25
    local center = Point(x, 0, z)
    local radius = math.sqrt(math.max(center:DistSq(a), center:DistSq(b), center:DistSq(c), center:DistSq(d)))
    local seen = self.drag_seen
    self.pass = self.pass + 1
    local pass = self.pass
    if self.start_x ~= self.screen_x and self.start_y ~= self.screen_y then
        local fallback = not GeoUtil.ContainsXZ and GeoUtil.NewQuadrilateralTester(a, b, c, d)
        local list = TheSim:FindEntities(x, 0, z, radius, nil, unselectable_tags)
        for i, ent in ipairs(list) do
            if i % 192 == 0 then
                if not final then self.box_dirty = true end
                Sleep(FRAMES)
                if not IsAlive(self) then return end
                if not final then
                    local mx, my = TheSim:GetPosition()
                    self.box_dirty = self.moved_during_scan
                    if mx ~= self.screen_x or my ~= self.screen_y then
                        self.moved_during_scan = true
                        ReadBox(self, mx, my)
                    end
                end
            end
            if IsValidEntity(ent) then
                local px, _, pz = ent.Transform:GetWorldPosition()
                if (fallback and fallback(Point(px, 0, pz))) or (not fallback and GeoUtil.ContainsXZ(a, b, c, d, px, pz)) then
                    local marker = seen[ent]
                    if marker then
                        seen[ent] = marker > 0 and pass or -pass
                    elseif not self:IsSelectedEntity(ent) then
                        local act, button = self:GetAction(ent, rightclick, Point(px, 0, pz))
                        if act then self:SelectEntity(ent, button, px, pz, act.action) end
                        seen[ent] = act and pass or -pass
                    end
                end
            end
        end
    end
    local removed = 0
    for ent, marker in pairs(seen) do
        if math.abs(marker) ~= pass then
            if marker > 0 then self:DeselectEntity(ent) end
            seen[ent] = nil
            removed = removed + 1
            if removed % 192 == 0 then
                if not final then self.box_dirty = true end
                Sleep(FRAMES)
                if not IsAlive(self) then return end
            end
        end
    end
end

function ActionQueuer:SelectionBox(rightclick)
    self.drag_origin, self.drag_time = self.inst:GetPosition(), GetTime()
    self.start_x, self.start_y = TheSim:GetPosition()
    self.screen_x, self.screen_y = self.start_x, self.start_y
    self.drag_seen, self.pass = {}, 0
    self.drag_button = rightclick
    self.selection_thread = StartThread(function()
        local next_scan = 0
        while self.inst:IsValid() and self.clicked do
            ReadBox(self, TheSim:GetPosition())
            if self.box_dirty and GetTime() >= next_scan then
                ScanBox(self, rightclick, false)
                next_scan = GetTime() + FRAMES * 3
            end
            Sleep(FRAMES)
        end
    end, selection_thread_id)
end

function ActionQueuer:AddModCherryPickFn(fn)
    table.insert(mod_cherrypick_fns, fn)
end

function ActionQueuer:CanModCherryPick(ent)
    if next(mod_cherrypick_fns) == nil then return false end
    for _, v in ipairs(mod_cherrypick_fns) do
        if type(v) == "function" and v(ent) then
            return true
        end
    end
    return false
end

local tall_trees = {evergreen=true, evergreen_sparse=true, deciduoustree=true, moon_tree=true, twiggytree=true, palmconetree=true}

local function MatchStage(ent, action)
    local anim = ent.AnimState
    if not anim then return end
    if ent.prefab == "rock_avocado_bush" and (action == ACTIONS.PICK or action == ACTIONS.SCYTHE) then
        return anim:IsCurrentAnimation("idle3") and "idle3" or "idle4"
    elseif tall_trees[ent.prefab] and action == ACTIONS.CHOP then
        if anim:IsCurrentAnimation("sway1_loop_tall") or anim:IsCurrentAnimation("sway2_loop_tall") then return "tall" end
    elseif ent.prefab == "marbleshrub" and action == ACTIONS.MINE and anim:IsCurrentAnimation("idle_tall") then
        return "idle_tall"
    end
end

function ActionQueuer:CherryPick(rightclick)
    local now, last = GetTime(), self.last_click
    if last.prefab and now - last.time < self.double_click_speed and last.button == rightclick
        and not (last.origin and self.drag_origin and PositionJumped(last.origin.x, last.origin.z, last.time,
            self.drag_origin.x, self.drag_origin.z, now)) then
        self.last_click = {time = 0}
        local list = TheSim:FindEntities(last.pos.x, 0, last.pos.z, self.double_click_range, nil, unselectable_tags)
        for _, ent in ipairs(list) do
            if IsValidEntity(ent) and not self:IsSelectedEntity(ent) then
                if last.stage then
                    if ent.prefab == last.prefab and MatchStage(ent, last.action) == last.stage then
                        self:SelectEntity(ent, last.resolved)
                    end
                elseif ent.prefab == last.prefab or self:CanModCherryPick(ent) then
                    local act, button = self:GetAction(ent, rightclick)
                    if act and act.action == last.action then self:SelectEntity(ent, button, nil, nil, act.action) end
                end
            end
        end
        return
    end
    for _, ent in ipairs(TheInput:GetAllEntitiesUnderMouse()) do
        if IsValidEntity(ent) then
            local act, button = self:GetAction(ent, rightclick)
            if act then
                self:ToggleEntitySelection(ent, button, act.action)
                self.last_click = {prefab = ent.prefab, pos = ent:GetPosition(), action = act.action, origin = self.drag_origin,
                    time = now, stage = MatchStage(ent, act.action), button = rightclick, resolved = button}
                break
            end
        end
    end
end

function ActionQueuer:OnDown(rightclick)
    self:ClearSelectionThread()
    if self.inst:IsValid() and not IsHUDEntity() then
        self.clicked = true
        self:SelectionBox(rightclick)
        self:CherryPick(rightclick)
    end
end

local function FinishInput(self, rightclick)
    self.selection_thread = nil
    self.drag_seen = nil
    if IsAlive(self) then
        local pos = self.inst:GetPosition()
        local origin = self.drag_origin
        if origin and PositionJumped(origin.x, origin.z, self.drag_time, pos.x, pos.z, GetTime()) then
            self.last_click = {time = 0}
            self:ClearSelectedEntities()
        else
            self:RunSelection(rightclick)
        end
    end
    self.drag_origin, self.drag_time = nil, nil
    self.TL, self.TR, self.BL, self.BR = nil, nil, nil, nil
    self.dragging, self.box_dirty = false, false
end

function ActionQueuer:OnUp(rightclick)
    if not self.clicked then return end
    if not IsAlive(self) then
        self:ClearSelectionThread()
        self:ClearSelectedEntities()
        return
    end
    self.clicked = false
    self.inst.components.playercontroller:ClearActionHold()
    StopThread(self.selection_thread)
    self.selection_thread = nil
    ReadBox(self, TheSim:GetPosition())
    self.selection_widget:Hide()
    if self.dragging then self.last_click = {time = 0} end
    if self.box_dirty then
        local item = self:GetActiveItem()
        local hand = self:GetEquippedItemInHand()
        local recipe = self.inst.components.playercontroller.placer_recipe
        self.selection_thread = StartThread(function()
            ScanBox(self, rightclick, true)
            if not IsAlive(self) or (not self.action_thread and (self:GetActiveItem() ~= item
                or self:GetEquippedItemInHand() ~= hand or self.inst.components.playercontroller.placer_recipe ~= recipe)) then
                self.selection_thread = nil
                self:ClearSelectionThread()
                if not self.action_thread then self:ClearSelectedEntities() end
                return
            end
            FinishInput(self, rightclick)
        end, selection_thread_id)
    else
        FinishInput(self, rightclick)
    end
end

function ActionQueuer:RunSelection(rightclick)
    if self.action_thread then return end
    if self:IsWalkButtonDown() then
        self:ClearSelectedEntities()
    elseif next(self.selected_ents) then
        self:ApplyToSelection()
    elseif rightclick then
        local active_item = self:GetActiveItem()
        if active_item then
            if not self.dragging and easy_stack[active_item.prefab] then
                local ent = TheInput:GetWorldEntityUnderMouse()
                if ent and ent:HasTag(easy_stack[active_item.prefab]) then
                    local act = BufferedAction(self.inst, nil, ACTIONS.DEPLOY, active_item, ent:GetPosition())
                    if ControlsReady(self.inst, self.inst.components.playercontroller) then self:SendAction(act, true) end
                    return
                end
            end

            if active_item:HasTag("fertilizer") then
                local pos = TheInput:GetWorldPosition()
                if not self.dragging and pos and TheWorld.Map:IsFarmableSoilAtPoint(pos.x, 0, pos.z) then
                    self:FertilizeTile(pos, active_item)
                else
                    self:DeployToSelection(self.FertilizeAtPoint, 4, active_item)
                end
                return
            end

            if ThePlayer:HasTag("plantkin") and active_item:HasTag("deployedfarmplant") then
                if not self.TL then return end
                local cx, cz = (self.TL.x + self.BR.x) / 2, (self.TR.z + self.BL.z) / 2
                if (cx and cz) and TheWorld.Map:IsFarmableSoilAtPoint(cx, 0, cz) then
                    self:DeployToSelection(self.WormwoodPlantAtPoint, farm_spacing, active_item)
                else
                    self:DeployToSelection(self.DeployActiveItem, farm_spacing, active_item)
                end
                return
            end

            if not active_item.replica.inventoryitem then return end
            if active_item.replica.inventoryitem:IsDeployable(self.inst) then
                self:DeployToSelection(self.DeployActiveItem, GetDeploySpacing(active_item), active_item)
            else
                self:DeployToSelection(self.DropActiveItem, GetDropSpacing(active_item), active_item)
            end
            return
        end
        local equip_item = self:GetEquippedItemInHand()
        if equip_item and (equip_item.prefab == "pitchfork" or equip_item.prefab == "goldenpitchfork") then
            self:DeployToSelection(self.TerraformAtPoint, 4, equip_item)

        elseif equip_item and (equip_item.prefab == "wateringcan" or equip_item.prefab == "premiumwateringcan") then

            if not self.dragging then
                local pos = TheInput:GetWorldPosition()
                if pos and TheWorld.Map:IsFarmableSoilAtPoint(pos.x, 0, pos.z) then
                    self:WaterTile(pos, equip_item)
                end
            else
                self:DeployToSelection(self.WaterAtPoint, 4, equip_item)
            end
        elseif equip_item and (equip_item.prefab == "farm_hoe" or equip_item.prefab == "golden_farm_hoe" or
                equip_item.prefab == "shovel_lunarplant" or equip_item.prefab == "fumarole_farm_hoe") then
            self:DeployToSelection(self.TillAtPoint, farm_spacing, equip_item)
        end
    elseif self.inst.components.playercontroller.placer then
        local playercontroller = self.inst.components.playercontroller
        local recipe = playercontroller.placer_recipe
        local rotation = playercontroller.placer:GetRotation()
        local skin = playercontroller.placer_recipe_skin
        local builder = self.inst.replica.builder
        if not recipe or not builder then return end
        local spacing = (recipe.min_spacing or 0) > 2 and 4 or 2
        self:DeployToSelection(function(self, pos, item)
            if not builder:IsBuildBuffered(recipe.name) then
                if not builder:CanBuild(recipe.name) then return false end
                builder:BufferBuild(recipe.name)
            end
            if builder:CanBuildAtPoint(pos, recipe, rotation) then
                builder:MakeRecipeAtPoint(recipe, pos, rotation, skin)
                return self:Wait(nil, nil, pos)
            end
            return true
        end, spacing)
    end
end

function ActionQueuer:IsWalkButtonDown()
    return self.inst.components.playercontroller:IsAnyOfControlsPressed(CONTROL_MOVE_UP, CONTROL_MOVE_DOWN, CONTROL_MOVE_LEFT, CONTROL_MOVE_RIGHT)
end

function ActionQueuer:GetActiveItem()
    return self.inst.replica.inventory:GetActiveItem()
end

function ActionQueuer:GetEquippedItemInHand()
    return self.inst.replica.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)
end

local function FindReplacement(self, prefab, equip)
    local inv = self.inst.replica.inventory
    local body = inv:GetEquippedItem(EQUIPSLOTS.BODY)
    local bag = body and body.replica.container
    for i = 1, bag and 2 or 1 do
        local source = i == 1 and inv or bag
        for slot, item in pairs(source:GetItems()) do
            if item and item.prefab == prefab then
                if equip then inv:UseItemFromInvTile(item) else source:TakeActiveItemFromAllOfSlot(slot) end
                return item
            end
        end
    end
end

function ActionQueuer:GetNewActiveItem(prefab)
    return FindReplacement(self, prefab, false)
end

function ActionQueuer:GetNewEquippedItemInHand(prefab)
    return FindReplacement(self, prefab, true)
end

local function ActiveOrRefill(self, prefab)
    local item = self:GetActiveItem() or self:GetNewActiveItem(prefab)
    return item and item.prefab == prefab and item or nil
end

local function Stack(item)
    local stack = item and item.replica and item.replica.stackable
    return stack and stack:StackSize() or (item and 1 or 0)
end

function ActionQueuer:DeployActiveItem(pos, item)
    local active = ActiveOrRefill(self, item.prefab)
    if not active then return false end
    local inv = active.replica.inventoryitem
    local pc = self.inst.components.playercontroller
    if not inv or not inv:CanDeploy(pos, nil, self.inst) then return true end
    local count = Stack(active)
    local once = pc.ismastersim or CompareDeploySpacing(active, DEPLOYSPACING.NONE)
    for attempt = 1, 4 do
        local act = BufferedAction(self.inst, nil, ACTIONS.DEPLOY, active, pos)
        if pc.deployplacer then act.rotation = pc.deployplacer.Transform:GetRotation() end
        if not self:SendActionAndWait(act, true) then return false end
        if once then break end
        Sleep(self.action_delay)
        if self:GetActiveItem() ~= active or Stack(active) < count or not inv:CanDeploy(pos, nil, self.inst) then break end
    end
    return true
end

function ActionQueuer:DropActiveItem(pos, item)
    local active_item = ActiveOrRefill(self, item.prefab)
    if not active_item then return false end
    if #TheSim:FindEntities(pos.x, 0, pos.z, 0.1, nil, unselectable_tags) == 0 then
        local act = BufferedAction(self.inst, nil, ACTIONS.DROP, active_item, pos)
        act.options.wholestack = false
        return self:SendActionAndWait(act, false)
    end
    return true
end

function ActionQueuer:WaterAtPoint(pos, item, single)
    if self:GetEquippedItemInHand() ~= item then return false end
    if not TheWorld.Map:IsFarmableSoilAtPoint(pos:Get()) then return not single end
    return self:SendActionAndWait(BufferedAction(self.inst, nil, ACTIONS.POUR_WATER_GROUNDTILE, item, pos), true)
end

function ActionQueuer:TillAtPoint(pos, item)
    if self:GetEquippedItemInHand() ~= item then return false end
    if not TheWorld.Map:CanTillSoilAtPoint(pos:Get()) then return true end
    return self:SendActionAndWait(BufferedAction(self.inst, nil, ACTIONS.TILL, item, pos), false)
end

function ActionQueuer:FertilizeAtPoint(pos, item, single)
    if self:GetActiveItem() ~= item then return false end
    if not TheWorld.Map:IsFarmableSoilAtPoint(pos:Get()) then return not single end
    local act = BufferedAction(self.inst, nil, ACTIONS.DEPLOY_TILEARRIVE, item, pos)
    if not self:SendActionAndWait(act, true) then return false end
    if not single and not self.inst:HasTag("idle") then return self:Wait() end
    return true
end

function ActionQueuer:WormwoodPlantAtPoint(pos, item)
    local x, y, z = pos:Get()
    local active_item = ActiveOrRefill(self, item.prefab)
    if not active_item then return false end
    local inventoryitem = active_item.replica.inventoryitem
    if inventoryitem and inventoryitem:CanDeploy(pos, nil, self.inst) and
    TheWorld.Map:CanTillSoilAtPoint(x, y, z) then
        local act = BufferedAction(self.inst, nil, ACTIONS.DEPLOY, active_item, pos)
        return self:SendActionAndWait(act, false)
    end
    return true
end

function ActionQueuer:TerraformAtPoint(pos, item)
    if self:GetEquippedItemInHand() ~= item then return false end
    if not TheWorld.Map:CanTerraformAtPoint(pos:Get()) then return true end
    for attempt = 1, 5 do
        if self:GetEquippedItemInHand() ~= item then return false end
        local act = BufferedAction(self.inst, nil, ACTIONS.TERRAFORM, item, pos)
        if not self:SendActionAndWait(act, true) then return false end
        for i = 1, 4 do
            if not TheWorld.Map:CanTerraformAtPoint(pos:Get()) then break end
            Sleep(self.action_delay)
        end
        if TheWorld.Map:CanTerraformAtPoint(pos:Get()) and Busy(self.inst) and not self:Wait() then return false end
        if not TheWorld.Map:CanTerraformAtPoint(pos:Get()) then
            if self.auto_collect then self:AutoCollect(pos, true) end
            return true
        end
    end
    return true
end

local CELL = 8
local function CellKey(x, z)
    return x * 65536 + z
end

local function Track(self, ent, entry, x, z)
    if ent:HasTag("locomotor") or ent:HasTag("_locomotor") or ent:HasTag("moving")
        or ent:HasTag("animal") or ent:HasTag("bird") or moving_target[ent.prefab] then
        self.mobile[ent] = entry
        return
    end
    if not x then
        local pos = ent:GetPosition()
        x, z = pos.x, pos.z
    end
    local cx, cz = math.floor(x / CELL), math.floor(z / CELL)
    local key = CellKey(cx, cz)
    local cell = self.cells[key]
    if not cell then
        cell = {x = cx * CELL, z = cz * CELL, items = {}, key = key}
        self.cells[key] = cell
    end
    cell.items[ent] = entry
    entry.cell, entry.x, entry.z = cell, x, z
end

local function Untrack(self, ent, entry)
    local cell = entry.cell
    if cell then
        cell.items[ent] = nil
        if not next(cell.items) then self.cells[cell.key] = nil end
        entry.cell = nil
    else
        self.mobile[ent] = nil
    end
end

local function FindInCell(cell, px, pz, best, target)
    for ent, entry in pairs(cell.items) do
        local dx, dz = entry.x - px, entry.z - pz
        local d = dx*dx + dz*dz
        if d < best then best, target = d, ent end
    end
    return best, target
end

function ActionQueuer:GetClosestTarget()
    local pos = self.inst:GetPosition()
    local px, pz = pos.x, pos.z
    local best, target = math.huge, nil
    local home = self.cells[CellKey(math.floor(px / CELL), math.floor(pz / CELL))]
    if home then best, target = FindInCell(home, px, pz, best, target) end
    for cellkey, cell in pairs(self.cells) do
        if cell ~= home then
            local dx = math.max(0, cell.x - px, px - cell.x - CELL)
            local dz = math.max(0, cell.z - pz, pz - cell.z - CELL)
            if dx*dx + dz*dz < best then
                best, target = FindInCell(cell, px, pz, best, target)
            end
        end
    end
    for ent in pairs(self.mobile) do
        if IsValidEntity(ent) then
            local d = pos:DistSq(ent:GetPosition())
            if d < best then best, target = d, ent end
        else
            self:DeselectEntity(ent)
        end
    end
    return target
end

function ActionQueuer:WaitToolReEquip()
    if not self.stalled and not self:GetEquippedItemInHand() and not self.inst:HasTag("wereplayer") then
        self:Wait()
        return true
    end
end

function ActionQueuer:CheckEntityMorph(prefab, pos, rightclick)
    if not entity_morph[prefab] then return end
    for _, ent in pairs(TheSim:FindEntities(pos.x, 0, pos.z, 1, nil, unselectable_tags)) do
        if ent.prefab == entity_morph[prefab] then
            self:SelectEntity(ent, rightclick)
        end
    end
end

local pickup_tag = {"_inventoryitem"}
local function BasicCollect()
    local rules = allowed_actions.collect
    return rules[ACTIONS.PICKUP] == CanCollect and next(rules) == ACTIONS.PICKUP
        and next(rules, ACTIONS.PICKUP) == nil
end

function ActionQueuer:AutoCollect(pos, collect_now)
    local basic = BasicCollect()
    local list = TheSim:FindEntities(pos.x, 0, pos.z, 4, basic and pickup_tag or nil, unselectable_tags)
    for _, ent in ipairs(list) do
        if self.action_thread and not self:Step(1) then return end
        if IsValidEntity(ent) and not self:IsSelectedEntity(ent) and not (self.failed and self.failed[ent])
            and (not basic or CanCollect(ent)) then
            local act, button = self:GetAction(ent, false)
            if act and (basic and act.action == ACTIONS.PICKUP or not basic and CheckAllowedActions("collect", act.action, ent)) then
                self:SelectEntity(ent, button)
                if collect_now then
                    self:SendActionAndWait(act, button, ent)
                    self:DeselectEntity(ent)
                    if self.failed and IsValidEntity(ent) then self.failed[ent] = true end
                end
            end
        end
    end
end

local function Remaining(self, item)
    if self:GetActiveItem() ~= item then return 0 end
    return Stack(item)
end

local function ConfirmConsumption(self, item, before)
    for i = 1, 10 do
        if Remaining(self, item) < before then return true end
        Sleep(self.action_delay)
    end
    return Remaining(self, item) < before
end

local function GetNextAction(self, target, rightclick, first, prefab, tool)
    if not IsValidEntity(target) then return end
    local act, button = self:GetAction(target, rightclick)
    if not act then
        if prefab then
            if CheckAllowedActions("noworkdelay", first, target) then Sleep(self.action_delay) end
            if IsValidEntity(target) and not self:GetActiveItem() and self:GetNewActiveItem(prefab) then
                act, button = self:GetAction(target, rightclick)
            end
        elseif tool and self:WaitToolReEquip() and IsValidEntity(target) then
            act, button = self:GetAction(target, rightclick)
        end
    end
    if act and act.action == first and act:IsValid() then return act, button end
end

local PORTAL_COOLDOWN = 8

local function RepeatGive(self, target, prefab, portal, entry, first)
    local pc = self.inst.components.playercontroller
    local portal_ready = 0
    local before, pending, refill_until
    while not self.stalled and IsAlive(self) and self.entries[target] == entry and IsValidEntity(target) do
        if self.inst.components.playercontroller ~= pc or not CheckJobPosition(self) then return false end
        local now = self.job_time
        local item = self:GetActiveItem()
        local count = item and item:IsValid() and Stack(item) or 0
        if item and item.prefab ~= prefab then
            self.stalled = true
            return false
        end
        if before and count < before and (count > 0 or before == 1 or not pending:IsValid()) then
            if count == 0 then
                if not self:GetNewActiveItem(prefab) then return true end
                refill_until = now + 2
            end
            if portal then portal_ready = now + PORTAL_COOLDOWN end
            before, pending = nil, nil
        end
        if count == 0 then
            if before and not refill_until then refill_until = now + 2 end
            if not refill_until or now >= refill_until then return false end
        else
            refill_until = nil
        end
        local ready = count > 0 and (not portal or (now >= portal_ready and not target._event_is_busy))
            and ControlsReady(self.inst, pc) and not Busy(self.inst) and not Moving(self.inst)
            and not (self.inst.GetBufferedAction and self.inst:GetBufferedAction())
        local act = ready and (first or self:GetAction(target, false))
        if act and act.action == ACTIONS.GIVE and act:IsValid()
            and (not act.target or act.target == target) and (not act.invobject or act.invobject == item) then
            if not self:SendActionAndWait(act, false, target) then return false end
            before, pending = count, item
        else
            Sleep(self.work_delay)
        end
        first = nil
    end
    return false
end

function ActionQueuer:ProcessTarget(target, prefab, pos)
    local rightclick = self.selected_ents[target]
    local entry = self.entries[target]
    local portal = target.prefab == "monkeyisland_portal" and prefab == "moonstorm_spark"
    local wrong_item = entry.give and entry.give ~= prefab
    local act, button
    if not wrong_item then act, button = self:GetAction(target, rightclick, pos) end
    local give = act and act.action == ACTIONS.GIVE and not button
    if prefab and not rightclick and not wrong_item and (entry.give or portal or give)
        and IsRepeatGiveTarget(target) and not CheckAllowedActions("single", ACTIONS.GIVE, target) then
        local done = RepeatGive(self, target, prefab, portal, entry, give and act)
        if self.entries[target] ~= entry then return end
        self:DeselectEntity(target)
        if not done then
            self.failed[target] = true
        elseif self.auto_collect and not self.stalled and IsAlive(self)
            and CheckAllowedActions("autocollect", ACTIONS.GIVE, target) then
            self:AutoCollect(pos, false)
        end
        return
    end
    if not act or not act:IsValid() or (entry.give and not give) then
        self:DeselectEntity(target)
        self.failed[target] = true
        return
    end
    local kind, name = act.action, target.prefab
    local tool = allowed_actions.tools[kind]
    local collect = CheckAllowedActions("autocollect", kind, target)
    local single = CheckAllowedActions("single", kind, target)
    local confirm = (name == "compostingbin" and kind == ACTIONS.ADDCOMPOSTABLE)
        or (name == "mushroom_farm" and kind == ACTIONS.GIVE)
    local failed = false
    while act and self:IsSelectedEntity(target) and IsValidEntity(target) and not self.stalled do
        local item = confirm and self:GetActiveItem()
        local before = item and Stack(item)
        if not self:SendActionAndWait(act, button, target) then failed = true break end
        if single or not IsValidEntity(target) then break end
        if item and not ConfirmConsumption(self, item, before) then failed = true break end
        act, button = GetNextAction(self, target, rightclick, kind, prefab, tool)
    end
    self:DeselectEntity(target)
    if failed or kind == ACTIONS.PICKUP then self.failed[target] = true end
    if self.stalled or not IsAlive(self) then return end
    self:CheckEntityMorph(name, pos, rightclick)
    if prefab and not self:GetActiveItem() then
        self:GetNewActiveItem(prefab)
    elseif tool then
        self:WaitToolReEquip()
    end
    if self.auto_collect and collect and not failed and not self.stalled then
        Sleep(FRAMES)
        if moving_target[name] then pos = self.inst:GetPosition() end
        local previous = self.last_pickup_scan
        if kind ~= ACTIONS.PICKUP or not previous or previous:DistSq(pos) > 0.01
            or not next(self.selected_ents) or GetTime() >= self.next_pickup_scan then
            self:AutoCollect(pos, false)
            self.last_pickup_scan = pos
            self.next_pickup_scan = GetTime() + 0.45
        end
    end
end

function ActionQueuer:RunTargets()
    local active = self:GetActiveItem()
    local prefab = active and active.prefab
    while next(self.selected_ents) and self:Step(4) do
        local target = self:GetClosestTarget()
        if not target then break end
        if not IsValidEntity(target) then
            self:DeselectEntity(target)
        else
            local entry = self.entries[target]
            local pos = target:GetPosition()
            if entry.cell and (math.abs(pos.x - entry.x) > 0.05 or math.abs(pos.z - entry.z) > 0.05) then
                Untrack(self, target, entry)
                self.mobile[target] = entry
            else
                self:ProcessTarget(target, prefab, pos)
            end
        end
    end
end

function ActionQueuer:ApplyToSelection()
    return self:BeginJob(function() self:RunTargets() end)
end

function ActionQueuer:DeployToSelection(deploy_fn, spacing, item)
    if not self.TL or not self.TR or not self.BL or not self.BR or not spacing or spacing <= 0 then return end

    local snap_farm = deploy_fn == self.TillAtPoint or deploy_fn == self.WormwoodPlantAtPoint
    if snap_farm then
        if farm_grid == "4x4" then spacing = 1.26
        elseif farm_grid == "2x2" then spacing = 2
        end
    end

    local heading, dir = GetHeadingDir()
    local diagonal = heading % 2 ~= 0
    DebugPrint("Heading:", heading, "Diagonal:", diagonal, "Spacing:", spacing)
    DebugPrint("TL:", self.TL, "TR:", self.TR, "BL:", self.BL, "BR:", self.BR)
    local X, Z = "x", "z"
    if dir then X, Z = Z, X end
    local spacing_x = self.TL[X] > self.TR[X] and -spacing or spacing
    local spacing_z = self.TL[Z] > self.BL[Z] and -spacing or spacing
    local adjusted_spacing_x = diagonal and spacing * 1.4 or spacing
    local adjusted_spacing_z = diagonal and spacing * 0.7 or spacing
    local width = math.floor(self.TL:Dist(self.TR) / adjusted_spacing_x)
    local height = self.endless_deploy and 100 or math.floor(self.TL:Dist(self.BL) / (width < 1 and adjusted_spacing_x or adjusted_spacing_z))
    DebugPrint("Width:", width + 1, "Height:", height + 1)
    local start_x, _, start_z = self.TL:Get()
    local terraforming = false

    if deploy_fn == self.WaterAtPoint or
       deploy_fn == self.FertilizeAtPoint or
       deploy_fn == self.TerraformAtPoint or
       item and item:HasTag("groundtile") then
        start_x, _, start_z = TheWorld.Map:GetTileCenterPoint(start_x, 0, start_z)
        terraforming = true

    elseif deploy_fn == self.DropActiveItem or item and (item:HasTag("wallbuilder") or item:HasTag("fencebuilder")) then
        start_x, start_z = math.floor(start_x) + 0.5, math.floor(start_z) + 0.5

    elseif snap_farm then

        local tilecenter = Point(TheWorld.Map:GetTileCenterPoint(start_x, 0, start_z))
        local tilepos = Point(tilecenter.x - 2, 0, tilecenter.z - 2)
        local farm3x3_offset = farm_spacing / 2
        if tilecenter.x % 4 == 0 then
            farm3x3_offset = farm_spacing
        end

        if farm_grid == "4x4" then
            start_x, start_z = tilepos.x + math.floor((start_x - tilepos.x)/1.26 + 0.5) * 1.26 + 0.11 * offsets_4x4[heading].x,
                               tilepos.z + math.floor((start_z - tilepos.z)/1.26 + 0.5) * 1.26 + 0.11 * offsets_4x4[heading].z

        elseif farm_grid == "2x2" then
            start_x, start_z = math.floor(start_x / 2) * 2 + 1,
                               math.floor(start_z / 2) * 2 + 1

        else

            start_x, start_z = math.floor(start_x / farm_spacing) * farm_spacing + farm3x3_offset,
                               math.floor(start_z / farm_spacing) * farm_spacing + farm3x3_offset
        end

    elseif self.deploy_on_grid then
        start_x, start_z = math.floor(start_x * 2 + 0.5) * 0.5, math.floor(start_z * 2 + 0.5) * 0.5

    end

    local cur_pos = Point()
    local count = {x = 0, y = 0, z = 0}
    local row_swap = 1

    local step = 1
    local countz2 = 0
    local countStep = {{0,1},{1,0},{0,-1},{1,0}}
    if height < 1 then countStep = {{1,0},{1,0},{1,0},{1,0}} end

    return self:BeginJob(function()
        while self:Step(1) do
            cur_pos.x = start_x + spacing_x * count.x
            cur_pos.z = start_z + spacing_z * count.z
            if diagonal then
                if width < 1 then
                    if count[Z] > height then break end
                    count[X] = count[X] - 1
                    count[Z] = count[Z] + 1
                else
                    local row = math.floor(count.y / 2)
                    if count[X] + row > width or count[X] + row < 0 then
                        count.y = count.y + 1
                        if count.y > height then break end
                        row_swap = -row_swap
                        count[X] = count[X] + row_swap - 1
                        count[Z] = count[Z] + row_swap
                        cur_pos.x = start_x + spacing_x * count.x
                        cur_pos.z = start_z + spacing_z * count.z
                    end
                    count.x = count.x + row_swap
                    count.z = count.z + row_swap
                end
            else
                if double_snake then
                    if count[X] > width or count[X] < 0 then
                        countz2 = countz2 + 2

                        if countz2 > height then break end
                        if countz2 == height then countStep = {{1,0},{1,0},{1,0},{1,0}} end

                        step = 1
                        row_swap = -row_swap
                        count[X] = count[X] + row_swap
                        count[Z] = countz2
                        cur_pos.x = start_x + spacing_x * count.x
                        cur_pos.z = start_z + spacing_z * count.z
                    end
                    count[X] = count[X] + countStep[step][1]*row_swap
                    count[Z] = count[Z] + countStep[step][2]
                    step = step % 4 + 1

                else
                    if count[X] > width or count[X] < 0 then
                        count[Z] = count[Z] + 1
                        if count[Z] > height then break end
                        row_swap = -row_swap
                        count[X] = count[X] + row_swap
                        cur_pos.x = start_x + spacing_x * count.x
                        cur_pos.z = start_z + spacing_z * count.z
                    end
                    count[X] = count[X] + row_swap
                end
            end

            local accessible_pos = cur_pos
            if terraforming then
                accessible_pos = GetAccessibleTilePosition(cur_pos)

            elseif deploy_fn == self.TillAtPoint then
                for _,ent in pairs(TheSim:FindEntities(cur_pos.x, 0, cur_pos.z, 0.005, {"soil"})) do
                    if not ent:HasTag("NOCLICK") then accessible_pos = false break end
                end
            end

            DebugPrint("Current Position:", accessible_pos or "skipped")
            if accessible_pos then
                if not deploy_fn(self, accessible_pos, item) then break end
            end
        end

        if not self.stalled and next(self.selected_ents) then self:RunTargets() end
    end)
end

function ActionQueuer:FertilizeTile(pos, item)
    if not pos or not item or not TheWorld.Map:IsFarmableSoilAtPoint(pos:Get()) then return end
    return self:BeginJob(function()
        while IsAlive(self) and self:GetActiveItem() == item do
            local before = Stack(item)
            if not self:FertilizeAtPoint(pos, item, true) then break end
            if not ConfirmConsumption(self, item, before) then break end
        end
    end)
end

local function Moisture(ent)
    if ent and ent:IsValid() and ent.AnimState then return ent.AnimState:GetCurrentAnimationTime() end
end

function ActionQueuer:WaterTile(pos, item)
    if not pos or not item or self:GetEquippedItemInHand() ~= item then return end
    local overlay
    for _, ent in pairs(TheWorld.Map:GetEntitiesOnTileAtPoint(pos:Get())) do
        if ent.prefab == "nutrients_overlay" then overlay = ent break end
    end
    if not Moisture(overlay) then return end
    return self:BeginJob(function()
        while IsAlive(self) and item:IsValid() and not item:HasTag("usesdepleted") do
            local moisture = Moisture(overlay)
            if not moisture or moisture >= 0.9 or not self:WaterAtPoint(pos, item, true) then break end
        end
    end)
end

function ActionQueuer:RepeatRecipe(builder, recipe, skin)
    return self:BeginJob(function()
        while IsAlive(self) and builder:CanBuild(recipe.name) do
            builder:MakeRecipeFromMenu(recipe, skin)
            if not WaitForAction(self, false, true) then break end
        end
    end, true)
end

function ActionQueuer:StartAutoFisher(target)
    if not IsValidEntity(target) then return end
    self:ToggleEntitySelection(target, false)
    if self.action_thread or not next(self.selected_ents) then return end
    local pc = self.inst.components.playercontroller
    if not pc then self:DeselectEntity(target) return end
    if not pc.ismastersim and pc.locomotor then
        self.inst.components.talker:Say("Auto fisher will not work with lag compensation enabled")
        self:DeselectEntity(target)
        return
    end
    if not IsAlive(self) then self:DeselectEntity(target) return end
    self.auto_fishing = true
    self:BeginJob(function()
        while self.auto_fishing and next(self.selected_ents) and self:Step(4) do
            local ponds = {}
            for pond in pairs(self.selected_ents) do ponds[#ponds + 1] = pond end
            for _, pond in ipairs(ponds) do
                if not self:Step(2) then break end
                if not self:IsSelectedEntity(pond) or not IsValidEntity(pond) or not pond:HasTag("fishable") then
                    self:DeselectEntity(pond)
                else
                    local rod = self:GetEquippedItemInHand()
                    if not rod then
                        self:GetNewEquippedItemInHand("fishingrod")
                        for i = 1, 10 do
                            Sleep(self.action_delay)
                            rod = self:GetEquippedItemInHand()
                            if rod then break end
                        end
                    end
                    if not rod or not rod:HasTag("fishingrod") or self:GetActiveItem() then
                        self.auto_fishing = false
                        break
                    end
                    local start, last, casts = GetTime(), -math.huge, 0
                    while self.auto_fishing and IsAlive(self) and self:IsSelectedEntity(pond)
                        and IsValidEntity(pond) and pond:HasTag("fishable") and self:GetEquippedItemInHand() == rod
                        and not self:GetActiveItem() and not self.inst:HasTag("nibble") do
                        local now = GetTime()
                        if now - start >= 90 then break end
                        if self.inst:HasTag("fishing") then
                            casts = 0
                        elseif self.inst:HasTag("idle") and now - last >= 0.6 then
                            if casts >= 6 then break end
                            casts = casts + 1
                            self:SendAction(BufferedAction(self.inst, pond, ACTIONS.FISH, rod, pond:GetPosition()), false, pond)
                            last = now
                        end
                        Sleep(self.action_delay)
                    end
                    if self:IsSelectedEntity(pond) and IsValidEntity(pond) and self.inst:HasTag("nibble")
                        and self:GetEquippedItemInHand() == rod and not self:GetActiveItem() then
                        local act = BufferedAction(self.inst, pond, ACTIONS.REEL, rod, pond:GetPosition())
                        self:SendAction(act, false, pond)
                        Sleep(self.action_delay)
                        if self:GetEquippedItemInHand() ~= rod or not self:IsSelectedEntity(pond)
                            or not IsValidEntity(pond) then
                            self:DeselectEntity(pond)
                        elseif not self:SendActionAndWait(act, false, pond) then
                            break
                        end
                        if self.auto_collect then
                            local fish = FindEntity(self.inst, 2, nil, {"fish"})
                            if fish then
                                local pickup = BufferedAction(self.inst, fish, ACTIONS.PICKUP, nil, fish:GetPosition())
                                self:SendActionAndWait(pickup, false, fish)
                            end
                        end
                    else
                        self:DeselectEntity(pond)
                    end
                end
            end
        end
        self:ClearSelectedEntities()
    end)
end

local function KeepHighlight() end

function ActionQueuer:IsSelectedEntity(ent)
    return self.selected_ents[ent] ~= nil
end

function ActionQueuer:SelectEntity(ent, rightclick, x, z, action)
    if self:IsSelectedEntity(ent) or not IsValidEntity(ent) then return end
    local entry = {}
    if action == ACTIONS.GIVE and not rightclick then
        local item = self:GetActiveItem()
        entry.give = item and item.prefab
    end
    self.selected_ents[ent] = rightclick == true
    self.entries[ent] = entry
    Track(self, ent, entry, x, z)
    if not ent.components.highlight then
        ent:AddComponent("highlight")
        entry.created = true
    end
    local h = ent.components.highlight
    if h then
        entry.highlight = h
        entry.on, entry.off = rawget(h, "Highlight"), rawget(h, "UnHighlight")
        h.Highlight, h.UnHighlight = KeepHighlight, KeepHighlight
        h.highlight_add_colour_red = nil
        h.highlight_add_colour_green = nil
        h.highlight_add_colour_blue = nil
        h:SetAddColour(self.color)
        h.highlit = true
    end
end

function ActionQueuer:DeselectEntity(ent)
    local entry = self.entries[ent]
    if not entry then return end
    self.selected_ents[ent], self.entries[ent] = nil, nil
    Untrack(self, ent, entry)
    local h = entry.highlight
    if not h or not ent:IsValid() or ent.components.highlight ~= h then return end
    local owned = h.Highlight == KeepHighlight and h.UnHighlight == KeepHighlight
    if h.Highlight == KeepHighlight then h.Highlight = entry.on end
    if h.UnHighlight == KeepHighlight then h.UnHighlight = entry.off end
    if h.UnHighlight then h:UnHighlight() end
    if entry.created and owned and ent.components.highlight == h and not h.highlit then
        ent:RemoveComponent("highlight")
    end
end

function ActionQueuer:ToggleEntitySelection(ent, rightclick, action)
    if self:IsSelectedEntity(ent) then
        self:DeselectEntity(ent)
    else
        self:SelectEntity(ent, rightclick, nil, nil, action)
    end
end

function ActionQueuer:ClearSelectedEntities()
    for ent in pairs(self.selected_ents) do
        self:DeselectEntity(ent)
    end
end

function ActionQueuer:ClearSelectionThread()
    StopThread(self.selection_thread)
    self.selection_thread, self.drag_seen = nil, nil
    self.drag_origin, self.drag_time = nil, nil
    self.TL, self.TR, self.BL, self.BR = nil, nil, nil, nil
    self.clicked, self.dragging, self.box_dirty = false, false, false
    if self.selection_widget then self.selection_widget:Hide() end
end

function ActionQueuer:ClearActionThread()
    if self.action_thread then
        if not StopThread(self.action_thread) then
            self.cancel_requested, self.stalled = true, true
            DebugPrint("Cancel requested inside running job")
            return
        end
        self:FinishJob()
    end
end

local function GridBounds(center_x, center_z, radius)
    local x1, x2, z1, z2 = -radius, radius, -radius, radius
    if radius <= 6 then return x1, x2, z1, z2 end
    local w, h = TheSim:GetScreenSize()
    local a, b = GetWorldPosition(0, 0), GetWorldPosition(w, 0)
    local c, d = GetWorldPosition(w, h), GetWorldPosition(0, h)
    if a and b and c and d then
        x1 = math.max(x1, math.floor((math.min(a.x,b.x,c.x,d.x) - center_x)/4) - 1)
        x2 = math.min(x2, math.ceil((math.max(a.x,b.x,c.x,d.x) - center_x)/4) + 1)
        z1 = math.max(z1, math.floor((math.min(a.z,b.z,c.z,d.z) - center_z)/4) - 1)
        z2 = math.min(z2, math.ceil((math.max(a.z,b.z,c.z,d.z) - center_z)/4) + 1)
    end
    return x1, x2, z1, z2
end

function ActionQueuer:ToggleGrid(radius, color)
    StopThread(self.grid_thread)
    self.grid_thread = nil
    local pool = self.grid
    if self.grid_visible then
        self.grid_visible = false
        for _, grid in ipairs(pool) do
            if grid:IsValid() then grid:Hide() end
        end
        if #pool > 121 then
            self.grid_thread = StartThread(function()
                while #pool > 121 do
                    local obj = table.remove(pool)
                    if obj:IsValid() then obj:Remove() end
                    if #pool % 64 == 0 then Sleep(FRAMES) end
                end
                self.grid_thread = nil
            end, "aq_grid_cleanup")
        end
        return
    end
    self.grid_visible = true
    local cx, _, cz = TheWorld.Map:GetTileCenterPoint(self.inst.Transform:GetWorldPosition())
    self.grid_thread = StartThread(function()
        local left, right, top, bottom
        while self.grid_visible and self.inst:IsValid() do
            local x1, x2, z1, z2 = GridBounds(cx, cz, radius)
            if x1 ~= left or x2 ~= right or z1 ~= top or z2 ~= bottom then
                left, right, top, bottom = x1, x2, z1, z2
                local count = 0
                for x = x1, x2 do
                    for z = z1, z2 do
                        count = count + 1
                        local obj = pool[count]
                        if not obj or not obj:IsValid() then
                            obj = SpawnPrefab("gridplacer")
                            pool[count] = obj
                            obj.AnimState:SetAddColour(unpack(color))
                        end
                        obj.Transform:SetPosition(cx + 4*x, 0, cz + 4*z)
                        obj:Show()
                        if count % 64 == 0 then Sleep(FRAMES) end
                    end
                end
                for i = #pool, count + 1, -1 do
                    local obj = pool[i]
                    if i > 121 then
                        pool[i] = nil
                        if obj:IsValid() then obj:Remove() end
                    elseif obj:IsValid() then obj:Hide() end
                    if i % 64 == 0 then Sleep(FRAMES) end
                end
            end
            if radius <= 6 then break end
            Sleep(0.25)
        end
        self.grid_thread = nil
    end, "aq_grid")
end

function ActionQueuer:ClearAllThreads()
    if self.removed then return end
    self.removed = true
    self:ClearActionThread()
    self:ClearSelectionThread()
    self:ClearSelectedEntities()
    StopThread(self.grid_thread)
    self.grid_thread = nil
    for _, grid in ipairs(self.grid) do
        if grid:IsValid() then grid:Remove() end
    end
    self.grid = {}
    self.selection_widget:Kill()
    self.selection_widget = nil
end

ActionQueuer.OnRemoveEntity = ActionQueuer.ClearAllThreads
ActionQueuer.OnRemoveFromEntity = ActionQueuer.ClearAllThreads

return ActionQueuer