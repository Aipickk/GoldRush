local _, ns = ...

----------------------------------------------------------------------
-- Value of the farm spots, worked out with the player's own prices.
--
-- Each monster has its loot as Wowhead Forever recorded it: item,
-- chance in percent, and how many drop at once. Value per kill =
-- sum of chance x average count x value of one item. Coins aren't in
-- the data: they come on top.
----------------------------------------------------------------------

local SKINNING = 393

local function LootValue(list)
    local value, unknown, fromAuction = 0, 0, 0
    for _, drop in ipairs(list or {}) do
        local itemID, chance, low, high = drop[1], drop[2], drop[3] or 1, drop[4] or drop[3] or 1
        local unit, source = ns.ItemValue(itemID)
        local part = chance / 100 * (low + high) / 2 * unit
        value = value + part
        if not source then
            unknown = unknown + 1
        elseif source == "ah" then
            fromAuction = fromAuction + part
        end
    end
    return value, unknown, fromAuction
end

-- Loot value and skinning value of one kill of a monster.
function ns.MobValue(npcID)
    local mob = ns.MOBS[npcID]
    if not mob then
        return 0, 0, 0, 0
    end
    local loot, unknown, fromAuction = LootValue(mob.drops)
    local skin, skinUnknown = LootValue(mob.skin)
    return loot, skin, unknown + skinUnknown, fromAuction
end

function ns.CanSkin()
    return (ns.SkillRank(SKINNING) or 0) > 0
end

-- Average over the spot's monsters.
function ns.SpotValue(spot)
    local loot, skin, unknown, fromAuction, n = 0, 0, 0, 0, 0
    for _, npcID in ipairs(spot.mobs) do
        if ns.MOBS[npcID] then
            local l, s, u, a = ns.MobValue(npcID)
            loot, skin, unknown, fromAuction = loot + l, skin + s, unknown + u, fromAuction + a
            n = n + 1
        end
    end
    if n == 0 then
        return 0, 0, 0, 0
    end
    return loot / n, skin / n, unknown, fromAuction / n
end

local function FactionOK(spot)
    if not spot.faction then
        return true
    end
    return spot.faction == (UnitFactionGroup and UnitFactionGroup("player"))
end

-- Spots worth a look for the player: monsters from 12 levels below up
-- to 3 levels above, or every spot when "all" is on. Best first.
function ns.SpotList(all)
    local level = UnitLevel and UnitLevel("player") or 60
    local skinning = ns.CanSkin()
    local list = {}
    for _, spot in ipairs(ns.SPOTS) do
        if FactionOK(spot) and (all or (spot.min <= level + 3 and spot.max >= level - 12)) then
            local loot, skin, unknown, fromAuction = ns.SpotValue(spot)
            local total = loot + (skinning and skin or 0)
            list[#list + 1] = { spot = spot, loot = loot, skin = skin, total = total, unknown = unknown,
                fromAuction = fromAuction }
        end
    end
    table.sort(list, function(a, b)
        if a.total ~= b.total then
            return a.total > b.total
        end
        return a.spot.min < b.spot.min
    end)
    return list
end

-- The drops that weigh the most in a monster's value.
function ns.TopDrops(npcID, count)
    local mob = ns.MOBS[npcID]
    local list = {}
    for _, kind in ipairs({ "drops", "skin" }) do
        for _, drop in ipairs(mob and mob[kind] or {}) do
            local unit = ns.ItemValue(drop[1])
            local low, high = drop[3] or 1, drop[4] or drop[3] or 1
            list[#list + 1] = { id = drop[1], chance = drop[2], unit = unit,
                part = drop[2] / 100 * (low + high) / 2 * unit, skin = kind == "skin" }
        end
    end
    table.sort(list, function(a, b) return a.part > b.part end)
    while #list > (count or 6) do
        table.remove(list)
    end
    return list
end

-- Gathering materials, best value first; "rank" is the player's skill
-- in the matching profession, nil when not learned.
function ns.GatherList()
    local ranks = {}
    local list = {}
    for _, g in ipairs(ns.GATHER) do
        if ranks[g.line] == nil then
            ranks[g.line] = ns.SkillRank(g.line) or false
        end
        local value, source = ns.ItemValue(g.item)
        list[#list + 1] = { g = g, value = value, source = source, rank = ranks[g.line] or nil }
    end
    table.sort(list, function(a, b)
        if a.value ~= b.value then
            return a.value > b.value
        end
        return a.g.skill < b.g.skill
    end)
    return list
end
