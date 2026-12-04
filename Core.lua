local addonName, ns = ...
local L = ns.L

----------------------------------------------------------------------
-- Saved data
--
-- GoldRushDB (account): settings, window places, and the prices seen
-- at the auction house of each realm and faction.
-- GoldRushCharDB (character): the farming session.
----------------------------------------------------------------------

local DEFAULTS = {
    showCounter = true,
    lockCounter = false,
    tooltip = true,
    autoPause = true,
    spotsView = "mine",
    alertValue = 10000,
    alertSound = true,
}

local function NewSession()
    return { active = 0, money = 0, items = {}, lootValue = 0, zones = {}, started = time() }
end
ns.NewSession = NewSession

local function InitDB()
    GoldRushDB = GoldRushDB or {}
    GoldRushCharDB = GoldRushCharDB or {}
    local db, char = GoldRushDB, GoldRushCharDB
    for key, value in pairs(DEFAULTS) do
        if db[key] == nil then
            db[key] = value
        end
    end
    if db.spotsAll ~= nil then
        db.spotsView = db.spotsAll and "all" or "mine"
        db.spotsAll = nil
    end
    db.prices = db.prices or {}
    db.scans = db.scans or {}
    db.history = db.history or {}
    db.bargains = db.bargains or {}
    db.vendorBuy = db.vendorBuy or {}
    db.chars = db.chars or {}
    db.instances = db.instances or {}
    db.instances.entries = db.instances.entries or {}
    db.instances.active = db.instances.active or {}
    char.session = char.session or NewSession()
    char.session.items = char.session.items or {}
    char.session.zones = char.session.zones or {}
    char.sessions = char.sessions or {}
    char.days = char.days or {}
    char.places = char.places or {}
    char.recipes = char.recipes or {}
    char.cooldowns = char.cooldowns or {}
    char.bank = char.bank or {}
    char.mail = char.mail or {}
    ns.db, ns.char = db, char
end

----------------------------------------------------------------------
-- Text
----------------------------------------------------------------------

