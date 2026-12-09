local _, ns = ...
local L = ns.L

----------------------------------------------------------------------
-- Waylaid Crates and Merchant's Favor
--
-- Monsters from level 10 drop Waylaid Crates. Reading the label of a
-- plain Waylaid Crate tells which one it is; each one is filled with
-- any one bundle of its list, then taken to Dokimi (The Barrens,
-- Horde) or Marcy Baker (Redridge Mountains, Alliance) for Merchant's
-- Favor (currency 3402).
--
-- Data from Wowhead Forever, 4 December 2026: the "Use" text of each
-- crate (its bundles), the "A Sealed Crate" quests of Dokimi (the
-- Favor of each sealed crate) and the item ids of the materials.
-- Gathering crates (herbs, ore, textiles, curiosities) give 5, 10, 15
-- and 20 Favor; crafted ones (fabrics, ingots, parts) 10, 20, 30, 40.
----------------------------------------------------------------------

ns.CRATE_UNREAD = 248549

-- { id, level needed, Favor, bundles = { { itemID, count }, ... } }
ns.CRATES = {
    -- Apprentice
    { id = 248682, level = 10, favor = 5, bundles = { { 2447, 20 }, { 765, 20 }, { 2449, 10 }, { 785, 10 }, { 2450, 10 } } },
    { id = 248683, level = 10, favor = 5, bundles = { { 2770, 20 }, { 2771, 20 } } },
    { id = 248684, level = 10, favor = 5, bundles = { { 2589, 40 }, { 2318, 20 } } },
    { id = 248685, level = 10, favor = 5, bundles = { { 10940, 20 }, { 10939, 4 }, { 10978, 6 }, { 11084, 2 } } },
    { id = 248702, level = 10, favor = 10, bundles = { { 4231, 2 }, { 2996, 20 } } },
    { id = 248703, level = 10, favor = 10, bundles = { { 2840, 20 }, { 3576, 20 }, { 2841, 10 } } },
    { id = 248704, level = 10, favor = 10, bundles = { { 4359, 16 }, { 4361, 16 }, { 4363, 4 } } },
    -- Journeyman
    { id = 248686, level = 10, favor = 10, bundles = { { 3820, 10 }, { 2453, 10 }, { 3355, 10 }, { 3369, 10 }, { 3356, 10 } } },
    { id = 248687, level = 10, favor = 10, bundles = { { 2775, 10 }, { 2772, 20 } } },
    { id = 248688, level = 10, favor = 10, bundles = { { 2592, 20 }, { 4306, 40 }, { 2319, 20 } } },
    { id = 248689, level = 10, favor = 10, bundles = { { 11083, 20 }, { 11082, 4 }, { 11138, 6 }, { 11139, 2 } } },
    { id = 248705, level = 10, favor = 20, bundles = { { 2997, 6 }, { 4305, 10 }, { 4233, 2 } } },
    { id = 248706, level = 10, favor = 20, bundles = { { 2842, 10 }, { 3575, 20 } } },
    { id = 248707, level = 10, favor = 20, bundles = { { 4371, 8 }, { 4375, 7 }, { 4382, 4 }, { 10558, 45 } } },
    -- Expert
    { id = 248690, level = 20, favor = 15, bundles = { { 3357, 20 }, { 3818, 10 }, { 3821, 10 }, { 3358, 10 } } },
    { id = 248691, level = 20, favor = 15, bundles = { { 3819, 10 }, { 4625, 10 }, { 8831, 20 }, { 8836, 10 } } },
    { id = 248692, level = 20, favor = 15, bundles = { { 2776, 10 }, { 3858, 20 } } },
    { id = 248693, level = 20, favor = 15, bundles = { { 4338, 40 }, { 4234, 20 } } },
    { id = 248694, level = 20, favor = 15, bundles = { { 11137, 20 }, { 11135, 4 }, { 11177, 6 }, { 11178, 2 } } },
    { id = 248708, level = 20, favor = 30, bundles = { { 4339, 8 }, { 4236, 2 } } },
    { id = 248709, level = 20, favor = 30, bundles = { { 3860, 20 }, { 3859, 15 }, { 3577, 10 } } },
    { id = 248710, level = 20, favor = 30, bundles = { { 4387, 8 }, { 10559, 5 }, { 10560, 12 }, { 10561, 5 } } },
    -- Artisan
    { id = 248695, level = 35, favor = 20, bundles = { { 13464, 10 }, { 8838, 20 }, { 8839, 10 }, { 8845, 10 }, { 8846, 10 } } },
    { id = 248696, level = 35, favor = 20, bundles = { { 13463, 20 }, { 13465, 20 }, { 13466, 20 }, { 13467, 20 } } },
    { id = 248697, level = 35, favor = 20, bundles = { { 7911, 10 }, { 10620, 20 }, { 11370, 20 } } },
    { id = 248698, level = 35, favor = 20, bundles = { { 14047, 40 }, { 4304, 20 }, { 8170, 20 } } },
    { id = 248699, level = 35, favor = 20, bundles = { { 11176, 20 }, { 11175, 4 }, { 14343, 6 }, { 14344, 2 } } },
    { id = 248711, level = 35, favor = 40, bundles = { { 14048, 8 }, { 8172, 2 } } },
    { id = 248712, level = 35, favor = 40, bundles = { { 11371, 2 }, { 6037, 10 }, { 12359, 20 } } },
    { id = 248713, level = 35, favor = 40, bundles = { { 15994, 5 }, { 18631, 5 }, { 16000, 2 } } },
}

