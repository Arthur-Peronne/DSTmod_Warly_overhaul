-- warly_config.lua
-- Central configuration constants for the Warly Overhaul mod

WARLY_CONFIG = {

    -- FIFO memory queue size thresholds (in days survived by the player)
    MEMORY_DAY_THRESHOLDS = { 35, 70 },
    MEMORY_SIZES          = { 2, 3, 4 },

    -- Extra hunger for Warly on exclusive dishes (before the memory penalty)
    HUNGER_BONUS = 15,

    -- Buff duration multiplier for Warly (overwritten by the "buff_duration" mod option)
    BUFF_DURATION_BONUS = 1.5,

    -- Dish duplication: chance of getting N portions, at full experience on a dish
    -- (the rest, 70%, is a single portion). Average: 1.5 portions.
    DUPLICATION_CHANCES = { [2] = 0.16, [3] = 0.09, [4] = 0.04, [5] = 0.01 },

    -- Number of times a dish must be cooked to reach full experience
    -- (overwritten by the "duplication_max_cooks" mod option, false = no duplication)
    DUPLICATION_MAX_COOKS = 25,

    -- List of Warly's exclusive dishes (for the +15 hunger bonus)
    EXCLUSIVE_DISHES = {
        -- Feeding dishes
        "moqueca",            -- modified
        "saltedcaramelcrepes",-- new
        "bonesoup",           -- modified: bone bouillon
        "scaryparmentier",    -- new
        "monstertartare",     -- modified
        -- Status dishes (elements)
        "spicyburger",        -- new
        "gazpacho",           -- modified: asparagazpacho
        "frogfishbowl",       -- modified: fish cordon bleu
        "glowberrymousse",    -- modified
        -- Status dishes (stats)
        "nightmarepie",       -- modified: grim galette 
        -- Bonus dishes (utility)
        "sweetsmoothie",      -- new
        "saltedcodsoup",      -- new
        -- Bonus dishes (combat)
        "spikyrolls",         -- new
        "roastedvegetables",  -- new
        "voltgoatjelly", -- modified
    },

    -- Dishes borrowing a vanilla icon (used by the memory HUD)
    ICON_OVERRIDES = {
        saltedcaramelcrepes = "freshfruitcrepes",
        scaryparmentier     = "potatosouffle",
    },

}

-- Lookup table: IS_EXCLUSIVE["moqueca"] == true
WARLY_CONFIG.IS_EXCLUSIVE = {}
for _, dish in ipairs(WARLY_CONFIG.EXCLUSIVE_DISHES) do
    WARLY_CONFIG.IS_EXCLUSIVE[dish] = true
end

-- One day for everybody, longer for Warly
function WARLY_CONFIG.GetEffectDuration(eater)
    local bonus = eater.prefab == "warly" and WARLY_CONFIG.BUFF_DURATION_BONUS or 1
    return TUNING.TOTAL_DAY_TIME * bonus
end