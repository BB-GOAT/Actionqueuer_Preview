local EN = locale ~= "zh" and locale ~= "zhr"

name = "ActionQueue RB3"
version = "5.3"
description = ""
author = "Cutlass"

api_version_dst = 10

dst_compatible = true

all_clients_require_mod = false
client_only_mod = true

icon_atlas = "modicon.xml"
icon = "modicon.tex"

folder_name = folder_name or "action queue"
if not folder_name:find("workshop-") then
    name = name.." -dev"
end

local boolean = {{description = "Yes", data = true}, {description = "No", data = false}}
local keys = {"A","B","C","D","E","F","G","H","I","J","K","L","M","N","O","P","Q","R","S","T","U","V","W","X","Y","Z","F1","F2","F3","F4","F5","F6","F7","F8","F9","F10","F11","F12","LAlt","RAlt","LCtrl","RCtrl","LShift","RShift","Tab","Capslock","Space","Minus","Equals","Backspace","Insert","Home","Delete","End","Pageup","Pagedown","Print","Scrollock","Pause","Period","Slash","Semicolon","Leftbracket","Rightbracket","Backslash","Up","Down","Left","Right"}
local keylist = {}
for i = 1, #keys do
    keylist[i] = {description = keys[i], data = "KEY_"..keys[i]:upper()}
end
keylist[#keylist + 1] = {description = "Disabled", data = false}

local colorlist = {
    {description = EN and "White" or "白色", data = "WHITE"},
    {description = EN and "Red" or "红色", data = "FIREBRICK"},
    {description = EN and "Orange" or "橙色", data = "TAN"},
    {description = EN and "Yellow" or "黄色", data = "LIGHTGOLD"},
    {description = EN and "Green" or "绿色", data = "GREEN"},
    {description = EN and "Teal" or "青色", data = "TEAL"},
    {description = EN and "Blue" or "蓝色", data = "OTHERBLUE"},
    {description = EN and "Purple" or "紫色", data = "DARKPLUM"},
    {description = EN and "Pink" or "粉色", data = "ROSYBROWN"},
    {description = EN and "Gold" or "金色", data = "GOLDENROD"},
}

local gridlist = {
    {description = "2x2", data = "2x2"},
    {description = "3x3", data = "3x3"},
    {description = "4x4", data = "4x4"},
}

local languages = {
    {description = EN and "English" or "英文", data = "english"},
    {description = EN and "Korean" or "韩语", data = "korean"},
    {description = EN and "Chinese" or "中文", data = "chinese"},
}

local function BuildNumConfig(first, last, step, percent)
    local options = {}
    local scale = step < 1 and 100 or 1
    for i = first * scale, last * scale, step * scale do
        local value = i / scale
        options[#options + 1] = {
            description = value..(percent and "%" or ""),
            data = percent and value / 100 or value
        }
    end
    return options
end

local function AddConfig(label, name, options, default, hover)
    return {label = label, name = name, options = options, default = default, hover = hover or ""}
end

configuration_options = {
    AddConfig(EN and "Language" or "語言", "Languages", languages, "english"),
    AddConfig(EN and "ActionQueue key" or "列队行为键", "action_queue_key", keylist, "KEY_LSHIFT"),
    AddConfig(EN and "Always clear queue" or "始终清除队列", "always_clear_queue", boolean, true),
    AddConfig(EN and "Selection color" or "列队行为颜色", "selection_color", colorlist, "WHITE"),
    AddConfig(EN and "Selection opacity" or "列队行为透明度", "selection_opacity", BuildNumConfig(5, 95, 5, true), 0.5),
    AddConfig(EN and "Double click speed" or "双击速度", "double_click_speed", BuildNumConfig(0, 0.5, 0.05), 0.3),
    AddConfig(EN and "Double click range" or "双击选择范围", "double_click_range", BuildNumConfig(10, 60, 5), 25),
    AddConfig(EN and "Turf grid toggle key" or "显示地皮网格键", "turf_grid_key", keylist, "KEY_F3"),
    AddConfig(EN and "Turf grid radius" 	or "地皮网格半径", "turf_grid_radius", BuildNumConfig(1, 50, 1), 5),
    AddConfig(EN and "Turf grid color" or "地皮网格颜色", "turf_grid_color", colorlist, "WHITE"),
    AddConfig(EN and "Always deploy on grid" or "只在网格上部署", "deploy_on_grid", boolean, false),
    AddConfig(EN and "Auto-collect toggle key" or "自动拾取键", "auto_collect_key", keylist, "KEY_F4"),
    AddConfig(EN and "Enable auto-collect by default" or "默认启用自动拾取", "auto_collect", boolean, false),
    AddConfig(EN and "Endless deploy toggle key" or "无尽部署切换键", "endless_deploy_key", keylist, "KEY_F5"),
    AddConfig(EN and "Enable endless deploy by default" or "默认无尽部署", "endless_deploy", boolean, false),
    AddConfig(EN and "Craft last recipe key" or "制作上一个物品", "last_recipe_key", keylist, "KEY_C"),
    AddConfig(EN and "Tooth-trap spacing" or "狗牙陷阱间距", "tooth_trap_spacing", BuildNumConfig(1, 4, 0.5), 2),
    AddConfig(EN and "Farm tilling grid" or "耕地网格", "farm_grid", gridlist, "3x3", "TILL farm plots in 2x2, 3x3, or 4x4 grids"),
    AddConfig(EN and "Enable double snaking" or "Z形种植", "double_snake", boolean, false, "[EXPERIMENTAL] Deploy / plant in a zigzag pattern"),
    AddConfig(EN and "Enable QAAQ mod compatibility" or "排队论加强兼容", "qaaq", boolean, false, "Enable this if using littledro's QAAQ mod"),
    AddConfig(EN and "Enable Debug Mode" or "启用调试", "debug_mode", boolean, false),
}