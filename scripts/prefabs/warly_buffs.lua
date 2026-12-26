-- Salted cod soup: +12,5% movement speed (same structure as vanilla foodbuffs.lua)
local SPEED_MULT = 1.125
local SPEED_KEY = "warly_speed"

local ATTACH_DATA = { buff = "ANNOUNCE_ATTACH_BUFF_WARLY_SPEED", priority = 1 }
local DETACH_DATA = { buff = "ANNOUNCE_DETACH_BUFF_WARLY_SPEED", priority = 1 }

local function OnAttached(inst, target)
    inst.entity:SetParent(target.entity)
    inst.Transform:SetPosition(0, 0, 0)
    inst:ListenForEvent("death", function()
        inst.components.debuff:Stop()
    end, target)

    if target.components.locomotor ~= nil then
        target.components.locomotor:SetExternalSpeedMultiplier(inst, SPEED_KEY, SPEED_MULT)
    end
    target:PushEvent("foodbuffattached", ATTACH_DATA)
end

-- Called when the dish is eaten again while the buff is still active
local function OnExtended(inst, target)
    inst.components.timer:StopTimer("buffover")
    inst.components.timer:StartTimer("buffover", TUNING.TOTAL_DAY_TIME)
    target:PushEvent("foodbuffattached", ATTACH_DATA)
end

local function OnDetached(inst, target)
    if target.components.locomotor ~= nil then
        target.components.locomotor:RemoveExternalSpeedMultiplier(inst, SPEED_KEY)
    end
    target:PushEvent("foodbuffdetached", DETACH_DATA)
    inst:Remove()
end

local function OnTimerDone(inst, data)
    if data.name == "buffover" then
        inst.components.debuff:Stop()
    end
end

local function fn()
    local inst = CreateEntity()

    -- Server only entity
    if not TheWorld.ismastersim then
        inst:DoTaskInTime(0, inst.Remove)
        return inst
    end

    inst.entity:AddTransform()
    inst.entity:Hide()
    inst.persists = false
    inst:AddTag("CLASSIFIED")

    inst:AddComponent("debuff")
    inst.components.debuff:SetAttachedFn(OnAttached)
    inst.components.debuff:SetExtendedFn(OnExtended)
    inst.components.debuff:SetDetachedFn(OnDetached)
    inst.components.debuff.keepondespawn = true

    inst:AddComponent("timer")
    inst.components.timer:StartTimer("buffover", TUNING.TOTAL_DAY_TIME)
    inst:ListenForEvent("timerdone", OnTimerDone)

    return inst
end

return Prefab("buff_warly_speed", fn)