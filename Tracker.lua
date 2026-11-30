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

function ns.ResetSession()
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
    end
    if ns.RefreshCounter then
        ns.RefreshCounter()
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
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_MONEY")
    f:RegisterEvent("CHAT_MSG_LOOT")
    for event in pairs(BUSY_EVENTS) do
        pcall(f.RegisterEvent, f, event)
    end
    f:SetScript("OnEvent", function(_, event, arg1)
        if event == "PLAYER_MONEY" then
            OnMoney()
        elseif event == "CHAT_MSG_LOOT" then
            OnLoot(arg1)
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
