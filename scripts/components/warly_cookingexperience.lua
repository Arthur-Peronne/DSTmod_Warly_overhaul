require("warly_config")

-- Counts how many times Warly cooked each dish
local WCookingExperience = Class(function(self, inst)
    self.inst = inst
    self.cooks = {} -- e.g. { meatballs = 12, moqueca = 3 }
end)

function WCookingExperience:GetCooks(dish)
    return self.cooks[dish] or 0
end

function WCookingExperience:AddCook(dish)
    self.cooks[dish] = self:GetCooks(dish) + 1
end

-- 0 = never cooked (or duplication disabled), 1 = full experience
function WCookingExperience:GetProgress(dish)
    local max_cooks = WARLY_CONFIG.DUPLICATION_MAX_COOKS
    if not max_cooks then return 0 end
    return math.min(self:GetCooks(dish) / max_cooks, 1)
end

-- Random number of portions (1 to 5): the lower the roll, the better
function WCookingExperience:RollPortions(dish)
    local progress = self:GetProgress(dish)
    local roll = math.random() -- between 0 and 1
    local threshold = 0
    for portions = 5, 2, -1 do
        threshold = threshold + WARLY_CONFIG.DUPLICATION_CHANCES[portions] * progress
        if roll < threshold then
            return portions
        end
    end
    return 1
end

function WCookingExperience:OnSave()
    return { cooks = self.cooks }
end

function WCookingExperience:OnLoad(data)
    if data ~= nil and data.cooks ~= nil then
        self.cooks = data.cooks
    end
end

return WCookingExperience