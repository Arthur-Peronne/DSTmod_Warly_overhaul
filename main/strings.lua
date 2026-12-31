-- Names, descriptions and speeches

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