function ns.Print(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd200" .. L["TITLE"] .. "|r: " .. text)
end

local function Group(n)
    local s = tostring(math.floor(n))
    local sep = L["THOUSANDS"]
    local out = s:reverse():gsub("(%d%d%d)", "%1" .. sep:reverse()):reverse()
    if out:sub(1, #sep) == sep then
        out = out:sub(#sep + 1)
    end
    return out
end
ns.Group = Group

local GOLD_C, SILVER_C, COPPER_C = "|cffffd200", "|cffc7c7cf", "|cffeda55f"

-- "12g 34s 5c" with the usual coin colours; small amounts drop the
-- empty parts. Rounded to the copper.
function ns.Money(copper, noColor)
    copper = math.floor((copper or 0) + 0.5)
    local negative = copper < 0
    copper = math.abs(copper)
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    local parts = {}
    local function Add(value, unit, color)
        local text = (unit == "g" and Group(value) or tostring(value)) .. L["COIN_" .. unit]
        parts[#parts + 1] = noColor and text or (color .. text .. "|r")
    end
    if g > 0 then
        Add(g, "g", GOLD_C)
        if g < 100 and s > 0 then
            Add(s, "s", SILVER_C)
        end
    else
        if s > 0 then
            Add(s, "s", SILVER_C)
        end
        if c > 0 or s == 0 then
            Add(c, "c", COPPER_C)
        end
    end
    return (negative and "-" or "") .. table.concat(parts, " ")
end

function ns.Duration(seconds)
    seconds = math.floor(seconds or 0)
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    if h > 0 then
        return string.format(L["DURATION_H"], h, m)
    end
    return string.format(L["DURATION_M"], m)
end

-- "5 min ago", "3 h ago", "2 days ago".
function ns.Age(stamp)
    local age = math.max(0, time() - (stamp or 0))
    if age < 3600 then
        return string.format(L["AGE_MIN"], math.max(1, math.floor(age / 60)))
    elseif age < 86400 then
        return string.format(L["AGE_H"], math.floor(age / 3600))
    end
    return string.format(L["AGE_D"], math.floor(age / 86400))
end

-- Local calendar day, "2026-12-02", and a day number for price history.
function ns.Today(stamp)
    return date("%Y-%m-%d", stamp or time())
end

function ns.DayNumber(stamp)
    return math.floor((stamp or time()) / 86400)
end

-- "+12 %" / "-8 %".
function ns.SignedPercent(ratio)
    local pct = math.floor(ratio * 100 + 0.5)
    return (pct > 0 and "+" or "") .. pct .. " %"
end

-- "2 h 05 min", "3 days" for longer waits.
function ns.Wait(seconds)
    seconds = math.max(0, seconds or 0)
    if seconds >= 2 * 86400 then
        return string.format(L["WAIT_DAYS"], math.floor(seconds / 86400 + 0.5))
    end
    return ns.Duration(seconds)
end

function ns.ItemIcon(itemID)
    local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID)
    if not icon and GetItemIcon then
        icon = GetItemIcon(itemID)
    end
    return icon or 134400
end

function ns.ItemIDFromLink(link)
    return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

function ns.Percent(chance)
    local text = chance >= 10 and string.format("%d", math.floor(chance + 0.5)) or string.format("%.1f", chance)
    return (text:gsub("%.0$", ""):gsub("%.", L["DECIMAL"])) .. " %"
end

----------------------------------------------------------------------
-- Names the game knows in the player's language
----------------------------------------------------------------------

-- Item names come from the server: ask for them, listen for both
-- answer events and try again every second for a while, so a name
-- never stays on "Loading...".
local pendingItems, retryTicker = {}, nil

local function NameNow(itemID)
    local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)
    if not name and GetItemInfo then
        name = GetItemInfo(itemID)
    end
    return name
end

local function Request(itemID)
    if pendingItems[itemID] then
        return
    end
    pendingItems[itemID] = 0
    if C_Item and C_Item.RequestLoadItemDataByID then
        pcall(C_Item.RequestLoadItemDataByID, itemID)
    end
    if not retryTicker and C_Timer and C_Timer.NewTicker then
        retryTicker = C_Timer.NewTicker(1, function()
            local left = false
            for id, tries in pairs(pendingItems) do
                if NameNow(id) or tries > 30 then
                    pendingItems[id] = nil
                else
                    pendingItems[id] = tries + 1
                    left = true
                    if C_Item and C_Item.RequestLoadItemDataByID then
                        pcall(C_Item.RequestLoadItemDataByID, id)
                    end
                end
            end
            if ns.Refresh then
                ns.Refresh()
            end
            if not left then
                retryTicker:Cancel()
                retryTicker = nil
            end
        end)
    end
end

function ns.ItemName(itemID)
    local name = NameNow(itemID)
    if name then
        return name
    end
    Request(itemID)
    return (ns.ITEMS and ns.ITEMS[itemID]) or L["LOADING"]
end

function ns.ItemQuality(itemID)
    local quality = C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(itemID)
    if not quality and GetItemInfo then
        quality = select(3, GetItemInfo(itemID))
    end
    return quality
end

function ns.ColoredItem(itemID)
    local name = ns.ItemName(itemID)
    local quality = ns.ItemQuality(itemID)
    local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if color and color.hex then
        return color.hex .. name .. "|r"
    end
    return name
end

function ns.ZoneName(areaID)
    local name = C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(areaID)
    if type(name) == "table" then
        name = name.name
    end
    -- Some zone names come from the game as "Name (English name)": keep
    -- the player's language only.
    if type(name) == "string" then
        local locale = GetLocale and GetLocale() or "enUS"
        if locale ~= "enUS" and locale ~= "enGB" then
            local base, inner = name:match("^(.-)%s*%(([%a%s'%-]+)%)$")
            if base and base ~= "" and inner and not inner:find("[\128-\255]") then
                name = base
            end
        end
        if locale == "frFR" and name == "Thunder Bluff" then
            name = "Les Pitons-du-Tonnerre"
        end
    end
    return name or (ns.ZONES and ns.ZONES[areaID]) or tostring(areaID)
end

-- Creature names in the player's language, read from a creature
-- tooltip the game builds itself; on a French client the French name
-- from Locales/MobNamesFR.lua when the game does not know the creature
-- yet; English from the data otherwise.
local mobNames = {}
function ns.MobName(npcID)
    if mobNames[npcID] then
        return mobNames[npcID]
    end
    if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local ok, data = pcall(C_TooltipInfo.GetHyperlink, "unit:Creature-0-0-0-0-" .. npcID .. "-0")
        local line = ok and data and data.lines and data.lines[1]
        if line and type(line.leftText) == "string" and line.leftText ~= "" then
            mobNames[npcID] = line.leftText
            return line.leftText
        end
    end
    local fr = ns.MOB_NAMES_FR and ns.MOB_NAMES_FR[npcID]
    if fr then
        return fr
    end
    local mob = ns.MOBS and ns.MOBS[npcID]
    return mob and mob.name or tostring(npcID)
end

----------------------------------------------------------------------
-- Gathering skills (Herbalism 182, Mining 186, Skinning 393)
----------------------------------------------------------------------

function ns.SkillRank(skillLine)
    if GetProfessions and GetProfessionInfo then
        local list = { GetProfessions() }
        for i = 1, 6 do
            local index = list[i]
            if index then
                local _, _, rank, _, _, _, line = GetProfessionInfo(index)
                if line == skillLine then
                    return rank or 0
                end
            end
        end
    end
    local names = ns.SKILL_NAMES and ns.SKILL_NAMES[skillLine]
    if names and GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local name, header, _, rank = GetSkillLineInfo(i)
            if not header and name and names[name] then
                return rank or 0
            end
        end
    end
    return nil
end

----------------------------------------------------------------------
-- Events
----------------------------------------------------------------------

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
events:RegisterEvent("ITEM_DATA_LOAD_RESULT")
events:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        InitDB()
    elseif event == "PLAYER_LOGIN" then
        ns.StartTracker()
        ns.StartPrices()
        ns.StartInventory()
        ns.StartCrafting()
        ns.StartLedger()
        ns.StartDungeons()
        ns.HookTooltips()
        ns.CreateUI()
    elseif event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
        if arg1 and pendingItems[arg1] and ns.Refresh then
            pendingItems[arg1] = nil
            ns.Refresh()
        end
    end
end)

----------------------------------------------------------------------
-- Slash commands and addon compartment
----------------------------------------------------------------------

SLASH_GOLDRUSH1 = "/goldrush"
SLASH_GOLDRUSH2 = "/gr"
SLASH_GOLDRUSH3 = "/ruee"
SlashCmdList["GOLDRUSH"] = function(msg)
    msg = strlower(strtrim(msg or ""))
    if msg == "spots" or msg == "endroits" then
        ns.ShowWindow("spots")
    elseif msg == "gather" or msg == "recolte" or msg == "récolte" then
        ns.ShowWindow("gather")
    elseif msg == "sell" or msg == "vendre" then
        ns.ShowWindow("sell")
    elseif msg == "craft" or msg == "fabriquer" then
        ns.ShowWindow("craft")
    elseif msg == "crates" or msg == "caisses" or msg == "favor" or msg == "faveur" then
        ns.db.craftView = "crates"
        ns.ShowWindow("craft")
    elseif msg == "market" or msg == "marche" or msg == "marché" then
        ns.ShowWindow("market")
    elseif msg == "ledger" or msg == "bilan" then
        ns.ShowWindow("ledger")
    elseif msg == "scan" then
        if ns.atAuction then
            ns.StartScan()
        else
            ns.Print(L["SCAN_AT_AH"])
        end
    elseif msg == "junk" or msg == "gris" then
        ns.SellJunk()
    elseif msg:match("^goal") or msg:match("^objectif") then
        local amount = tonumber(msg:match("(%d+)"))
        ns.SetGoal(amount and amount * 10000 or nil)
    elseif msg == "pause" then
        ns.TogglePause()
    elseif msg == "new" or msg == "nouvelle" then
        ns.ResetSession()
    elseif msg == "counter" or msg == "compteur" then
        ns.SetCounterShown(not ns.db.showCounter)
    elseif msg == "reset" then
        ns.ResetPosition()
        ns.Print(L["RESET_DONE"])
    elseif msg == "minimap" or msg == "minicarte" then
        local m = ns.db.minimap or {}
        ns.SetMinimapButtonShown(m.hide == true)
    elseif msg == "help" or msg == "aide" or msg == "?" then
        ns.Print(L["HELP"])
    else
        ns.ToggleWindow()
    end
end

function GoldRush_OnAddonCompartmentClick()
    ns.ToggleWindow()
end

-- Profession names for the older skill list, when GetProfessions
-- doesn't have the profession.
ns.SKILL_NAMES = {
    [182] = { ["Herbalism"] = true, ["Herboristerie"] = true },
    [186] = { ["Mining"] = true, ["Minage"] = true },
    [393] = { ["Skinning"] = true, ["Dépeçage"] = true },
}
