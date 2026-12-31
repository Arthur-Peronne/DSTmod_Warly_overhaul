-- Warly himself: base stats, starting items, food memory, spices removed

-- === Base stats ===
-- Read by warly.lua when the character spawns, and by the character selection screen
TUNING.WARLY_HUNGER = 200
TUNING.WARLY_SANITY = 150
TUNING.WARLY_HUNGER_RATE_MODIFIER = 1

-- === Starting items ===
-- warly.lua reads this list when its file is loaded, which happens after modmain.lua.
-- The character selection screen reads it too.
TUNING.GAMEMODE_STARTING_ITEMS.DEFAULT.WARLY = {
    "portablecookpot_item", "pumpkin", "bird_egg", "tomato", "onion",
}

-- Tomato and onion have no icon under their own name: without this, the selection screen shows empty slots
TUNING.STARTING_ITEM_IMAGE_OVERRIDE.tomato = { atlas = "images/inventoryimages3.xml", image = "quagmire_tomato.tex" }
TUNING.STARTING_ITEM_IMAGE_OVERRIDE.onion  = { atlas = "images/inventoryimages3.xml", image = "quagmire_onion.tex" }

-- Option: start with the Chef Pouch equipped
if GetModConfigData("start_with_pouch") then
    AddPrefabPostInit("warly", function(inst)
        if inst.components.inventory == nil then return end -- server only

        local original_on_new_spawn = inst._OnNewSpawn
        inst._OnNewSpawn = function(player)
            if original_on_new_spawn ~= nil then
                original_on_new_spawn(player)
            end
            player.components.inventory:Equip(GLOBAL.SpawnPrefab("spicepack"))
        end
    end)
end

AddPrefabPostInit("warly", function(inst)
    -- === Vanilla traits removed ===
    inst:RemoveTag("expertchef")
    inst:RemoveTag("professionalchef")

    -- === FIFO food memory ===
    -- Network variable: must exist on the server and on every client
    inst._warly_mem_str = GLOBAL.net_string(inst.GUID, "warly_mem_queue", "warlymemqueueupdate")

    if inst.components.eater then

        -- Remove the vanilla food memory
        if inst.components.foodmemory then
            inst:RemoveComponent("foodmemory")
        end

        -- Attach new food memory FIFO
        inst:AddComponent("warly_foodmemory")

        -- Experience on each dish (dish duplication)
        inst:AddComponent("warly_cookingexperience")

        -- Send the memory size, then the dishes, to the HUD: "3,meatballs,moqueca"
        local function SyncMemory()
            local memory = inst.components.warly_foodmemory
            if memory == nil then return end
            local parts = { memory:GetMemorySize() }
            for _, dish in ipairs(memory.queue) do
                table.insert(parts, dish)
            end
            inst._warly_mem_str:set(table.concat(parts, ","))
        end
        inst:DoStaticTaskInTime(0, SyncMemory) -- initial state, once the save is loaded
        inst:DoPeriodicTask(10, SyncMemory)    -- the size grows with Warly's age

        -- Dish multiplier
        inst.components.eater.custom_stats_mod_fn = function(i, hp, hunger, sanity, food, feeder)
            local mult = i.components.warly_foodmemory:GetMultiplier(food.prefab)
            if GLOBAL.WARLY_CONFIG.IS_EXCLUSIVE[food.prefab] then
                -- "hunger" already includes the freshness penalty: apply the same one to the bonus
                local freshness = hunger / food.components.edible.hungervalue
                hunger = hunger + GLOBAL.WARLY_CONFIG.HUNGER_BONUS * freshness
            end
            return hp * mult, hunger * mult, sanity * mult
        end
        
        -- Refuse to eat if the food multiplier is 0 (4 occurrences in queue)
        local original_prefers = inst.components.eater.PrefersToEat
        inst.components.eater.PrefersToEat = function(self, food)
            if food ~= nil
                and not food:HasTag("potion")
                and inst.components.warly_foodmemory ~= nil
                and inst.components.warly_foodmemory:GetMultiplier(food.prefab) == 0
            then
                return false
            end
            return original_prefers(self, food)
        end

        -- Say SAME_OLD_5 only when the refusal is due to memory saturation
        inst:ListenForEvent("wonteatfood", function(i, data)
            if data.food ~= nil
                and inst.components.warly_foodmemory ~= nil
                and inst.components.warly_foodmemory:GetMultiplier(data.food.prefab) == 0
                and i.components.talker ~= nil
            then
                i.components.talker:Say(GLOBAL.GetString(i, "ANNOUNCE_EAT", "SAME_OLD_5"))
            end
        end)

        -- Save dish after every meal
        inst:ListenForEvent("oneat", function(i, data)
            if data.food ~= nil and not data.food:HasTag("potion") then
                local occ = i.components.warly_foodmemory:GetOccurrences(data.food.prefab)
                i.components.warly_foodmemory:RememberFood(data.food.prefab)
                SyncMemory()
                if occ > 0 and i.components.talker ~= nil then
                    local speech_keys = { "SAME_OLD_1", "SAME_OLD_2", "SAME_OLD_4", "SAME_OLD_5" }
                    i.components.talker:Say(GLOBAL.GetString(i, "ANNOUNCE_EAT", speech_keys[occ]))
                end
            end
        end)

    end
end)

AddPrefabPostInit("portablespicer_item", function(inst)
    if not GLOBAL.TheWorld or not GLOBAL.TheWorld.ismastersim then return end
    if inst.components.deployable ~= nil then
        inst.components.deployable.restrictedtag = "nobody"
    end
end)

AddPrefabPostInit("portableblender_item", function(inst)
    if not GLOBAL.TheWorld or not GLOBAL.TheWorld.ismastersim then return end
    if inst.components.deployable ~= nil then
        inst.components.deployable.restrictedtag = "nobody"
    end
end)


-- Disable crafting of spice equipment
local AllRecipes = GLOBAL.AllRecipes

if AllRecipes ~= nil then
    if AllRecipes["portablespicer_item"] ~= nil then
        AllRecipes["portablespicer_item"].builder_tag = "nobody"
    end
    if AllRecipes["portableblender_item"] ~= nil then
        AllRecipes["portableblender_item"].builder_tag = "nobody"
    end
end
