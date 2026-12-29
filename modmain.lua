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
RegisterInventoryItemAtlas("images/inventoryimages/spicyburger.xml", "spicyburger.tex")
RegisterInventoryItemAtlas("images/inventoryimages/sweetsmoothie.xml", "sweetsmoothie.tex")
RegisterInventoryItemAtlas("images/inventoryimages/saltedcodsoup.xml", "saltedcodsoup.tex")
RegisterInventoryItemAtlas("images/inventoryimages/spikyrolls.xml", "spikyrolls.tex")
RegisterInventoryItemAtlas("images/inventoryimages/roastedvegetables.xml", "roastedvegetables.tex")

local _require = GLOBAL.require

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
    -- === PHASE 1 ===
    inst:RemoveTag("expertchef")
    inst:RemoveTag("professionalchef")

    -- === PHASE 2 : FIFO food memory===
    if inst.components.eater then

        -- Delete vanilla foodmemory vanilla
        if inst.components.foodmemory then
            inst:RemoveComponent("foodmemory")
        end

        -- Attach new food memory FIFO
        inst:AddComponent("warly_foodmemory")

        -- Experience on each dish (dish duplication)
        inst:AddComponent("warly_cookingexperience")

        -- Network variable (server only — guarded by eater component)
        inst._warly_mem_str = GLOBAL.net_string(inst.GUID, "warly_mem_queue", "warlymemqueueupdate")

        -- -- Send the initial queue state (needed for loaded saves where OnLoad populated the queue)
        -- inst:DoStaticTaskInTime(0, function()
        --     if inst.components.warly_foodmemory then
        --         inst._warly_mem_str:set(table.concat(inst.components.warly_foodmemory.queue, ","))
        --     end
        -- end)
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
--        inst.components.eater.custom_stats_mod_fn = function(i, hp, hunger, sanity, food, feeder)
--            local mult = i.components.warly_foodmemory:GetMultiplier(food.prefab)
--            return hp * mult, hunger * mult, sanity * mult
--        end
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
                -- inst._warly_mem_str:set(table.concat(i.components.warly_foodmemory.queue, ","))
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

