print("[Warly Overhaul] modmain.lua loaded")

GLOBAL.require("warly_config")
GLOBAL.WARLY_MEMORY_SIZE_OPTION = GetModConfigData("memory_size")
GLOBAL.WARLY_MULTIPLIERS_OPTION = {
    GetModConfigData("multiplier_1"),
    GetModConfigData("multiplier_2"),
    GetModConfigData("multiplier_3"),
    GetModConfigData("multiplier_4"),
}
GLOBAL.WARLY_CURRENT_CHEF = nil
GLOBAL.WARLY_CONFIG.BUFF_DURATION_BONUS = GetModConfigData("buff_duration")
GLOBAL.WARLY_CONFIG.DUPLICATION_MAX_COOKS = GetModConfigData("duplication_max_cooks") -- false = OFF

PrefabFiles = {
    "warly_dishes",
    "warly_buffs",
}

Assets = {
    Asset("ANIM", "anim/warly_dishes_food.zip"),
    Asset("ANIM", "anim/ui_backpack_2x4.zip"),
    Asset("ATLAS", "images/inventoryimages/spicyburger.xml"),
    Asset("IMAGE", "images/inventoryimages/spicyburger.tex"),
    Asset("ATLAS", "images/inventoryimages/sweetsmoothie.xml"),
    Asset("IMAGE", "images/inventoryimages/sweetsmoothie.tex"),
    Asset("ATLAS", "images/inventoryimages/saltedcodsoup.xml"),
    Asset("IMAGE", "images/inventoryimages/saltedcodsoup.tex"),
    Asset("ATLAS", "images/inventoryimages/spikyrolls.xml"),
    Asset("IMAGE", "images/inventoryimages/spikyrolls.tex"),
    Asset("ATLAS", "images/inventoryimages/roastedvegetables.xml"),
    Asset("IMAGE", "images/inventoryimages/roastedvegetables.tex"),
    Asset("ANIM", "anim/warly_pot_halo.zip"),
}

-- Full paths: other mods (e.g. Craft Pot) look for the icons with this path
for _, dish in ipairs({ "spicyburger", "sweetsmoothie", "saltedcodsoup", "spikyrolls", "roastedvegetables" }) do
    local atlas = GLOBAL.resolvefilepath("images/inventoryimages/" .. dish .. ".xml")
    RegisterInventoryItemAtlas(atlas, dish .. ".tex")
end

-- Each file is loaded in this order, with the same environment as modmain.lua.
-- "local" variables are not shared between files.
modimport("main/character.lua")
modimport("main/items.lua")
modimport("main/hud.lua")
modimport("main/duplication.lua")
modimport("main/dishes.lua")
modimport("main/strings.lua")