local byID = {}
for _, c in ipairs(ns.CRATES) do
    byID[c.id] = c
end

function ns.IsCrate(itemID)
    return byID[itemID] ~= nil or itemID == ns.CRATE_UNREAD
end

local function Count(itemID)
    if C_Item and C_Item.GetItemCount then
        return C_Item.GetItemCount(itemID) or 0
    end
    return GetItemCount and GetItemCount(itemID) or 0
end

-- One crate with the cost of each bundle and its cost per point of
-- Favor, the cheapest bundle first. The cost of a bundle is worked out
-- like the materials of a recipe: what selling them would bring when
-- the bags hold enough of them, otherwise what buying them costs.
function ns.CrateEntry(c)
    local options = {}
    for _, b in ipairs(c.bundles) do
        local cost, fills, missing, parts = ns.RecipeCost({ mats = { b } })
        local part = parts[1]
        options[#options + 1] = {
            id = b[1], need = b[2], cost = cost, per = cost / c.favor, missing = missing,
            fills = fills, have = part.have, source = part.source,
        }
    end
    table.sort(options, function(a, b)
        if a.missing ~= b.missing then
            return not a.missing
        end
        if a.per ~= b.per then
            return a.per < b.per
        end
        return a.id < b.id
    end)
    local best = options[1]
    local fills = 0
    for _, o in ipairs(options) do
        fills = fills + o.fills
    end
    return {
        c = c, options = options, best = (best and not best.missing) and best or nil,
        owned = Count(c.id), fills = fills, crateValue = ns.ItemValue(c.id),
    }
end

-- Every crate, the cheapest Favor first. Crates without any priced
-- bundle go to the end.
function ns.CrateList()
    local list = {}
    for _, c in ipairs(ns.CRATES) do
        list[#list + 1] = ns.CrateEntry(c)
    end
    table.sort(list, function(a, b)
        if (a.best ~= nil) ~= (b.best ~= nil) then
            return a.best ~= nil
        end
        if a.best and a.best.per ~= b.best.per then
            return a.best.per < b.best.per
        end
        if a.c.favor ~= b.c.favor then
            return a.c.favor > b.c.favor
        end
        return a.c.id < b.c.id
    end)
    return list
end

-- Unread crates in the bags: their label has to be read first.
function ns.UnreadCrates()
    return Count(ns.CRATE_UNREAD)
end

-- The crate a tooltip shows, or nil.
function ns.CrateInfo(itemID)
    local c = byID[itemID]
    return c and ns.CrateEntry(c) or nil
end

----------------------------------------------------------------------
-- WoW Forever hotfixes of 8 December 2026
--
-- Wool Cloth, Silk Cloth, Mageweave Cloth, Runecloth and Gold Power
-- Cores gave a sealed crate of a lower tier (less Favor) than the crate
-- they filled. Fixed: they now give the Favor of their crate, the
-- value Gold Rush already used.
--
-- Two one-time quests of Dokimi and Marcy Baker give Favor on top of
-- the crates (quest ids from Wowhead Forever, 9 December 2026: the
-- first id is the Alliance one, the second the Horde one).
----------------------------------------------------------------------

ns.CRATE_FIXED = { [2592] = true, [4306] = true, [4338] = true, [14047] = true, [10558] = true }

ns.WRIT_SEALED = { 262888, 262889, 262890 } -- Journeyman, Expert, Artisan

ns.CRATE_QUESTS = {
    { key = "hired", ids = { Alliance = 100360, Horde = 100361 }, favor = 25,
      after = { Alliance = 98247, Horde = 98248 }, afterKey = "QUEST_shipping" },
    { key = "deliveries", ids = { Alliance = 100362, Horde = 100363 }, favor = 30,
      afterQuest = "hired", afterKey = "QUEST_hired" },
}

local function QuestDone(id)
    if not id then
        return false
    end
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        return C_QuestLog.IsQuestFlaggedCompleted(id) and true or false
    end
    if IsQuestFlaggedCompleted then
        return IsQuestFlaggedCompleted(id) and true or false
    end
    return false
end

-- The name of a quest in the game's language when the client knows it.
function ns.QuestTitle(id, key)
    local title = id and C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)
    return (title and title ~= "") and title or L[key]
end

-- The quests not done yet, each with whether it can be taken now.
function ns.CrateQuests()
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local list, byKey = {}, {}
    for _, q in ipairs(ns.CRATE_QUESTS) do
        local id = q.ids[faction]
        byKey[q.key] = { q = q, id = id, done = QuestDone(id) }
    end
    for _, q in ipairs(ns.CRATE_QUESTS) do
        local e = byKey[q.key]
        if e.id then
            local prev
            if q.after then
                prev = QuestDone(q.after[faction])
            else
                prev = byKey[q.afterQuest].done
            end
            e.ready = prev
            if not e.done then
                list[#list + 1] = e
            end
        end
    end
    return list
end

-- The bundles of a crate that the hotfix of 8 December fixed.
function ns.CrateFixedItems(c)
    local items = {}
    for _, b in ipairs(c.bundles) do
        if ns.CRATE_FIXED[b[1]] then
            items[#items + 1] = b[1]
        end
    end
    return items
end
