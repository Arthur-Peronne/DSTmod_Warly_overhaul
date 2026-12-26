local assets = {
    Asset("ANIM", "anim/cook_pot_food.zip"),
    Asset("ANIM", "anim/warly_dishes_food.zip"),
}

local prefabs = {
    "spoiled_food",
    "buff_workeffectiveness",
    "buff_attack",
    "buff_playerabsorption",
    "buff_warly_speed",
}

-- Build a dish prefab from a data table (same idea as vanilla MakePreparedFood)
local function MakeDish(data)
    local function fn()
        local inst = CreateEntity()

        inst.entity:AddTransform()
        inst.entity:AddAnimState()
        inst.entity:AddNetwork()

        MakeInventoryPhysics(inst)

        inst.AnimState:SetBank("cook_pot_food")
        inst.AnimState:SetBuild("warly_dishes_food")
        inst.AnimState:PlayAnimation("idle")
        inst.AnimState:OverrideSymbol("swap_food", "warly_dishes_food", data.name)

        inst:AddTag("preparedfood")
        inst:AddTag("masterfood")

        MakeInventoryFloatable(inst)

        inst.entity:SetPristine()

        -- Everything below only exists on the server
        if not TheWorld.ismastersim then
            return inst
        end

        inst:AddComponent("edible")
        inst.components.edible.healthvalue = data.health
        inst.components.edible.hungervalue = data.hunger
        inst.components.edible.sanityvalue = data.sanity
        inst.components.edible.foodtype = data.foodtype
        inst.components.edible.temperaturedelta = data.temperature or 0
        inst.components.edible.temperatureduration = data.temperatureduration or 0
        inst.components.edible.nochill = data.nochill

        if data.buff ~= nil then
            inst.components.edible:SetOnEatenFn(function(item, eater)
                eater:AddDebuff(data.buff, data.buff)
                -- Vanilla food buffs are shorter: force a full day
                local buff = eater.components.debuffable
                    and eater.components.debuffable:GetDebuff(data.buff)
                if buff ~= nil and buff.components.timer ~= nil then
                    buff.components.timer:SetTimeLeft("buffover", TUNING.TOTAL_DAY_TIME)
                end
            end)
        end

        inst:AddComponent("inspectable")
        inst:AddComponent("inventoryitem")

        inst:AddComponent("stackable")
        inst.components.stackable.maxsize = TUNING.STACK_SIZE_SMALLITEM

        inst:AddComponent("perishable")
        inst.components.perishable:SetPerishTime(data.perishtime)
        inst.components.perishable:StartPerishing()
        inst.components.perishable.onperishreplacement = "spoiled_food"

        MakeSmallBurnable(inst)
        MakeSmallPropagator(inst)
        MakeHauntableLaunchAndPerish(inst)

        inst:AddComponent("bait")
        inst:AddComponent("tradable")

        return inst
    end

    return Prefab(data.name, fn, assets, prefabs)
end

local spicyburger = {
    name = "spicyburger",
    foodtype = FOODTYPE.MEAT,
    health = TUNING.HEALING_SMALL,                  -- 3
    hunger = TUNING.CALORIES_LARGE,                 -- 37.5
    sanity = TUNING.SANITY_SMALL,                   -- 10
    perishtime = TUNING.PERISH_FASTISH,             -- 8 days
    temperature = TUNING.HOT_FOOD_BONUS_TEMP,       -- +40
    temperatureduration = TUNING.TOTAL_DAY_TIME,    -- 1 day
    nochill = true,
}

local sweetsmoothie = {
    name = "sweetsmoothie",
    foodtype = FOODTYPE.VEGGIE,
    health = 5,
    hunger = 15,
    sanity = TUNING.SANITY_SMALL,                   -- 10
    perishtime = TUNING.PERISH_SLOW,                -- 15 days
    buff = "buff_workeffectiveness",                -- x2 chop / mine / hammer
}

local saltedcodsoup = {
    name = "saltedcodsoup",
    foodtype = FOODTYPE.MEAT,
    health = TUNING.HEALING_MOREMEDSMALL,           -- 15
    hunger = TUNING.CALORIES_LARGE,                 -- 37.5
    sanity = TUNING.SANITY_TINY,                    -- 5
    perishtime = TUNING.PERISH_SLOW,                -- 15 days
    buff = "buff_warly_speed",                      -- +10% movement speed
}

local spikyrolls = {
    name = "spikyrolls",
    foodtype = FOODTYPE.VEGGIE,
    health = -TUNING.HEALING_SMALL,                 -- -3
    hunger = TUNING.CALORIES_MED,                   -- 25
    sanity = TUNING.SANITY_SMALL,                   -- 10
    perishtime = TUNING.PERISH_MED,                 -- 10 days
    buff = "buff_attack",                           -- +20% damage dealt
}

local roastedvegetables = {
    name = "roastedvegetables",
    foodtype = FOODTYPE.VEGGIE,
    health = TUNING.HEALING_MOREMEDSMALL,           -- 15
    hunger = TUNING.CALORIES_MED,                   -- 25
    sanity = TUNING.SANITY_TINY,                    -- 5
    perishtime = TUNING.PERISH_FASTISH,             -- 8 days
    buff = "buff_playerabsorption",                 -- -20% damage taken
}

return MakeDish(spicyburger),
    MakeDish(sweetsmoothie),
    MakeDish(saltedcodsoup),
    MakeDish(spikyrolls),
    MakeDish(roastedvegetables)