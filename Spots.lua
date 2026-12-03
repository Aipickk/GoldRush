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

-- Average over the spot's monsters. Dungeon spots weigh each monster
-- by how often it was killed (the common trash counts the most).
function ns.SpotValue(spot)
    local loot, skin, unknown, fromAuction, n = 0, 0, 0, 0, 0
    for _, npcID in ipairs(spot.mobs) do
        local mob = ns.MOBS[npcID]
        if mob then
            local w = spot.weighted and (mob.n or 1) or 1
            local l, s, u, a = ns.MobValue(npcID)
            loot, skin, unknown, fromAuction = loot + l * w, skin + s * w, unknown + u, fromAuction + a * w
            n = n + w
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
-- view: "mine" (open world, around the player's level), "all" (open
-- world, every level) or "dungeons" (dungeon trash, every level).
function ns.SpotList(view)
    local level = UnitLevel and UnitLevel("player") or 60
    local skinning = ns.CanSkin()
    local list = {}
    local spots = view == "dungeons" and ns.DUNGEON_SPOTS or ns.SPOTS
    for _, spot in ipairs(spots or {}) do
        if FactionOK(spot) and (view ~= "mine" or (spot.min <= level + 3 and spot.max >= level - 12)) then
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

-- Name of a spot; dungeons take the game's name of the dungeon.
function ns.SpotName(spot)
    local key = "SPOT_" .. spot.key
    local L = ns.L
    if L[key] ~= key then
        return L[key]
    end
    if spot.dungeon then
        return ns.ZoneName(spot.zone)
    end
    return key
end

-- The drops that weigh the most over a whole spot (chance averaged with
-- the same weights as its value).
function ns.SpotTopDrops(spot, count)
    local parts, chances, total = {}, {}, 0
    for _, npcID in ipairs(spot.mobs) do
        local mob = ns.MOBS[npcID]
        if mob then
            local w = spot.weighted and (mob.n or 1) or 1
            total = total + w
            for _, kind in ipairs({ "drops", "skin" }) do
                for _, drop in ipairs(mob[kind] or {}) do
                    local id = drop[1]
                    local low, high = drop[3] or 1, drop[4] or drop[3] or 1
                    chances[id] = (chances[id] or 0) + drop[2] * w
                    parts[id] = (parts[id] or 0) + drop[2] / 100 * (low + high) / 2 * ns.ItemValue(id) * w
                end
            end
        end
    end
    local list = {}
    for id, part in pairs(parts) do
        list[#list + 1] = { id = id, chance = chances[id] / math.max(1, total), unit = ns.ItemValue(id),
            part = part / math.max(1, total) }
    end
    table.sort(list, function(a, b) return a.part > b.part end)
    while #list > (count or 6) do
        table.remove(list)
    end
    return list
end

----------------------------------------------------------------------
-- Where the monsters are: for each monster, the point of its map where
-- the most of them stand (Wowhead Forever maps), and a waypoint there.
-- ns.MOB_POS[npcID] = { uiMapID, x, y, spawns }
----------------------------------------------------------------------

function ns.MobPos(npcID)
    return ns.MOB_POS and ns.MOB_POS[npcID]
end

function ns.PosText(pos)
    if not pos then
        return ""
    end
    return string.format("%.1f, %.1f", pos[2], pos[3])
end

-- The spot's meeting point: the busiest point of its monsters.
function ns.SpotPos(spot)
    if spot.dungeon then
        return nil
    end
    -- posMob: the monster that marks the spot best (one that lives only there).
    if spot.posMob and ns.MobPos(spot.posMob) then
        return ns.MobPos(spot.posMob)
    end
    local best
    for _, npcID in ipairs(spot.mobs) do
        local pos = ns.MobPos(npcID)
        if pos and (not best or (pos[4] or 0) > (best[4] or 0)) then
            best = pos
        end
    end
    return best
end

function ns.SetWaypoint(pos, title)
    if not pos then
        return
    end
    local L = ns.L
    local uiMap, x, y = pos[1], pos[2] / 100, pos[3] / 100
    local done = false
    if TomTom and TomTom.AddWaypoint then
        done = pcall(TomTom.AddWaypoint, TomTom, uiMap, x, y, { title = title, persistent = false, minimap = true, world = true })
    end
    if not done and C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
        done = pcall(function()
            C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(uiMap, x, y))
            if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
                C_SuperTrack.SetSuperTrackedUserWaypoint(true)
            end
        end)
    end
    local mapInfo = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(uiMap)
    local where = ((mapInfo and mapInfo.name) and (mapInfo.name .. " ") or "") .. ns.PosText(pos)
    ns.Print(string.format(done and L["WAYPOINT_SET"] or L["WAYPOINT_TEXT"], title or "", where))
end

function ns.SpotWaypoint(spot)
    ns.SetWaypoint(ns.SpotPos(spot), ns.SpotName(spot))
end

----------------------------------------------------------------------
-- Fishing: what one catch is worth in each zone with the player's
-- prices (Wowhead Forever fishing tables).
-- ns.FISHING = { { zone = areaID, n = catches seen, items = { { itemID, chance, low, high }, ... } } }
----------------------------------------------------------------------

function ns.FishingValue(z)
    local value, unknown = 0, 0
    for _, it in ipairs(z.items) do
        local unit, source = ns.ItemValue(it[1])
        if not source then
            unknown = unknown + 1
        end
        value = value + it[2] / 100 * ((it[3] or 1) + (it[4] or it[3] or 1)) / 2 * unit
    end
    return value, unknown
end

function ns.FishingList()
    local list = {}
    for _, z in ipairs(ns.FISHING or {}) do
        local value, unknown = ns.FishingValue(z)
        list[#list + 1] = { fishing = z, value = value, unknown = unknown }
    end
    table.sort(list, function(a, b) return a.value > b.value end)
    return list
end
