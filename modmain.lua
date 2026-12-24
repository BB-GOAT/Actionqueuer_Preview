local _G = GLOBAL
if _G.TheNet:IsDedicated() or _G.TheNet:GetServerGameMode() == "lavaarena" then return end
TUNING.ACTION_QUEUE_DEBUG_MODE = GetModConfigData("debug_mode")

local TheInput = _G.TheInput
local unpack = _G.unpack
local CONTROL_ACTION = _G.CONTROL_ACTION
local CONTROL_FORCE_INSPECT = _G.CONTROL_FORCE_INSPECT
local CONTROL_FORCE_TRADE = _G.CONTROL_FORCE_TRADE
local PLAYERCOLOURS = _G.PLAYERCOLOURS
local STRINGS = _G.STRINGS
local ActionQueuer
local ThePlayer

local languages = GetModConfigData("Languages")
if languages == "english" then
    modimport("scripts/aq_strings_en.lua")
elseif languages == "korean" then
    modimport("scripts/aq_strings_kr.lua")
else
    modimport("scripts/aq_strings_cn.lua")
end

local white = {1, 1, 1, 1}
local function Color(key)
    local name = GetModConfigData(key)
    return name ~= "WHITE" and PLAYERCOLOURS[name] or white
end

Assets = {
    Asset("ATLAS", "images/selection_square.xml"),
    Asset("IMAGE", "images/selection_square.tex"),
}

local interrupt_controls = {}
for control = _G.CONTROL_ATTACK, _G.CONTROL_MOVE_RIGHT do
    interrupt_controls[control] = true
end

local qaaq = GetModConfigData("qaaq")
if qaaq then
	interrupt_controls[_G.CONTROL_ACTION] = false
end

local mouse_controls = {[_G.CONTROL_PRIMARY] = false, [_G.CONTROL_SECONDARY] = true}

local function GetKeyFromConfig(config)
    local key = GetModConfigData(config, true)
    if type(key) == "string" and _G:rawget(key) then
        key = _G[key]
    end
    return type(key) == "number" and key or -1
end

local function InGame()
    return ActionQueuer and not ActionQueuer.removed and ThePlayer == _G.ThePlayer
        and ThePlayer.HUD and not ThePlayer.HUD:HasInputFocus()
end

local function Bind(key, fn)
    local code = GetKeyFromConfig(key)
    if code ~= -1 then TheInput:AddKeyUpHandler(code, fn) end
end

local grid_radius = GetModConfigData("turf_grid_radius")
local grid_color = Color("turf_grid_color")
Bind("turf_grid_key", function()
    if InGame() then ActionQueuer:ToggleGrid(grid_radius, grid_color) end
end)

local collect_mod = {turn_on = "normal", turn_off = false, chop_mod = "chop_mod"}

Bind("auto_collect_key", function()
    if not InGame() then return end

    local auto_collect_lang
    if qaaq then
        ActionQueuer.auto_collect = collect_mod.turn_on
        collect_mod.turn_on = collect_mod.chop_mod
        collect_mod.chop_mod = collect_mod.turn_off
        collect_mod.turn_off = ActionQueuer.auto_collect
    else
        ActionQueuer.auto_collect = not ActionQueuer.auto_collect
    end

    if ActionQueuer.auto_collect == "chop_mod" then
        auto_collect_lang = STRINGS.AQ_AUTOCOLLECT_CHOP
    elseif ActionQueuer.auto_collect == "normal" then
        auto_collect_lang = STRINGS.AQ_AUTOCOLLECT_NORMAL
    elseif ActionQueuer.auto_collect == true then
        auto_collect_lang = STRINGS.AQ_TRUE
    else
        auto_collect_lang = STRINGS.AQ_FALSE
    end

    ThePlayer.components.talker:Say(STRINGS.AQ_AUTOCOLLECT..auto_collect_lang)
end)

Bind("endless_deploy_key", function()
    if not InGame() then return end
    ActionQueuer.endless_deploy = not ActionQueuer.endless_deploy
    local endless_deploy_lang = ActionQueuer.endless_deploy == true and STRINGS.AQ_TRUE or STRINGS.AQ_FALSE
    ThePlayer.components.talker:Say(STRINGS.AQ_ENDLESSDEPLOY..endless_deploy_lang)
end)

local last_recipe, last_skin
Bind("last_recipe_key", function()
    if not InGame() then return end
    if not last_recipe then
        ThePlayer.components.talker:Say(STRINGS.AQ_NORECIPEFOUND)
        return
    end
    local last_recipe_name = STRINGS.NAMES[last_recipe.name:upper()] or "UNKNOWN"
    local builder = ThePlayer.replica.builder
    if not builder:CanBuild(last_recipe.name) and not builder:IsBuildBuffered(last_recipe.name) then
        ThePlayer.components.talker:Say(STRINGS.AQ_UNABLECRAFT..last_recipe_name)
        return
    end
    if last_recipe.placer then
        if not builder:IsBuildBuffered(last_recipe.name) then
            builder:BufferBuild(last_recipe.name)
        end
        ThePlayer.components.playercontroller:StartBuildPlacementMode(last_recipe, last_skin)
    else
        builder:MakeRecipeFromMenu(last_recipe, last_skin)
    end
    ThePlayer.components.talker:Say(STRINGS.AQ_CRAFTLAST..last_recipe_name)
end)

