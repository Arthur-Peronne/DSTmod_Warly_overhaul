-- Warly's items: Chef Pouch and Portable Crock Pot

local AllRecipes = GLOBAL.AllRecipes

-- === Chef Pouch (vanilla prefab "spicepack") ===

-- Recipe: 1 bunny puff, 4 grass, 4 twigs (Warly only, vanilla builder_tag)
if AllRecipes ~= nil and AllRecipes["spicepack"] ~= nil then
    AllRecipes["spicepack"].ingredients = {
        Ingredient("manrabbit_tail", 1),
        Ingredient("cutgrass", 4),
        Ingredient("twigs", 4),
    }
end

-- 8 slots: reuse the vanilla backpack layout (runs on both server and client)
local containers = GLOBAL.require("containers")
containers.params.spicepack = containers.params.backpack

-- Keep the in-game scrapbook text consistent
GLOBAL.STRINGS.SCRAPBOOK.SPECIALINFO.SPICEPACK = "An 8 slots container that slows the spoiling of items inside."

AddPrefabPostInit("spicepack", function(inst)
    if not GLOBAL.TheWorld or not GLOBAL.TheWorld.ismastersim then return end

    -- Food spoils at half speed (vanilla: 0.75)
    inst:AddComponent("preserver")
    inst.components.preserver:SetPerishRateMultiplier(0.5)

    -- Only Warly can equip it
    inst.components.equippable.restrictedtag = "masterchef"
end)


-- === Portable Crock Pot ===

-- Cost: 2 marbles, 6 charcoal, 6 twigs (Warly only, vanilla builder_tag)
local portable_pot_cost = {
    Ingredient("marble", 2),
    Ingredient("charcoal", 6),
    Ingredient("twigs", 6),
}
if AllRecipes ~= nil then
    -- "_item" is the crafting recipe, the other one is the deconstruction refund
    for _, name in ipairs({ "portablecookpot_item", "portablecookpot" }) do
        if AllRecipes[name] ~= nil then
            AllRecipes[name].ingredients = portable_pot_cost
        end
    end
end

-- Cooking takes 70% of the regular crock pot time (vanilla: 80%)
TUNING.PORTABLE_COOK_POT_TIME_MULTIPLIER = 0.7

-- Everyone can open it and cook, only Warly can dismantle it.
-- No ismastersim guard: the client also checks these to list the available actions.
AddPrefabPostInit("portablecookpot", function(inst)
    inst:RemoveTag("mastercookware")
    inst.candismantle = function(pot, doer)
        return doer:HasTag("masterchef")
    end
end)
