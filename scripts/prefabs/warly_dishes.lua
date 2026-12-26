local assets = {
    Asset("ANIM", "anim/cook_pot_food.zip"),
    Asset("ANIM", "anim/warly_dishes_food.zip"),
--    Asset("INV_IMAGE", "spicyburger"),
}

local prefabs = {
    "spoiled_food",
}

local function spicyburger_fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddNetwork()

    MakeInventoryPhysics(inst)

    inst.AnimState:SetBank("cook_pot_food")

    inst.AnimState:SetBuild("warly_dishes_food")
    inst.AnimState:PlayAnimation("idle")
    inst.AnimState:OverrideSymbol("swap_food", "warly_dishes_food", "spicyburger")

    inst:AddTag("preparedfood")
    inst:AddTag("masterfood")

    MakeInventoryFloatable(inst)

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        return inst
    end

    inst:AddComponent("edible")
    inst.components.edible.healthvalue = TUNING.HEALING_SMALL          -- 3
    inst.components.edible.hungervalue = TUNING.CALORIES_LARGE         -- 37.5
    inst.components.edible.foodtype = FOODTYPE.MEAT
    inst.components.edible.sanityvalue = TUNING.SANITY_SMALL           -- 10
    inst.components.edible.temperaturedelta = TUNING.HOT_FOOD_BONUS_TEMP   -- +40°C
    inst.components.edible.temperatureduration = TUNING.TOTAL_DAY_TIME    -- 1 jour
    inst.components.edible.nochill = true

    inst:AddComponent("inspectable")
    inst:AddComponent("inventoryitem")

    inst:AddComponent("stackable")
    inst.components.stackable.maxsize = TUNING.STACK_SIZE_SMALLITEM

    inst:AddComponent("perishable")
    inst.components.perishable:SetPerishTime(TUNING.PERISH_FASTISH)
    inst.components.perishable:StartPerishing()
    inst.components.perishable.onperishreplacement = "spoiled_food"

    MakeSmallBurnable(inst)
    MakeSmallPropagator(inst)
    MakeHauntableLaunchAndPerish(inst)

    inst:AddComponent("bait")
    inst:AddComponent("tradable")

    return inst
end

return Prefab("spicyburger", spicyburger_fn, assets, prefabs)