AddPrefabPostInit("portableblender", function(inst)
    if not GLOBAL.TheWorld or not GLOBAL.TheWorld.ismastersim then return end
    if inst.components.prototyper ~= nil then
        inst.components.prototyper.restrictedtag = "nobody"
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

----

AddClassPostConstruct("widgets/statusdisplays", function(self)
    if self.owner == nil or self.owner.prefab ~= "warly" then return end

    if not GetModConfigData("show_hud", true) then return end

    local x_offset = GetModConfigData("hud_offset_x", true) or 0
    local y_offset = GetModConfigData("hud_offset_y", true) or 0

    -- local mem_size_opt = GetModConfigData("memory_size")

    local Widget = _require("widgets/widget")
    local Image  = _require("widgets/image")
    local UIAnim = _require("widgets/uianim")

    local mem_net = GLOBAL.net_string(self.owner.GUID, "warly_mem_queue", "warlymemqueueupdate")

    self.warly_memory = self:AddChild(Widget("warly_food_memory"))

    local SLOT_SCALE = 0.55
    local ICON_SCALE = 0.35
    local STEP       = 40

    -- N: number of slots
    local function PlaceMemory(N)
        local x, y
        local beside_clock = false -- true when the column stands next to the clock
        if GLOBAL.TheInput:ControllerAttached() or GLOBAL.Profile:GetIntegratedBackpack() then
        -- Backpack in the inventory bar: the right side is free
            local heart = self.heart:GetPosition()
            x = heart.x + 10
            y = heart.y - 116
        else
            -- Detached backpack: left of the hunger gauge
            local hunger = self.stomach:GetPosition()
            local boat = self.boatmeter:GetPosition()
            x = hunger.x - 55
            if boat.x < hunger.x then
                -- Vanilla gauges: stay above the boat gauge, grow upwards
                y = hunger.y - 6 + (N - 1) * STEP
                beside_clock = true
            else
                -- Combined Status: first slot aligned with the top of the hunger gauge
                y = hunger.y + 10
            end
        end
        self.warly_memory:SetPosition(x + x_offset, y + y_offset, 0)
        return beside_clock
    end

    local function RefreshIcons()

        self.warly_memory:KillAllChildren()

        local encoded = mem_net:value()
        local queue = {}
        if encoded and encoded ~= "" then
            for part in encoded:gmatch("[^,]+") do
                table.insert(queue, part)
            end
        end

        -- local N = GLOBAL.WARLY_CONFIG.MEMORY_SIZES[1]
        -- if mem_size_opt ~= nil and mem_size_opt ~= "default" then
        --     N = mem_size_opt
        -- elseif GLOBAL.TheWorld and GLOBAL.TheWorld.state then
        --     local cycles = GLOBAL.TheWorld.state.cycles
        --     local t = GLOBAL.WARLY_CONFIG.MEMORY_DAY_THRESHOLDS
        --     local s = GLOBAL.WARLY_CONFIG.MEMORY_SIZES
        --     if cycles >= t[2] then N = s[3]
        --     elseif cycles >= t[1] then N = s[2] end
        -- end
        -- The first element is the memory size, sent by the server
        -- local N = GLOBAL.tonumber(table.remove(queue, 1)) or GLOBAL.WARLY_CONFIG.MEMORY_SIZES[1]
        local N = GLOBAL.tonumber(table.remove(queue, 1) or "") or GLOBAL.WARLY_CONFIG.MEMORY_SIZES[1]

        local beside_clock = PlaceMemory(N)

        -- At night the moon covers the 4th slot: move this slot to the left of the moon
        local world = GLOBAL.TheWorld
        local avoid_moon = beside_clock and N >= 4
            and world.state.isnight and not world:HasTag("cave")

        for i = 1, N do
            local slot = self.warly_memory:AddChild(Widget("slot_" .. i))
            local slot_x = (i == 1 and avoid_moon) and -30 or 0
            slot:SetPosition(slot_x, -(i - 1) * STEP, 0)

            -- Fond sombre (derrière tout)
            local bg = slot:AddChild(UIAnim())
            bg:GetAnimState():SetBank("status_clear_bg")
            bg:GetAnimState():SetBuild("status_clear_bg")
            bg:GetAnimState():PlayAnimation("backing")
            bg:SetScale(SLOT_SCALE, SLOT_SCALE, 1)


            -- Icône du plat (entre fond et contour)
            local prefab = queue[#queue + 1 - i]
            if prefab then
                local icon_name = (GLOBAL.WARLY_CONFIG.ICON_OVERRIDES and GLOBAL.WARLY_CONFIG.ICON_OVERRIDES[prefab]) or prefab
                local atlas = GLOBAL.GetInventoryItemAtlas(icon_name .. ".tex")
                if atlas then
                    local icon = slot:AddChild(Image(atlas, icon_name .. ".tex"))
                    icon:SetScale(ICON_SCALE, ICON_SCALE, 1)
                    icon:SetPosition(0, 1, 0)
                end
                -- local atlas = GLOBAL.GetInventoryItemAtlas(prefab .. ".tex")
                -- if atlas then
                --     local icon = slot:AddChild(Image(atlas, prefab .. ".tex"))
                --     icon:SetScale(ICON_SCALE, ICON_SCALE, 1)
                --     icon:SetPosition(0, 1, 0)
                -- end
            end

            -- Contour doré (au premier plan, par-dessus l'icône)
            local frame = slot:AddChild(UIAnim())
            frame:GetAnimState():SetBank("status_meter")
            frame:GetAnimState():SetBuild("status_meter")
            frame:GetAnimState():PlayAnimation("frame")
            frame:SetScale(SLOT_SCALE, SLOT_SCALE, 1)
        end
    end

    self.inst:DoStaticTaskInTime(0, RefreshIcons)

    -- The backpack setting or the controller may have changed
    self.inst:ListenForEvent("continuefrompause", function()
        if self.warly_memory ~= nil then RefreshIcons() end
    end, GLOBAL.TheWorld)

    -- Nightfall and morning: the moon appears or disappears
    self.inst:WatchWorldState("isnight", function()
        if self.warly_memory ~= nil then RefreshIcons() end
    end)

    self.inst:ListenForEvent("warlymemqueueupdate", function()
        self.inst:DoStaticTaskInTime(0, function()
            if self.warly_memory ~= nil then RefreshIcons() end
        end)
    end, self.owner)

    -- self.inst:ListenForEvent("cycleschanged", function()
    --     self.inst:DoStaticTaskInTime(0, function()
    --         if self.warly_memory ~= nil then RefreshIcons() end
    --     end)
    -- end, GLOBAL.TheWorld)

    local _SetGhostMode = self.SetGhostMode
    self.SetGhostMode = function(this, ghostmode)
        _SetGhostMode(this, ghostmode)
        if self.warly_memory then
            if ghostmode then self.warly_memory:Hide()
            else self.warly_memory:Show() end
        end
    end
end)

-- === PHASE 4 : Plats exclusifs ===

AddComponentPostInit("stewer", function(self)
    local orig = self.StartCooking
    self.StartCooking = function(stewer, doer, ...)
        GLOBAL.WARLY_CURRENT_CHEF = doer
        orig(stewer, doer, ...)
        GLOBAL.WARLY_CURRENT_CHEF = nil
    end
end)

-- === Dish duplication ===

-- Never duplicated: failed dish, and the hat (not stackable, it would crash)
local NO_DUPLICATION = { wetgoop = true, batnosehat = true }

-- Number of portions, decided when the cooking starts
local function RollPortions(doer, product)
    local experience = doer ~= nil and doer.components.warly_cookingexperience or nil
    if experience == nil or product == nil or NO_DUPLICATION[product] then return 1 end

    local portions = experience:RollPortions(product)
    experience:AddCook(product) -- one cooking = 1 point, whatever the number of portions
    return portions
end

-- Portions currently in the pot (the product can change: spoiled or haunted)
-- local function GetPortions(stewer)
--     if stewer.product == nil or NO_DUPLICATION[stewer.product] then return 1 end
--     return stewer.warly_portions or 1
-- end
local function GetPortions(stewer)
    if not GLOBAL.WARLY_CONFIG.DUPLICATION_MAX_COOKS then return 1 end -- option OFF
    if stewer.product == nil or NO_DUPLICATION[stewer.product] then return 1 end
    return stewer.warly_portions or 1
end

AddComponentPostInit("stewer", function(self)
    local orig_start = self.StartCooking
    self.StartCooking = function(stewer, doer, ...)
        local was_busy = stewer.targettime ~= nil
        orig_start(stewer, doer, ...)
        if not was_busy then
            stewer.warly_portions = RollPortions(doer, stewer.product)
        end
    end

    -- Vanilla reads recipe.stacksize: change it during the harvest only, then restore it
    local orig_harvest = self.Harvest
    self.Harvest = function(stewer, harvester, ...)
        local recipe = stewer:GetRecipeForProduct()
        local portions = GetPortions(stewer)
        if not stewer.done or recipe == nil or portions <= 1 then
            return orig_harvest(stewer, harvester, ...)
        end

        local vanilla_stacksize = recipe.stacksize
        recipe.stacksize = (vanilla_stacksize or 1) * portions
        local result = orig_harvest(stewer, harvester, ...)
        recipe.stacksize = vanilla_stacksize
        stewer.warly_portions = nil
        return result
    end

    local orig_save = self.OnSave
    self.OnSave = function(stewer, ...)
        local data = orig_save(stewer, ...)
        data.warly_portions = stewer.warly_portions
        return data
    end

    local orig_load = self.OnLoad
    self.OnLoad = function(stewer, data, ...)
        stewer.warly_portions = data.warly_portions
        return orig_load(stewer, data, ...)
    end
end)

-- === Number of portions displayed on the pot: number + golden halo ===

-- up: height in the world, right: offset on screen, halo: animation name (without the number)
local POT_DISPLAY = {
    cookpot         = { up = 2.3, right = 32, halo = "cookpot" },
    archive_cookpot = { up = 2.3, right = 32, halo = "archive_cookpot" },
    portablecookpot = { up = 1.8, right = 26, halo = "portablecookpot" },
}

-- Brightness of the halo for each number of portions (0 = invisible, 1 = full)
local HALO_INTENSITY = { [2] = 0.75, [3] = 0.8, [4] = 0.85, [5] = 0.9 }

-- Local entity: each game client creates its own, nothing goes through the network
local function CreatePotChild(inst, name)
    local child = GLOBAL.CreateEntity(name)
    child.entity:AddTransform()
    child:AddTag("FX")
    child:AddTag("NOCLICK")
    child.persists = false
    child.entity:SetParent(inst.entity)
    return child
end

local function CreatePotLabel(inst, display)
    local label = CreatePotChild(inst, "warly_pot_label")
    label.entity:AddLabel()
    label.Label:SetFont(GLOBAL.NUMBERFONT)
    label.Label:SetFontSize(25)
    label.Label:SetColour(0.78, 0.72, 0.58) -- warm grey: pure white is too bright at night
    label.Label:SetWorldOffset(0, display.up, 0)
    label.Label:SetUIOffset(display.right, 0, 0)
    label.Label:Enable(false)
    return label
end

local function CreatePotHalo(inst)
    local halo = CreatePotChild(inst, "warly_pot_halo")
    halo.entity:AddAnimState()
    halo.AnimState:SetBank("warly_pot_halo")
    halo.AnimState:SetBuild("warly_pot_halo")
    halo.AnimState:SetFinalOffset(-1) -- drawn behind the pot
    halo:Hide()
    return halo
end

local function RefreshPotDisplay(inst)
    if inst._warly_label == nil then return end -- dedicated server: no screen

    -- Number of items (jellybeans: 3 per portion)
    local count = inst._warly_count:value()
    inst._warly_label.Label:SetText(tostring(count))
    inst._warly_label.Label:Enable(count > 1)

    -- Halo: depends on the portions only
    local portions = inst._warly_portions:value()
    local intensity = HALO_INTENSITY[portions]
    if intensity ~= nil then
        local anim = POT_DISPLAY[inst.prefab].halo .. "_" .. portions
        inst._warly_halo.AnimState:PlayAnimation(anim, true)
        inst._warly_halo.AnimState:SetMultColour(intensity, intensity, intensity, intensity)
        inst._warly_halo:Show()
    else
        inst._warly_halo:Hide()
    end
end

for pot, display in pairs(POT_DISPLAY) do
    AddPrefabPostInit(pot, function(inst)
        -- Server and client: the network variables must exist on both sides
        inst._warly_count    = GLOBAL.net_smallbyte(inst.GUID, "warly_pot.count", "warlypotdirty")
        inst._warly_portions = GLOBAL.net_tinybyte(inst.GUID, "warly_pot.portions", "warlypotdirty")

        if not GLOBAL.TheNet:IsDedicated() then
            inst._warly_label = CreatePotLabel(inst, display)
            inst._warly_halo  = CreatePotHalo(inst)
            inst:ListenForEvent("warlypotdirty", RefreshPotDisplay)
            inst:DoTaskInTime(0, RefreshPotDisplay)
        end

        -- Server only from here
        local stewer = inst.components.stewer
        if stewer == nil then return end

        local function SetDisplay(count, portions)
            inst._warly_count:set(count)
            inst._warly_portions:set(portions)
            RefreshPotDisplay(inst)
        end

        local function HideDisplay()
            SetDisplay(0, 0)
        end

        local function ShowDisplay()
            if not GLOBAL.WARLY_CONFIG.DUPLICATION_MAX_COOKS then return HideDisplay() end -- option OFF
            local recipe = stewer:GetRecipeForProduct()
            if recipe == nil then return HideDisplay() end
            local portions = GetPortions(stewer)
            local count = (recipe.stacksize or 1) * portions
            SetDisplay(math.min(count, 63), portions) -- 63: net_smallbyte limit
        end

        -- Run "extra" after an existing stewer function
        local function RunAfter(name, extra)
            local original = stewer[name]
            stewer[name] = function(...)
                if original ~= nil then original(...) end
                extra()
            end
        end

        RunAfter("ondonecooking",  ShowDisplay) -- cooking finished
        RunAfter("oncontinuedone", ShowDisplay) -- save loaded with a dish ready
        RunAfter("onspoil",        ShowDisplay) -- rotten: back to a single item
        RunAfter("onharvest",      HideDisplay)
        RunAfter("StopCooking",    HideDisplay) -- burnt pot
    end)
end

----- 

local function warly_only(test_fn)
    return function(cooker, names, tags)
        local chef = GLOBAL.WARLY_CURRENT_CHEF
        if chef == nil or not chef:HasTag("masterchef") then
            return false
        end
        return test_fn(cooker, names, tags)
    end
end

local moqueca = {
    name = "moqueca",
    test = warly_only(function(cooker, names, tags)
        return tags.fish and (names.onion or names.onion_cooked)
            and (names.tomato or names.tomato_cooked) and not tags.inedible
    end),
    priority = 30,
    foodtype = GLOBAL.FOODTYPE.MEAT,
    health  = TUNING.HEALING_HUGE,    -- 60
    hunger  = 90,
    sanity  = TUNING.SANITY_LARGE,    -- 33
    perishtime = TUNING.PERISH_FASTISH,
    cooktime = 2,
    potlevel = "low",
    weight = 1,
    tags = {"masterfood"},
    cookbook_category = "portablecookpot",
}

AddPrefabPostInit("moqueca", function(inst)
    if inst.components.edible then
        inst.components.edible.hungervalue = 90
    end
end)

local cooking = _require("cooking")
cooking.recipes["cookpot"] = cooking.recipes["cookpot"] or {}
cooking.recipes["cookpot"]["moqueca"] = moqueca
cooking.recipes["portablecookpot"]["moqueca"] = moqueca

-- ─── bonesoup (bone bouillon) ───────────────────────────────────────────────
-- Stats identiques au vanilla (32 HP / 150 faim / 5 sanité), on ajoute juste
-- la restriction warly_only et l'accès depuis le cookpot normal.
local bonesoup = {
    name = "bonesoup",
    test = warly_only(function(cooker, names, tags)
        return names.boneshard and names.boneshard == 2
            and (names.onion or names.onion_cooked)
            and (tags.inedible and tags.inedible < 3)
    end),
    priority  = 30,
    foodtype  = GLOBAL.FOODTYPE.MEAT,
    health    = TUNING.HEALING_MEDSMALL * 4,  -- 32
    hunger    = TUNING.CALORIES_LARGE * 4,    -- 150
    sanity    = TUNING.SANITY_TINY,           -- 5
    perishtime = TUNING.PERISH_MED,
    cooktime  = 2,
    weight    = 1,
    tags      = {"masterfood"},
    cookbook_category = "portablecookpot",
}
cooking.recipes["cookpot"]["bonesoup"]        = bonesoup
cooking.recipes["portablecookpot"]["bonesoup"] = bonesoup

-- ─── monstertartare ─────────────────────────────────────────────────────────
-- Seul changement : faim 62.5 → 75. On corrige via AddPrefabPostInit.
local monstertartare = {
    name = "monstertartare",
--    test = warly_only(function(cooker, names, tags)
--        return tags.monster and tags.monster >= 2 and not tags.inedible
--    end),
    test = warly_only(function(cooker, names, tags)
        -- At least one real monster meat (raw, cooked, dried); durian (monster=1) can fill the rest
        local monstermeats = (names.monstermeat or 0)
            + (names.monstermeat_cooked or 0)
            + (names.monstermeat_dried or 0)
        return monstermeats >= 1
            and tags.monster and tags.monster >= 2
            and not tags.inedible
    end),
    priority         = 30,
    foodtype         = GLOBAL.FOODTYPE.MEAT,
    secondaryfoodtype = GLOBAL.FOODTYPE.MONSTER,
    health    = -TUNING.HEALING_MED,        -- -20
    hunger    = 75,                          -- vs vanilla 62.5
    sanity    = -TUNING.SANITY_MEDLARGE,    -- -20
    perishtime = TUNING.PERISH_MED,
    cooktime  = 0.5,
    weight    = 1,
    tags      = {"masterfood", "monstermeat"},
    cookbook_category = "portablecookpot",
}

AddPrefabPostInit("monstertartare", function(inst)
    if inst.components.edible then
        inst.components.edible.hungervalue = 75
    end
end)

cooking.recipes["cookpot"]["monstertartare"]        = monstertartare
cooking.recipes["portablecookpot"]["monstertartare"] = monstertartare

-- ─── frogfishbowl (fish cordon bleu) ────────────────────────────────────────
local frogfishbowl = {
    name = "frogfishbowl",
    test = warly_only(function(cooker, names, tags)
        return ((names.froglegs and names.froglegs >= 2)
            or (names.froglegs_cooked and names.froglegs_cooked >= 2)
            or (names.froglegs and names.froglegs_cooked))
            and tags.fish and tags.fish >= 1
            and not tags.inedible
    end),
    priority   = 35,
    foodtype   = GLOBAL.FOODTYPE.MEAT,
    health     = TUNING.HEALING_MED,      -- 20
    hunger     = TUNING.CALORIES_LARGE,   -- 37.5
    sanity     = -TUNING.SANITY_SMALL,    -- -10
    perishtime = TUNING.PERISH_FASTISH,
    cooktime   = 2,
    weight     = 1,
    tags       = {"masterfood"},
    prefabs    = {"buff_moistureimmunity"},
    -- oneatenfn  = function(inst, eater)
    --     eater:AddDebuff("buff_moistureimmunity", "buff_moistureimmunity")
    --     local buff = eater.components.debuffable
    --         and eater.components.debuffable:GetDebuff("buff_moistureimmunity")
    --     if buff ~= nil and buff.components.timer ~= nil then
    --         buff.components.timer:SetTimeLeft("buffover", TUNING.TOTAL_DAY_TIME)
    --     end
    -- end,
    cookbook_category = "portablecookpot",
}

AddPrefabPostInit("frogfishbowl", function(inst)
    if inst.components.edible then
        local orig = inst.components.edible.oneaten
        inst.components.edible.oneaten = function(item, eater)
            if orig then orig(item, eater) end
            local buff = eater.components.debuffable
                and eater.components.debuffable:GetDebuff("buff_moistureimmunity")
            if buff ~= nil and buff.components.timer ~= nil then
--                buff.components.timer:SetTimeLeft("buffover", TUNING.TOTAL_DAY_TIME)
                buff.components.timer:SetTimeLeft("buffover", GLOBAL.WARLY_CONFIG.GetEffectDuration(eater))
            end
        end
    end
end)

cooking.recipes["cookpot"]["frogfishbowl"]        = frogfishbowl
cooking.recipes["portablecookpot"]["frogfishbowl"] = frogfishbowl


-- ─── gazpacho (asparagazpacho) ───────────────────────────────────────────────
-- Stats identiques au vanilla (3 HP / 25 faim / 10 sanité).
-- Les champs temperature/temperatureduration gèrent le bonus de froid directement
-- dans le composant edible, sans oneatenfn.
local gazpacho = {
    name = "gazpacho",
    test = warly_only(function(cooker, names, tags)
        return ((names.asparagus and names.asparagus >= 2)
            or (names.asparagus_cooked and names.asparagus_cooked >= 2)
            or (names.asparagus and names.asparagus_cooked))
            and tags.frozen and tags.frozen >= 2
    end),
    priority            = 30,
    foodtype            = GLOBAL.FOODTYPE.VEGGIE,
    health              = TUNING.HEALING_SMALL,          -- 3
    hunger              = TUNING.CALORIES_MED,           -- 25
    sanity              = TUNING.SANITY_SMALL,           -- 10
    temperature         = TUNING.COLD_FOOD_BONUS_TEMP,   -- -40
    temperatureduration = TUNING.TOTAL_DAY_TIME, -- 1 jour
    perishtime          = TUNING.PERISH_SLOW,
    cooktime            = 0.5,
    weight              = 1,
    tags                = {"masterfood", "fooddrink"},
    cookbook_category   = "portablecookpot",
}
cooking.recipes["cookpot"]["gazpacho"]        = gazpacho
cooking.recipes["portablecookpot"]["gazpacho"] = gazpacho

-- The prefab reads its edible values from the vanilla preparedfoods_warly table,
-- not from cooking.recipes: override the duration on the instance itself.
-- AddPrefabPostInit("gazpacho", function(inst)
--     if inst.components.edible then
--         inst.components.edible.temperatureduration = TUNING.TOTAL_DAY_TIME
--     end
-- end)
AddPrefabPostInit("gazpacho", function(inst)
    if inst.components.edible then
        local orig = inst.components.edible.oneaten
        inst.components.edible.oneaten = function(item, eater)
            if orig then orig(item, eater) end
            item.components.edible.temperatureduration = GLOBAL.WARLY_CONFIG.GetEffectDuration(eater)
        end
    end
end)


-- ─── nightmarepie (grim galette) ─────────────────────────────────────────────
-- Nouvelle recette : 2 nightmare fuels + 1 valeur végétale (vs vanilla : 2 NF + potato + onion)
-- HP corrigé via AddPrefabPostInit : HEALING_TINY (1) → 5
-- On conserve l'oneatenfn vanilla qui swape HP ↔ Sanité en %.
local nightmarepie = {
    name = "nightmarepie",
    test = warly_only(function(cooker, names, tags)
        return names.nightmarefuel and names.nightmarefuel == 2
            and tags.veggie and tags.veggie >= 1
    end),
    priority   = 30,
    foodtype   = GLOBAL.FOODTYPE.VEGGIE,
    health     = TUNING.HEALING_TINY,   -- 1 (écrasé par AddPrefabPostInit → 5)
    hunger     = TUNING.CALORIES_MED,   -- 25
    sanity     = TUNING.SANITY_TINY,    -- 5
    perishtime = TUNING.PERISH_MED,
    cooktime   = 2,
    weight     = 1,
    tags       = {"masterfood", "unsafefood"},
    oneatenfn  = function(inst, eater)
        if eater.components.sanity ~= nil
            and eater.components.health ~= nil
            and eater.components.oldager == nil
        then
            local sanity_pct = eater.components.sanity:GetPercent()
            local health_pct = eater.components.health:GetPercent()
            eater.components.sanity:DoDelta(
                health_pct * eater.components.sanity.max - eater.components.sanity.current)
            eater.components.health:DoDelta(
                sanity_pct * eater.components.health.maxhealth - eater.components.health.currenthealth,
                nil, "nightmarepie")
        end
    end,
    cookbook_category = "portablecookpot",
}

AddPrefabPostInit("nightmarepie", function(inst)
    if inst.components.edible then
        inst.components.edible.healthvalue = 5
    end
end)

cooking.recipes["cookpot"]["nightmarepie"]        = nightmarepie
cooking.recipes["portablecookpot"]["nightmarepie"] = nightmarepie

-- ─── voltgoatjelly (volt goat chaud-froid) ──────────────────────────────────
local voltgoatjelly = {
    name = "voltgoatjelly",
    test = warly_only(function(cooker, names, tags)
        return names.lightninggoathorn
            and tags.sweetener and tags.sweetener >= 1
            and tags.frozen   and tags.frozen   >= 1
    end),
    priority   = 30,
    foodtype   = GLOBAL.FOODTYPE.GOODIES,
    health     = TUNING.HEALING_SMALL,   -- 3
    hunger     = TUNING.CALORIES_LARGE,  -- 37.5
    sanity     = TUNING.SANITY_TINY,     -- 5 (vanilla = SANITY_SMALL = 10)
    perishtime = TUNING.PERISH_MED,
    cooktime   = 2,
    weight     = 1,
    tags       = {"masterfood"},
    prefabs    = {"buff_electricattack"},
    -- oneatenfn  = function(inst, eater)
    --     -- Buff électrique avec durée 1 jour complet
    --     eater:AddDebuff("buff_electricattack", "buff_electricattack")
    --     local buff = eater.components.debuffable
    --         and eater.components.debuffable:GetDebuff("buff_electricattack")
    --     if buff ~= nil and buff.components.timer ~= nil then
    --         buff.components.timer:SetTimeLeft("buffover", TUNING.TOTAL_DAY_TIME)
    --     end
    -- end,
    cookbook_category = "portablecookpot",
}

AddPrefabPostInit("voltgoatjelly", function(inst)
    if inst.components.edible then
        inst.components.edible.sanityvalue = 5
        local orig = inst.components.edible.oneaten
        inst.components.edible.oneaten = function(item, eater)
            if orig then orig(item, eater) end
            local buff = eater.components.debuffable
                and eater.components.debuffable:GetDebuff("buff_electricattack")
            if buff ~= nil and buff.components.timer ~= nil then
--                buff.components.timer:SetTimeLeft("buffover", TUNING.TOTAL_DAY_TIME)
                buff.components.timer:SetTimeLeft("buffover", GLOBAL.WARLY_CONFIG.GetEffectDuration(eater))
            end
        end
    end
end)

cooking.recipes["cookpot"]["voltgoatjelly"]        = voltgoatjelly
cooking.recipes["portablecookpot"]["voltgoatjelly"] = voltgoatjelly

local WORMLIGHT_DECAY_SECONDS = 60

-- glowberrymousse (glowberry mousse)
local glowberrymousse = {
    name = "glowberrymousse",
    test = warly_only(function(cooker, names, tags)
        return (names.wormlight or (names.wormlight_lesser and names.wormlight_lesser >= 2))
            and tags.fruit and tags.fruit >= 2
            and not tags.meat
            and not tags.inedible
    end),
    priority = 30,
    foodtype = GLOBAL.FOODTYPE.VEGGIE,
    health = TUNING.HEALING_SMALL,
    hunger = TUNING.CALORIES_MED,
    sanity = TUNING.SANITY_SMALL,
    perishtime = TUNING.PERISH_FASTISH,
    cooktime = 1,
    weight = 1,
    prefabs = {"wormlight_light_greater"},
    tags = {"masterfood"},
    cookbook_category = "portablecookpot",
}
cooking.recipes["cookpot"]["glowberrymousse"] = glowberrymousse
cooking.recipes["portablecookpot"]["glowberrymousse"] = glowberrymousse

-- Set the glow duration, and tell the clients when the fade-out starts
local function SetGlowDuration(light, duration)
    light.components.spell.duration = duration
    local fx = light.fx
    if fx ~= nil and fx._warly_decayframe ~= nil then
        local decay_start_seconds = math.max(0, duration - WORMLIGHT_DECAY_SECONDS)
        fx._warly_decayframe:set(math.floor(decay_start_seconds / GLOBAL.FRAMES + .5))
    end
end

AddPrefabPostInit("glowberrymousse", function(inst)
    if not inst.components.edible then return end
    local orig_oneaten = inst.components.edible.oneaten
    inst.components.edible.oneaten = function(item, eater)
        if orig_oneaten then orig_oneaten(item, eater) end
        if eater.wormlight ~= nil and eater.wormlight.components.spell ~= nil then
            SetGlowDuration(eater.wormlight, GLOBAL.WARLY_CONFIG.GetEffectDuration(eater))
        end
    end
end)

-- Vanilla only saves the elapsed time: save our duration too
AddPrefabPostInit("wormlight_light_greater", function(inst)
    if inst.components.spell == nil then return end
    inst.OnSave = function(light, data)
        data.warly_duration = light.components.spell.duration
    end
    inst.OnLoad = function(light, data)
        if data ~= nil and data.warly_duration ~= nil then
            SetGlowDuration(light, data.warly_duration)
        end
    end
    -- Resume at the real elapsed time (vanilla scales it to its own duration)
    inst.components.spell.resumefn = function(light)
        local frames = light.components.spell.lifetime / GLOBAL.FRAMES
        light.fx:setprogress(frames / light.fx._lightmaxframe)
    end
end)

local function WormLightGreaterCustomUpdate(inst, dframes)
    local decay_frames = math.floor(WORMLIGHT_DECAY_SECONDS / GLOBAL.FRAMES + .5)
    local decay_start = inst._warly_decayframe:value()

    local frame
    if inst._lightdead:value() then
        frame = math.ceil(inst._lightframe:value() * .9 + (decay_start + decay_frames) * .1)
    else
        frame = inst._lightframe:value() + (dframes or 0)
    end
    inst._lightframe:set_local(frame)

    if frame < decay_start then
        inst.Light:SetRadius(TUNING.WORMLIGHT_RADIUS)
    else
        local progress = math.min(1, (frame - decay_start) / decay_frames)
        inst.Light:SetRadius(TUNING.WORMLIGHT_RADIUS * (1 - progress))
        if progress >= 1 and inst._lighttask ~= nil then
            inst._lighttask:Cancel()
            inst._lighttask = nil
        end
    end
end

AddPrefabPostInit("wormlight_light_fx_greater", function(inst)
    inst._warly_decayframe = GLOBAL.net_ushortint(inst.GUID, "warly_light_decayframe", "warlylightdecaydirty")

    if not GLOBAL.TheWorld or GLOBAL.TheWorld.ismastersim then return end

    inst:ListenForEvent("lightdirty", function()
        if inst._lighttask ~= nil then
            inst._lighttask:Cancel()
            inst._lighttask = nil
        end
        inst._lighttask = inst:DoPeriodicTask(GLOBAL.FRAMES, WormLightGreaterCustomUpdate, nil, 1)
        WormLightGreaterCustomUpdate(inst, 0)
    end)
end)

local spicyburger = {
    name = "spicyburger",
--    overridesymbolname = "monstertartare",  -- icône empruntée dans la marmite pendant la cuisson
    overridebuild = "warly_dishes_food",
    test = warly_only(function(cooker, names, tags)
        local pepper_count = (names.pepper or 0) + (names.pepper_cooked or 0)
        return pepper_count >= 2
            and tags.meat and tags.meat >= 1
            and not tags.inedible
    end),
    priority = 30,
    foodtype = GLOBAL.FOODTYPE.MEAT,
    health = TUNING.HEALING_SMALL,
    hunger = TUNING.CALORIES_LARGE,
    sanity = TUNING.SANITY_SMALL,
    perishtime = TUNING.PERISH_FASTISH,
    cooktime = 1,
    weight = 1,
    tags = {"masterfood"},
    cookbook_category = "portablecookpot",
}
cooking.recipes["cookpot"]["spicyburger"] = spicyburger
cooking.recipes["portablecookpot"]["spicyburger"] = spicyburger

-- ─── sweetsmoothie ───────────────────────────────────────────────────────────
local sweetsmoothie = {
    name = "sweetsmoothie",
    overridebuild = "warly_dishes_food",
    test = warly_only(function(cooker, names, tags)
        return names.honey and names.honey >= 2
            and names.ice and names.ice >= 2
    end),
    priority = 30,
    foodtype = GLOBAL.FOODTYPE.VEGGIE,
    health = 5,
    hunger = 15,
    sanity = TUNING.SANITY_SMALL,
    perishtime = TUNING.PERISH_SLOW,
    cooktime = 0.5,
    weight = 1,
    tags = {"masterfood"},
    cookbook_category = "portablecookpot",
}
cooking.recipes["cookpot"]["sweetsmoothie"] = sweetsmoothie
cooking.recipes["portablecookpot"]["sweetsmoothie"] = sweetsmoothie

-- ─── saltedcodsoup ───────────────────────────────────────────────────────────
-- Salt is not a cooking ingredient in vanilla: register it so cookpots accept it
AddIngredientValues({"saltrock"}, {salt = 1})

local saltedcodsoup = {
    name = "saltedcodsoup",
    overridebuild = "warly_dishes_food",
    test = warly_only(function(cooker, names, tags)
        return tags.salt and tags.salt >= 2
            and tags.fish and tags.fish >= 1
            and not tags.inedible
    end),
    priority = 30,
    foodtype = GLOBAL.FOODTYPE.MEAT,
    health = TUNING.HEALING_MOREMEDSMALL,
    hunger = TUNING.CALORIES_LARGE,
    sanity = TUNING.SANITY_TINY,
    perishtime = TUNING.PERISH_SLOW,
    cooktime = 1,
    weight = 1,
    tags = {"masterfood"},
    cookbook_category = "portablecookpot",
}
cooking.recipes["cookpot"]["saltedcodsoup"] = saltedcodsoup
cooking.recipes["portablecookpot"]["saltedcodsoup"] = saltedcodsoup

-- ─── spikyrolls ──────────────────────────────────────────────────────────────
local spikyrolls = {
    name = "spikyrolls",
    overridebuild = "warly_dishes_food",
    test = warly_only(function(cooker, names, tags)
        local cactus = (names.cactus_meat or 0) + (names.cactus_meat_cooked or 0)
        local pomegranate = (names.pomegranate or 0) + (names.pomegranate_cooked or 0)
        return pomegranate >= 2
            and cactus >= 1
            and not tags.inedible
    end),
    priority = 30,
    foodtype = GLOBAL.FOODTYPE.VEGGIE,
    health = -TUNING.HEALING_SMALL,
    hunger = TUNING.CALORIES_MED,
    sanity = TUNING.SANITY_SMALL,
    perishtime = TUNING.PERISH_MED,
    cooktime = 1,
    weight = 1,
    tags = {"masterfood"},
    cookbook_category = "portablecookpot",
}
cooking.recipes["cookpot"]["spikyrolls"] = spikyrolls
cooking.recipes["portablecookpot"]["spikyrolls"] = spikyrolls

-- ─── roastedvegetables ───────────────────────────────────────────────────────

-- Vanilla value is 1/3; also applies to garlic-spiced foods
TUNING.BUFF_PLAYERABSORPTION_MODIFIER = 0.2

local roastedvegetables = {
    name = "roastedvegetables",
    overridebuild = "warly_dishes_food",
    test = warly_only(function(cooker, names, tags)
        local garlic = (names.garlic or 0) + (names.garlic_cooked or 0)
        -- Garlic itself counts as 1 veggie: 2 garlics + 1 veggie value = 3
        return garlic >= 2
            and tags.veggie and tags.veggie >= 3
            and not tags.inedible
    end),
    priority = 30,
    foodtype = GLOBAL.FOODTYPE.VEGGIE,
    health = TUNING.HEALING_MOREMEDSMALL,
    hunger = TUNING.CALORIES_MED,
    sanity = TUNING.SANITY_TINY,
    perishtime = TUNING.PERISH_FASTISH,
    cooktime = 1,
    weight = 1,
    tags = {"masterfood"},
    cookbook_category = "portablecookpot",
}
cooking.recipes["cookpot"]["roastedvegetables"] = roastedvegetables
cooking.recipes["portablecookpot"]["roastedvegetables"] = roastedvegetables

-- ─── saltedcaramelcrepes ─────────────────────────────────────────────────────
local saltedcaramelcrepes = {
    name = "saltedcaramelcrepes",
    overridesymbolname = "freshfruitcrepes",
    test = warly_only(function(cooker, names, tags)
        return tags.dairy and tags.dairy >= 1
            and names.honey
            and tags.fruit and tags.fruit >= 0.5
            and tags.salt and tags.salt >= 1
            and not tags.inedible
    end),
    priority = 30,
    foodtype = GLOBAL.FOODTYPE.VEGGIE,
    health = 50,
    hunger = 50,
    sanity = TUNING.SANITY_HUGE,
    perishtime = TUNING.PERISH_MED,
    cooktime = 2,
    potlevel = "high",
    weight = 1,
    tags = {"masterfood"},
    cookbook_category = "portablecookpot",
}
cooking.recipes["cookpot"]["saltedcaramelcrepes"] = saltedcaramelcrepes
cooking.recipes["portablecookpot"]["saltedcaramelcrepes"] = saltedcaramelcrepes

-- ─── scaryparmentier ─────────────────────────────────────────────────────────
local scaryparmentier = {
    name = "scaryparmentier",
    overridesymbolname = "potatosouffle",
    test = warly_only(function(cooker, names, tags)
        return (names.pumpkin or names.pumpkin_cooked)
            and (names.batwing or names.batwing_cooked)
            and tags.egg and tags.egg >= 1
            and not tags.inedible
    end),
    priority = 30,
    foodtype = GLOBAL.FOODTYPE.VEGGIE,
    health = 5,
    hunger = 90,
    sanity = TUNING.SANITY_TINY,
    perishtime = TUNING.PERISH_MED,
    cooktime = 2,
    potlevel = "low",
    weight = 1,
    tags = {"masterfood"},
    cookbook_category = "portablecookpot",
}
cooking.recipes["cookpot"]["scaryparmentier"] = scaryparmentier
cooking.recipes["portablecookpot"]["scaryparmentier"] = scaryparmentier

-- Vanilla Warly dishes replaced by the mod's own dishes
for _, name in ipairs({ "freshfruitcrepes", "potatosouffle", "dragonchilisalad" }) do
    cooking.recipes["portablecookpot"][name] = nil
end

-- Exclusive dishes also work in the Archives crock pot
for _, dish in ipairs(GLOBAL.WARLY_CONFIG.EXCLUSIVE_DISHES) do
    cooking.recipes["archive_cookpot"][dish] = cooking.recipes["cookpot"][dish]
end

-- === Option: exclusive dishes edible by everyone ===
-- Wigfrid and Wurt both accept GOODIES. Diet checks read the "edible_X" tags,
-- so an extra tag is enough and the real foodtype stays unchanged.
if GetModConfigData("universal_dishes") then
    for _, dish in ipairs(GLOBAL.WARLY_CONFIG.EXCLUSIVE_DISHES) do
        AddPrefabPostInit(dish, function(inst)
            if not GLOBAL.TheWorld.ismastersim then return end
            inst:AddTag("edible_" .. GLOBAL.FOODTYPE.GOODIES)
        end)
    end
end

-- === STRINGS : new dishes ===
-- STRINGS is not part of the mod sandbox, it must be read from GLOBAL
local STRINGS = GLOBAL.STRINGS

STRINGS.CHARACTER_DESCRIPTIONS.warly = "*Has his own line of custom portable cookware \n*Only eats gourmet food \n*Quickly tires of eating the same dish"

local function AddDishStrings(prefab, name, generic_desc, warly_desc)
    local key = string.upper(prefab)
    STRINGS.NAMES[key] = name
    STRINGS.CHARACTERS.GENERIC.DESCRIBE[key] = generic_desc
    STRINGS.CHARACTERS.WARLY.DESCRIBE[key] = warly_desc
end

AddDishStrings("spicyburger", "Spicy Burger",
    "My mouth is conducting a combustion experiment.",
    "Street food, elevated. With a little fire, naturellement!")

AddDishStrings("sweetsmoothie", "Sweet Smoothie",
    "Liquid motivation, now with a straw.",
    "Chilled, sweet, and ready for a hard day's work!")

AddDishStrings("saltedcodsoup", "Salted Cod Soup",
    "A saline solution to hunger.",
    "It feels like surfing a never-ending wave!")

STRINGS.CHARACTERS.GENERIC.ANNOUNCE_ATTACH_BUFF_WARLY_SPEED = "My legs feel lighter!"
STRINGS.CHARACTERS.GENERIC.ANNOUNCE_DETACH_BUFF_WARLY_SPEED = "Back to a normal walking pace."
STRINGS.CHARACTERS.WARLY.ANNOUNCE_ATTACH_BUFF_WARLY_SPEED = "Fast food, in the best sense!"
STRINGS.CHARACTERS.WARLY.ANNOUNCE_DETACH_BUFF_WARLY_SPEED = "Ah, back to a slow simmer."

AddDishStrings("spikyrolls", "Spiky Fruit Rolls",
    "It bites back.",
    "Mind the thorns. They are part of the experience!")

AddDishStrings("roastedvegetables", "Roasted Vegetables",
    "Armor from the inside.",
    "This fortifying garlic makes me invincible!")

AddDishStrings("saltedcaramelcrepes", "Salted Caramel Crepes",
    "Sweet and salty have reached equilibrium.",
    "Salted caramel, the pride of Bretagne!")

AddDishStrings("scaryparmentier", "Scary Parmentier",
    "Something in there used to flap.",
    "Do not ask what is under the crust, my friend.")

-- Inspecting a dish still in memory: add the vanilla "same old thing" line
local original_special_cases = GLOBAL.GetDescription_AddSpecialCases
GLOBAL.GetDescription_AddSpecialCases = function(ret, charactertable, inst, item, modifier)
    ret = original_special_cases(ret, charactertable, inst, item, modifier)
    local memory = type(inst) == "table" and inst.components.warly_foodmemory or nil
    if memory ~= nil and memory:GetOccurrences(item.prefab) > 0 then
        ret = (ret or "") .. STRINGS.CHARACTERS.WARLY.ANNOUNCE_FOODMEMORY
    end
    return ret
end