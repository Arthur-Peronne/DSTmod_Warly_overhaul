-- Food memory display (HUD)

local _require = GLOBAL.require

AddClassPostConstruct("widgets/statusdisplays", function(self)
    if self.owner == nil or self.owner.prefab ~= "warly" then return end

    if not GetModConfigData("show_hud", true) then return end

    local x_offset = GetModConfigData("hud_offset_x", true) or 0
    local y_offset = GetModConfigData("hud_offset_y", true) or 0


    local Widget = _require("widgets/widget")
    local Image  = _require("widgets/image")
    local UIAnim = _require("widgets/uianim")

    local mem_net = self.owner._warly_mem_str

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

        -- The first element is the memory size, sent by the server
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

            -- Dark background (behind everything)
            local bg = slot:AddChild(UIAnim())
            bg:GetAnimState():SetBank("status_clear_bg")
            bg:GetAnimState():SetBuild("status_clear_bg")
            bg:GetAnimState():PlayAnimation("backing")
            bg:SetScale(SLOT_SCALE, SLOT_SCALE, 1)


            -- Dish icon (between background and frame)
            local prefab = queue[#queue + 1 - i]
            if prefab then
                local icon_name = (GLOBAL.WARLY_CONFIG.ICON_OVERRIDES and GLOBAL.WARLY_CONFIG.ICON_OVERRIDES[prefab]) or prefab
                local atlas = GLOBAL.GetInventoryItemAtlas(icon_name .. ".tex")
                if atlas then
                    local icon = slot:AddChild(Image(atlas, icon_name .. ".tex"))
                    icon:SetScale(ICON_SCALE, ICON_SCALE, 1)
                    icon:SetPosition(0, 1, 0)
                end
            end

            -- Golden frame (in front of the icon)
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


    local _SetGhostMode = self.SetGhostMode
    self.SetGhostMode = function(this, ghostmode)
        _SetGhostMode(this, ghostmode)
        if self.warly_memory then
            if ghostmode then self.warly_memory:Hide()
            else self.warly_memory:Show() end
        end
    end
end)
