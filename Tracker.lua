local _, ns = ...
local L = ns.L

----------------------------------------------------------------------
-- Farming session
--
-- Counts the coins picked up and the items looted while the session
-- runs, and the time spent. Gold per hour = (coins + value of the
-- items) / time. Money spent, and money from merchants, the auction
-- house, the mail and trades, is left out: only what the field gives.
----------------------------------------------------------------------

local lastMoney
local busy = {} -- windows open where money moves for other reasons
local zone -- where the player farms, in the player's language
local KEEP_DAYS = 60
local KEEP_SESSIONS = 40

local function Session()
    return ns.char.session
end

function ns.IsPaused()
    return Session().paused == true
end

-- Coins + items, the session's value right now.
function ns.SessionValue()
    local s = Session()
    local items = 0
    for itemID, count in pairs(s.items) do
        items = items + ns.ItemValue(itemID) * count
    end
    return s.money + items, s.money, items
end

function ns.PerHour()
    local s = Session()
    if s.active < 60 then
        return nil
    end
    local value = ns.SessionValue()
    return value * 3600 / s.active
end

function ns.TogglePause()
    local s = Session()
    s.paused = not s.paused
    s.autoPaused = nil
    ns.Print(s.paused and L["PAUSED"] or L["RESUMED"])
    if ns.Refresh then
        ns.Refresh()
    end
end

----------------------------------------------------------------------
-- History: what the field gave each day and in each place, and the
-- sessions that came before.
----------------------------------------------------------------------

local function CurrentZone()
    local name = GetRealZoneText and GetRealZoneText()
    if not name or name == "" then
        name = GetZoneText and GetZoneText() or nil
    end
    return (name and name ~= "") and name or nil
end

function ns.CurrentZone()
    return zone or CurrentZone()
end

local function DayEntry()
    local days = ns.char.days
    local key = ns.Today()
    local d = days[key]
    if not d then
        d = { v = 0, s = 0 }
        days[key] = d
        -- Forget days older than two months.
        local limit = ns.Today(time() - KEEP_DAYS * 86400)
        for k in pairs(days) do
            if k < limit then
                days[k] = nil
            end
        end
    end
    return d
end

local function PlaceEntry()
    local name = ns.CurrentZone()
    if not name then
        return nil
    end
    local p = ns.char.places[name]
    if not p then
        p = { v = 0, s = 0 }
        ns.char.places[name] = p
    end
    return p
end

-- Adds a gain (coins, or the value of loot when it was looted) to the
-- day and the place.
local function AddGain(value)
    if value <= 0 then
        return
    end
    local d = DayEntry()
    d.v = d.v + value
    local p = PlaceEntry()
    if p then
        p.v = p.v + value
    end
end

-- The place where the session spent the most time.
local function MainZone(s)
    local best, bestTime
    for name, secs in pairs(s.zones or {}) do
        if not bestTime or secs > bestTime then
            best, bestTime = name, secs
        end
    end
    return best
end

-- Keeps a finished session of at least five minutes.
local function Archive(s)
    if (s.active or 0) < 300 then
        return
    end
    local total = ns.SessionValue()
    local list = ns.char.sessions
    table.insert(list, 1, { start = s.started, active = s.active, money = s.money, value = total,
        zone = MainZone(s) })
    while #list > KEEP_SESSIONS do
        table.remove(list)
    end
end

function ns.PastSessions()
    return ns.char.sessions
end

function ns.ResetSession()
    Archive(ns.char.session)
    ns.char.session = ns.NewSession()
    ns.Print(L["SESSION_NEW"])
    if ns.Refresh then
        ns.Refresh()
    end
end

