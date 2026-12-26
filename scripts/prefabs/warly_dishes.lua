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

        -- Dishes with a "vanilla_art" field borrow the look of a vanilla dish
        local build = data.vanilla_art and "cook_pot_food" or "warly_dishes_food"

        inst.AnimState:SetBank("cook_pot_food")
        inst.AnimState:SetBuild(build)
        inst.AnimState:PlayAnimation("idle")
        inst.AnimState:OverrideSymbol("swap_food", build, data.vanilla_art or data.name)
    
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

        -- if data.buff ~= nil then
        --     inst.components.edible:SetOnEatenFn(function(item, eater)
        --         eater:AddDebuff(data.buff, data.buff)
        --         -- Vanilla food buffs are shorter: force a full day
        --         local buff = eater.components.debuffable
        --             and eater.components.debuffable:GetDebuff(data.buff)
        --         if buff ~= nil and buff.components.timer ~= nil then
        --             buff.components.timer:SetTimeLeft("buffover", TUNING.TOTAL_DAY_TIME)
        --         end
        --     end)
        -- end
        inst.components.edible:SetOnEatenFn(function(item, eater)
            local duration = WARLY_CONFIG.GetEffectDuration(eater)

            -- Read by the edible component right after this function
            if data.temperature ~= nil then
                item.components.edible.temperatureduration = duration
            end

            if data.buff ~= nil then
                eater:AddDebuff(data.buff, data.buff)
                local buff = eater.components.debuffable
                    and eater.components.debuffable:GetDebuff(data.buff)
                if buff ~= nil and buff.components.timer ~= nil then
                    buff.components.timer:SetTimeLeft("buffover", duration)
                end
            end
        end)

        inst:AddComponent("inspectable")
        inst:AddComponent("inventoryitem")
        if data.vanilla_art ~= nil then
            inst.components.inventoryitem:ChangeImageName(data.vanilla_art)
        end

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
    buff = "buff_warly_speed",                      -- +12,5% movement speed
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

local saltedcaramelcrepes = {
    name = "saltedcaramelcrepes",
    vanilla_art = "freshfruitcrepes",
    foodtype = FOODTYPE.VEGGIE,
    health = 50,
    hunger = 50,
    sanity = TUNING.SANITY_HUGE,                    -- 50
    perishtime = TUNING.PERISH_MED,                 -- 10 days
}

local scaryparmentier = {
    name = "scaryparmentier",
    vanilla_art = "potatosouffle",
    foodtype = FOODTYPE.VEGGIE,
    health = 5,
    hunger = 90,
    sanity = TUNING.SANITY_TINY,                    -- 5
    perishtime = TUNING.PERISH_MED,                 -- 10 days
}

return MakeDish(spicyburger),
    MakeDish(sweetsmoothie),
    MakeDish(saltedcodsoup),
    MakeDish(spikyrolls),
    MakeDish(roastedvegetables),
    MakeDish(saltedcaramelcrepes),
    MakeDish(scaryparmentier)