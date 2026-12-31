-- Dish duplication: extra portions, number and halo displayed on the pots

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
local function GetPortions(stewer)
    if not GLOBAL.WARLY_CONFIG.DUPLICATION_MAX_COOKS then return 1 end -- option OFF
    if stewer.product == nil or NO_DUPLICATION[stewer.product] then return 1 end
    return stewer.warly_portions or 1
end

AddComponentPostInit("stewer", function(self)
    local orig_start = self.StartCooking
    self.StartCooking = function(stewer, doer, ...)
        local was_busy = stewer.targettime ~= nil
        GLOBAL.WARLY_CURRENT_CHEF = doer -- read by warly_only() while vanilla picks the recipe
        orig_start(stewer, doer, ...)
        GLOBAL.WARLY_CURRENT_CHEF = nil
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