-- Items looted this session, best value first.
function ns.SessionItems()
    local list = {}
    for itemID, count in pairs(Session().items) do
        local value = ns.ItemValue(itemID)
        list[#list + 1] = { id = itemID, count = count, value = value, total = value * count }
    end
    table.sort(list, function(a, b)
        if a.total ~= b.total then
            return a.total > b.total
        end
        return a.id < b.id
    end)
    return list
end

----------------------------------------------------------------------
-- Loot lines: "You receive loot: [Item]x2."
----------------------------------------------------------------------

-- Turns a game string such as "You receive loot: %sx%d." into a pattern.
local function ToPattern(format)
    if type(format) ~= "string" then
        return nil
    end
    local pattern = format:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    pattern = pattern:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
    return "^" .. pattern .. "$"
end

local LOOT_MULTI = ToPattern(LOOT_ITEM_SELF_MULTIPLE)
local LOOT_ONE = ToPattern(LOOT_ITEM_SELF)

function ns.ParseLoot(text)
    if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then
        return nil
    end
    local link, count
    if LOOT_MULTI then
        link, count = text:match(LOOT_MULTI)
    end
    if not link and LOOT_ONE then
        link = text:match(LOOT_ONE)
    end
    if not link then
        return nil
    end
    local itemID = tonumber(link:match("item:(%d+)"))
    if not itemID then
        return nil
    end
    return itemID, tonumber(count) or 1
end

----------------------------------------------------------------------
-- Events
----------------------------------------------------------------------

local function Busy()
    for _, open in pairs(busy) do
        if open then
            return true
        end
    end
    return ns.atAuction == true
end

local function OnMoney()
    local now = GetMoney()
    if lastMoney and now > lastMoney and not Busy() and not ns.IsPaused() then
        Session().money = Session().money + (now - lastMoney)
        AddGain(now - lastMoney)
        if ns.RefreshCounter then
            ns.RefreshCounter()
        end
    end
    lastMoney = now
end

local function OnLoot(text)
    if ns.IsPaused() then
        return
    end
    local itemID, count = ns.ParseLoot(text)
    if itemID then
        local items = Session().items
        items[itemID] = (items[itemID] or 0) + count
        AddGain(ns.ItemValue(itemID) * count)
        if ns.RefreshCounter then
            ns.RefreshCounter()
        end
    end
end

-- One tick a second: time runs while the session isn't paused. With
-- the option on, being away (/afk) pauses it until the player is back.
local function Tick()
    local s = Session()
    if ns.db.autoPause and UnitIsAFK then
        local afk = UnitIsAFK("player") and true or false
        if afk and not s.paused then
            s.paused, s.autoPaused = true, true
        elseif not afk and s.autoPaused then
            s.paused, s.autoPaused = nil, nil
        end
    end
    if not s.paused then
        s.active = s.active + 1
        local d = DayEntry()
        d.s = d.s + 1
        local p = PlaceEntry()
        if p then
            p.s = p.s + 1
        end
        if zone then
            s.zones = s.zones or {}
            s.zones[zone] = (s.zones[zone] or 0) + 1
        end
    end
    if ns.RefreshCounter then
        ns.RefreshCounter()
    end
end

----------------------------------------------------------------------
-- Alert when something valuable lies in the loot window
----------------------------------------------------------------------

local alerted = {}

local function Alert(itemID, quantity, value)
    local text = string.format(L["ALERT_LOOT"], ns.ColoredItem(itemID) .. (quantity > 1 and (" x" .. quantity) or ""),
        ns.Money(value))
    if RaidNotice_AddMessage and RaidWarningFrame then
        RaidNotice_AddMessage(RaidWarningFrame, text, ChatTypeInfo and ChatTypeInfo["RAID_WARNING"] or { r = 1, g = 0.82, b = 0 })
    end
    ns.Print(text)
    if ns.db.alertSound ~= false and PlaySound then
        pcall(PlaySound, (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959, "Master")
    end
end

local function OnLootOpened()
    local threshold = ns.db.alertValue or 0
    if threshold <= 0 or not GetNumLootItems then
        return
    end
    local now = GetTime()
    for key, t in pairs(alerted) do
        if now - t > 300 then
            alerted[key] = nil
        end
    end
    for slot = 1, GetNumLootItems() do
        local itemID = GetLootSlotLink and ns.ItemIDFromLink(GetLootSlotLink(slot))
        if itemID then
            local _, _, quantity = GetLootSlotInfo(slot)
            quantity = quantity or 1
            local quality = ns.ItemQuality(itemID)
            local value = ns.ItemValue(itemID) * quantity
            local source = GetLootSourceInfo and GetLootSourceInfo(slot) or ""
            local key = tostring(source) .. ":" .. itemID
            if (value >= threshold or (quality or 0) >= 4) and not alerted[key] then
                alerted[key] = now
                Alert(itemID, quantity, value)
            end
        end
    end
end

local BUSY_EVENTS = {
    MERCHANT_SHOW = { "merchant", true }, MERCHANT_CLOSED = { "merchant", false },
    MAIL_SHOW = { "mail", true }, MAIL_CLOSED = { "mail", false },
    TRADE_SHOW = { "trade", true }, TRADE_CLOSED = { "trade", false },
    GUILDBANKFRAME_OPENED = { "guildbank", true }, GUILDBANKFRAME_CLOSED = { "guildbank", false },
}

function ns.StartTracker()
    lastMoney = GetMoney()
    zone = CurrentZone()
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_MONEY")
    f:RegisterEvent("CHAT_MSG_LOOT")
    f:RegisterEvent("LOOT_OPENED")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    for event in pairs(BUSY_EVENTS) do
        pcall(f.RegisterEvent, f, event)
    end
    f:SetScript("OnEvent", function(_, event, arg1)
        if event == "PLAYER_MONEY" then
            OnMoney()
        elseif event == "CHAT_MSG_LOOT" then
            OnLoot(arg1)
        elseif event == "LOOT_OPENED" then
            OnLootOpened()
        elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
            zone = CurrentZone()
        else
            local b = BUSY_EVENTS[event]
            if b then
                -- Money from a sale arrives just before the window closes.
                if b[2] then
                    busy[b[1]] = true
                else
                    C_Timer.After(1, function()
                        busy[b[1]] = false
                        lastMoney = GetMoney()
                    end)
                end
            end
        end
    end)
    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(1, Tick)
    end
end
