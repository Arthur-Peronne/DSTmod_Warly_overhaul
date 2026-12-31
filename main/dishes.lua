-- The 15 exclusive dishes: recipes, stats and effects

local _require = GLOBAL.require

local function warly_only(test_fn)
    return function(cooker, names, tags)
        local chef = GLOBAL.WARLY_CURRENT_CHEF
        -- nil: nobody is cooking, another mod is only reading the recipe
        if chef == nil then chef = GLOBAL.ThePlayer end
        if chef ~= nil and (not chef or not chef:HasTag("masterchef")) then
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
cooking.recipes["cookpot"]["moqueca"] = moqueca
cooking.recipes["portablecookpot"]["moqueca"] = moqueca

-- ─── bonesoup (bone bouillon) ───────────────────────────────────────────────
-- Same stats as vanilla (32 HP / 150 hunger / 5 sanity): we only add
-- the warly_only restriction and the access from the regular crock pot.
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
-- Hunger 62.5 -> 75 (post-init below), and at least one real monster meat.
local monstertartare = {
    name = "monstertartare",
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
                buff.components.timer:SetTimeLeft("buffover", GLOBAL.WARLY_CONFIG.GetEffectDuration(eater))
            end
        end
    end
end)

cooking.recipes["cookpot"]["frogfishbowl"]        = frogfishbowl
cooking.recipes["portablecookpot"]["frogfishbowl"] = frogfishbowl


-- ─── gazpacho (asparagazpacho) ───────────────────────────────────────────────
-- Same stats as vanilla (3 HP / 25 hunger / 10 sanity).
-- The cold bonus is handled by the edible component
-- (temperature fields), without oneatenfn.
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
    temperatureduration = TUNING.TOTAL_DAY_TIME, -- 1 day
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
-- New recipe: 2 nightmare fuels + 1 veggie value (vanilla: 2 fuels + potato + onion)
-- Health 1 -> 5, set in the post-init below.
-- The vanilla oneatenfn still swaps health and sanity (in %).
local nightmarepie = {
    name = "nightmarepie",
    test = warly_only(function(cooker, names, tags)
        return names.nightmarefuel and names.nightmarefuel == 2
            and tags.veggie and tags.veggie >= 1
    end),
    priority   = 30,
    foodtype   = GLOBAL.FOODTYPE.VEGGIE,
    health     = TUNING.HEALING_TINY,   -- 1 (set to 5 by the post-init below)
    hunger     = TUNING.CALORIES_MED,   -- 25
    sanity     = TUNING.SANITY_TINY,    -- 5
    perishtime = TUNING.PERISH_MED,
    cooktime   = 2,
    weight     = 1,
    tags       = {"masterfood", "unsafefood"},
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

-- Replace the vanilla fade-out task with ours
local function StartGlowUpdate(inst)
    if inst._lighttask ~= nil then
        inst._lighttask:Cancel()
    end
    inst._lighttask = inst:DoPeriodicTask(GLOBAL.FRAMES, WormLightGreaterCustomUpdate, nil, 1)
    WormLightGreaterCustomUpdate(inst, 0)
end

AddPrefabPostInit("wormlight_light_fx_greater", function(inst)
    inst._warly_decayframe = GLOBAL.net_ushortint(inst.GUID, "warly_light_decayframe", "warlylightdecaydirty")

    if GLOBAL.TheWorld.ismastersim then
        local original_setprogress = inst.setprogress
        inst.setprogress = function(fx, percent)
            original_setprogress(fx, percent)
            StartGlowUpdate(fx)
        end
    else
        inst:ListenForEvent("lightdirty", StartGlowUpdate)
    end
end)


local spicyburger = {
    name = "spicyburger",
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
        local pomegranate = (names.pomegranate or 0) + (names.pomegranate_cooked or 0)
        if pomegranate < 2 then return false end
        -- Read after the pomegranate check, so that Craft Pot can find the recipe
        local cactus = (names.cactus_meat or 0) + (names.cactus_meat_cooked or 0)
        return cactus >= 1
            and not tags.meat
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
            and not tags.meat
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
    foodtype = GLOBAL.FOODTYPE.MEAT,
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

-- Craft Pot compatibility: it does not know the Archives crock pot
local AddCookingPot = GLOBAL.rawget(GLOBAL, "AddCookingPot")
if AddCookingPot ~= nil then
    AddCookingPot("archive_cookpot")
end