local function ActionQueuerInit()
    if not ThePlayer.components.actionqueuer then ThePlayer:AddComponent("actionqueuer") end
    ActionQueuer = ThePlayer.components.actionqueuer
    ActionQueuer.double_click_speed = GetModConfigData("double_click_speed")
    ActionQueuer.double_click_range = GetModConfigData("double_click_range")
    ActionQueuer.deploy_on_grid = GetModConfigData("deploy_on_grid")
    ActionQueuer.auto_collect = GetModConfigData("auto_collect")
    ActionQueuer.endless_deploy = GetModConfigData("endless_deploy")
    ActionQueuer:SetToothTrapSpacing(GetModConfigData("tooth_trap_spacing"))
    ActionQueuer:SetFarmGrid(GetModConfigData("farm_grid"))
    ActionQueuer:SetDoubleSnake(GetModConfigData("double_snake"))
    local r, g, b = unpack(Color("selection_color"))
    ActionQueuer:SetSelectionColor(r, g, b, GetModConfigData("selection_opacity"))
end

local action_queue_key = GetKeyFromConfig("action_queue_key")

local use_control = action_queue_key ~= -1 and TheInput:GetLocalizedControl(0, CONTROL_FORCE_TRADE)
    == STRINGS.UI.CONTROLSSCREEN.INPUTS[1][action_queue_key]
action_queue_key = use_control and CONTROL_FORCE_TRADE or action_queue_key
TheInput.IsAqModifierDown = use_control and TheInput.IsControlPressed or TheInput.IsKeyDown
local always_clear_queue = GetModConfigData("always_clear_queue")
local function ModifierDown()
    return action_queue_key ~= -1 and TheInput:IsAqModifierDown(action_queue_key)
end

AddComponentPostInit("playercontroller", function(self, inst)
    if inst ~= _G.ThePlayer then return end
    ThePlayer = inst
    ActionQueuerInit()
    local aq = ActionQueuer
    local oncontrol = self.OnControl
    self.OnControl = function(self, control, down, ...)
        if aq.removed or aq ~= ActionQueuer then return oncontrol(self, control, down, ...) end
        local mouse = mouse_controls[control]
        if mouse ~= nil then
            if down and ModifierDown() and InGame() then
                local target = TheInput:GetWorldEntityUnderMouse()
                if target and target:HasTag("fishable") and not inst.replica.rider:IsRiding()
                    and inst.replica.inventory:EquipHasTag("fishingrod") then
                    aq:StartAutoFisher(target)
                elseif not aq.auto_fishing then
                    aq:OnDown(mouse)
                end
                return
            elseif not down and aq.clicked and aq.drag_button == mouse then
                aq:OnUp(mouse)
            end
        end
        local result = oncontrol(self, control, down, ...)
        if down and (aq.action_thread or aq.selection_thread) and not aq.clicked and InGame()
            and (interrupt_controls[control] or mouse ~= nil and not TheInput:GetHUDEntityUnderMouse()) then
            aq:ClearSelectionThread()
            aq:ClearActionThread()
            if always_clear_queue or control == CONTROL_ACTION then aq:ClearSelectedEntities() end
        end
        return result
    end

    local pressed = self.IsControlPressed
    self.IsControlPressed = function(self, control, ...)
        if not aq.removed then
            if control == CONTROL_FORCE_INSPECT and aq.action_thread then return false end
            if use_control and control == CONTROL_FORCE_TRADE and inst.replica.inventory
                and inst.replica.inventory:GetActiveItem() ~= nil then return false end
        end
        return pressed(self, control, ...)
    end

    local anypressed = self.IsAnyOfControlsPressed
    self.IsAnyOfControlsPressed = function(self, ...)
        if self.ismastersim and aq.beaver_hold then
            for i = 1, _G.select("#", ...) do
                if _G.select(i, ...) == aq.beaver_hold then return true end
            end
        end
        return anypressed(self, ...)
    end
end)

AddClassPostConstruct("components/builder_replica", function(self)
    local make = self.MakeRecipeFromMenu
    self.MakeRecipeFromMenu = function(self, recipe, skin, ...)
        if recipe and ActionQueuer and not ActionQueuer.removed and ThePlayer.replica.builder == self then
            last_recipe, last_skin = recipe, skin
            if not ActionQueuer.action_thread and ModifierDown() and not recipe.placer and self:CanBuild(recipe.name) then
                return ActionQueuer:RepeatRecipe(self, recipe, skin)
            end
        end
        return make(self, recipe, skin, ...)
    end
    local atpoint = self.MakeRecipeAtPoint
    self.MakeRecipeAtPoint = function(self, recipe, pt, rot, skin, ...)
        if ThePlayer and ThePlayer.replica.builder == self then last_recipe, last_skin = recipe, skin end
        return atpoint(self, recipe, pt, rot, skin, ...)
    end
end)