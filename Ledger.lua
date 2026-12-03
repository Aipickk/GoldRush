local _, ns = ...
local L = ns.L

----------------------------------------------------------------------
-- Gold of every character of the account, how it moved today and this
-- week, and the gold goal of the character.
----------------------------------------------------------------------

local KEEP_SNAPS = 15
local charKey

local function CharKey()
    if not charKey then
        local name = UnitName and UnitName("player") or "?"
        local realm = GetRealmName and GetRealmName() or ""
        charKey = name .. " - " .. realm
    end
    return charKey
end

-- Writes this character's gold, and the gold it had at the end of each
-- day it was seen.
local function Snapshot()
    local key = CharKey()
    local c = ns.db.chars[key] or { snaps = {} }
    ns.db.chars[key] = c
    local _, class = UnitClass("player")
    c.name = UnitName("player")
    c.realm = GetRealmName and GetRealmName() or ""
    c.class = class
    c.level = UnitLevel("player")
    c.faction = UnitFactionGroup and UnitFactionGroup("player")
    c.money = GetMoney()
    c.t = time()
    c.snaps = c.snaps or {}
    c.snaps[ns.Today()] = c.money
    local limit = ns.Today(time() - KEEP_SNAPS * 86400)
    for day in pairs(c.snaps) do
        if day < limit then
            c.snaps[day] = nil
        end
    end
end

-- Gold a character had at the end of a day: its last snapshot on or
-- before that day.
local function MoneyOn(c, day)
    local best, bestDay
    for d, money in pairs(c.snaps or {}) do
        if d <= day and (not bestDay or d > bestDay) then
            best, bestDay = money, d
        end
    end
    return best
end

-- Total of the account, and its change since yesterday and since a week
-- ago (nil while there is nothing to compare with).
function ns.AccountGold()
    local today = ns.Today()
    local yesterday = ns.Today(time() - 86400)
    local weekAgo = ns.Today(time() - 7 * 86400)
    local total, dayBase, weekBase = 0, 0, 0
    local hasDay, hasWeek = false, false
    for _, c in pairs(ns.db.chars) do
        total = total + (c.money or 0)
        local y = MoneyOn(c, yesterday)
        local w = MoneyOn(c, weekAgo)
        dayBase = dayBase + (y or c.money or 0)
        weekBase = weekBase + (w or c.money or 0)
        hasDay = hasDay or y ~= nil
        hasWeek = hasWeek or w ~= nil
    end
    return total, hasDay and (total - dayBase) or nil, hasWeek and (total - weekBase) or nil, today
end

function ns.CharacterList()
    local list = {}
    for key, c in pairs(ns.db.chars) do
        list[#list + 1] = { key = key, c = c, me = key == CharKey() }
    end
    table.sort(list, function(a, b)
        if (a.c.money or 0) ~= (b.c.money or 0) then
            return (a.c.money or 0) > (b.c.money or 0)
        end
        return a.key < b.key
    end)
    return list
end

----------------------------------------------------------------------
-- Goal
----------------------------------------------------------------------

function ns.SetGoal(copper)
    if copper and copper > 0 then
        ns.char.goal = copper
        ns.Print(string.format(L["GOAL_SET"], ns.Money(copper)))
    else
        ns.char.goal = nil
        ns.Print(L["GOAL_CLEARED"])
    end
    if ns.Refresh then
        ns.Refresh()
    end
end

-- The farming rate the goal is worked out with: the session's, or else
-- the average of the last sessions and days.
function ns.FarmRate()
    local rate = ns.PerHour()
    if rate and rate > 0 then
        return rate, "session"
    end
    local value, secs = 0, 0
    for _, s in ipairs(ns.char.sessions or {}) do
        value, secs = value + (s.value or 0), secs + (s.active or 0)
    end
    if secs >= 600 then
        return value * 3600 / secs, "history"
    end
    return nil
end

-- goal, gold now, what is left, hours of farming left at the rate.
function ns.GoalStatus()
    local goal = ns.char.goal
    if not goal then
        return nil
    end
    local money = GetMoney()
    local left = math.max(0, goal - money)
    local rate, from = ns.FarmRate()
    local hours = (rate and rate > 0) and left / rate or nil
    return goal, money, left, hours, rate, from
end

----------------------------------------------------------------------
-- Summaries for the Ledger tab
----------------------------------------------------------------------

-- Places by gold per hour (an hour's worth of farming time needs at
-- least 5 minutes there).
function ns.PlaceList()
    local list = {}
    for name, p in pairs(ns.char.places or {}) do
        if (p.s or 0) >= 300 then
            list[#list + 1] = { name = name, value = p.v, secs = p.s, rate = p.v * 3600 / p.s }
        end
    end
    table.sort(list, function(a, b) return a.rate > b.rate end)
    return list
end

function ns.DayList()
    local list = {}
    for day, d in pairs(ns.char.days or {}) do
        if (d.v or 0) > 0 or (d.s or 0) > 0 then
            list[#list + 1] = { day = day, value = d.v, secs = d.s, rate = d.s >= 300 and d.v * 3600 / d.s or nil }
        end
    end
    table.sort(list, function(a, b) return a.day > b.day end)
    return list
end

-- Sessions; "best" sorts them by gold per hour.
function ns.SessionList(best)
    local list = {}
    for _, s in ipairs(ns.char.sessions or {}) do
        list[#list + 1] = { s = s, rate = s.value * 3600 / math.max(1, s.active) }
    end
    if best then
        table.sort(list, function(a, b) return a.rate > b.rate end)
    end
    return list
end

function ns.StartLedger()
    Snapshot()
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_MONEY")
    f:RegisterEvent("PLAYER_LEVEL_UP")
    f:RegisterEvent("PLAYER_LOGOUT")
    f:SetScript("OnEvent", Snapshot)
end
