local _, ns = ...
local L = ns.L

----------------------------------------------------------------------
-- Look and layout
----------------------------------------------------------------------

local WIDTH, HEIGHT = 400, 570
local PAD = 14
local INNER = WIDTH - PAD * 2
local WHITE = "Interface\\Buttons\\WHITE8X8"
local LOGO = "Interface\\AddOns\\GoldRush\\Media\\Logo"
local ROW = 34

ns.OPTIONS = {
    logo = LOGO,
    angle = 200,
    checks = {
        { "OPT_COUNTER", function() return ns.db.showCounter end, function(v) ns.SetCounterShown(v, true) end },
        { "OPT_LOCK", function() return ns.db.lockCounter end, function(v) ns.db.lockCounter = v end },
        { "OPT_TOOLTIP", function() return ns.db.tooltip end, function(v) ns.db.tooltip = v end },
        { "OPT_AUTOPAUSE", function() return ns.db.autoPause end, function(v) ns.db.autoPause = v end },
    },
}

-- Treasure palette: deep brown with gold and copper.
local C = {
    bg         = { 0.065, 0.050, 0.035, 0.97 },
    border     = { 0.85, 0.66, 0.25, 1 },
    header     = { 0.095, 0.072, 0.045, 1 },
    card       = { 0.090, 0.070, 0.048, 0.92 },
    cardBorder = { 0.30, 0.23, 0.13, 1 },
    gold       = { 1.00, 0.82, 0.30 },
    text       = { 0.95, 0.93, 0.88 },
    muted      = { 0.70, 0.64, 0.55 },
    green      = { 0.50, 0.85, 0.45 },
    red        = { 0.95, 0.45, 0.40 },
    tabOn      = { 0.20, 0.15, 0.08, 1 },
    tabOff     = { 0.08, 0.06, 0.04, 1 },
    rowHover   = { 0.25, 0.19, 0.09, 0.6 },
}
for key, value in pairs(ns.THEME.colors) do
    C[key] = value
end

local frame, counter, scanButton
local ui = { pages = {} }

----------------------------------------------------------------------
-- Building blocks
----------------------------------------------------------------------

local function Paint(f, bg, border)
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    f:SetBackdropColor(unpack(bg))
    f:SetBackdropBorderColor(unpack(border or bg))
end

local function Box(parent, bg, border)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    Paint(f, bg, border)
    return f
end

local function Text(parent, font, color, wrapWidth)
    local t = parent:CreateFontString(nil, "OVERLAY", font)
    ns.ThemeFont(t, font)
    t:SetJustifyH("LEFT")
    t:SetTextColor(unpack(color or C.text))
    if wrapWidth then
        t:SetWidth(wrapWidth)
        t:SetWordWrap(true)
    else
        t:SetWordWrap(false)
    end
    return t
end

local function FlatButton(parent, width, height, label, small)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(width, height)
    Paint(b, C.tabOff, C.cardBorder)
    b.label = Text(b, small and "GameFontNormalSmall" or "GameFontNormal", C.gold)
    b.label:SetPoint("CENTER")
    b.label:SetText(label)
    b:SetScript("OnEnter", function(self) self:SetBackdropColor(unpack(C.tabOn)) end)
    b:SetScript("OnLeave", function(self)
        if not self.selected then
            self:SetBackdropColor(unpack(C.tabOff))
        end
    end)
    return b
end

local function Choose(buttons, key)
    for k, b in pairs(buttons) do
        b.selected = (k == key)
        b:SetBackdropColor(unpack(b.selected and C.tabOn or C.tabOff))
        b:SetBackdropBorderColor(unpack(b.selected and C.border or C.cardBorder))
    end
end

local function StatLine(parent, width)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(width, 18)
    row.label = Text(row, "GameFontHighlight", C.muted)
    row.label:SetPoint("LEFT", 0, 0)
    row.value = Text(row, "GameFontHighlight", C.text)
    row.value:SetPoint("RIGHT", 0, 0)
    row.value:SetJustifyH("RIGHT")
    return row
end

local function SetLine(line, label, value)
    line.label:SetText(label)
    line.value:SetText(value)
end

-- A scrolling list of rows made on demand by build(row).
local function ScrollList(parent, rowHeight, build)
    local box = Box(parent, C.card, C.cardBorder)
    local scroll = CreateFrame("ScrollFrame", nil, box)
    scroll:SetPoint("TOPLEFT", 4, -4)
    scroll:SetPoint("BOTTOMRIGHT", -4, 4)
    scroll:EnableMouseWheel(true)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(INNER - 8, rowHeight)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local max = math.max(0, content:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.min(max, math.max(0, self:GetVerticalScroll() - delta * rowHeight * 2)))
    end)
    box.rows = {}
    box.empty = Text(box, "GameFontHighlightSmall", C.muted, INNER - 24)
    box.empty:SetPoint("TOPLEFT", 12, -12)
    function box:Row(i)
        local row = self.rows[i]
        if not row then
            row = CreateFrame("Frame", nil, content)
            row:SetSize(INNER - 8, rowHeight)
            row:SetPoint("TOPLEFT", 0, -(i - 1) * rowHeight)
            row:EnableMouse(true)
            row.hover = row:CreateTexture(nil, "BACKGROUND")
            row.hover:SetAllPoints()
            row.hover:SetColorTexture(unpack(C.rowHover))
            row.hover:Hide()
            build(row)
            self.rows[i] = row
        end
        row:Show()
        return row
    end
    function box:Finish(count, emptyText)
        for i = count + 1, #self.rows do
            self.rows[i]:Hide()
        end
        content:SetHeight(math.max(rowHeight, count * rowHeight))
        if scroll:GetVerticalScroll() > math.max(0, count * rowHeight - scroll:GetHeight()) then
            scroll:SetVerticalScroll(0)
        end
        self.empty:SetShown(count == 0)
        self.empty:SetText(emptyText or "")
    end
    return box
end

local function HoverRow(row, onEnter)
    row:SetScript("OnEnter", function(self)
        self.hover:Show()
        onEnter(self)
    end)
    row:SetScript("OnLeave", function(self)
        self.hover:Hide()
        GameTooltip:Hide()
    end)
end

----------------------------------------------------------------------
-- Window position
----------------------------------------------------------------------

local function SavePosition(f, key)
    local left, top = f:GetLeft(), f:GetTop()
    if left and top then
        ns.db[key] = { "TOPLEFT", "BOTTOMLEFT", left, top }
    end
end

local function RestorePosition(f, key, point, x, y)
    f:ClearAllPoints()
    local pos = ns.db[key]
    if pos then
        f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        f:SetPoint(point, UIParent, point, x, y)
    end
end

function ns.ResetPosition()
    ns.db.position = nil
    ns.db.counterPosition = nil
    if frame then
        RestorePosition(frame, "position", "CENTER", 0, 30)
    end
    if counter then
        RestorePosition(counter, "counterPosition", "TOP", 180, -24)
    end
end

----------------------------------------------------------------------
-- Window shell
----------------------------------------------------------------------

local TABS = { "session", "spots", "gather" }

local function BuildShell()
    frame = CreateFrame("Frame", "GoldRushFrame", UIParent, "BackdropTemplate")
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    Paint(frame, C.bg, C.border)
    ns.ThemeDecorate(frame)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition(self, "position")
    end)
    frame:Hide()
    RestorePosition(frame, "position", "CENTER", 0, 30)
    tinsert(UISpecialFrames, "GoldRushFrame")

    local header = Box(frame, C.header, C.header)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(58)
    local line = header:CreateTexture(nil, "ARTWORK")
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetHeight(1)
    line:SetColorTexture(unpack(C.border))

    local logo = header:CreateTexture(nil, "ARTWORK")
    logo:SetSize(42, 42)
    logo:SetPoint("LEFT", 10, 0)
    logo:SetTexture(LOGO)

    local title = Text(header, "GameFontNormalLarge", C.gold)
    title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 10, -4)
    title:SetText(L["TITLE"])
    local subtitle = Text(header, "GameFontHighlightSmall", C.muted)
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    subtitle:SetText(L["SUBTITLE"])

    local close = CreateFrame("Button", nil, header, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function()
        frame:Hide()
    end)

    ui.tabs = {}
    local tabWidth = (INNER - 6 * (#TABS - 1)) / #TABS
    for i, key in ipairs(TABS) do
        local tab = FlatButton(frame, tabWidth, 26, L["TAB_" .. key:upper()])
        tab.key = key
        tab.underline = tab:CreateTexture(nil, "OVERLAY")
        tab.underline:SetPoint("BOTTOMLEFT", 1, 1)
        tab.underline:SetPoint("BOTTOMRIGHT", -1, 1)
        tab.underline:SetHeight(2)
        tab.underline:SetColorTexture(unpack(C.gold))
        tab:SetScript("OnClick", function(self)
            ns.SelectTab(self.key)
        end)
        tab:SetPoint("TOPLEFT", header, "BOTTOMLEFT", PAD - 1 + (i - 1) * (tabWidth + 6), -10)
        ui.tabs[key] = tab
    end

    ui.body = CreateFrame("Frame", nil, frame)
    ui.body:SetPoint("TOPLEFT", header, "BOTTOMLEFT", PAD - 1, -46)
    ui.body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -PAD, PAD + 30)

    ui.footer = Text(frame, "GameFontDisableSmall", C.muted, INNER)
    ui.footer:SetPoint("BOTTOM", 0, 8)
    ui.footer:SetJustifyH("CENTER")
end

-- The footer always says where the auction prices stand.
local function PriceStatus()
    local last = ns.LastScan()
    local count = ns.PriceCount()
    local extra = ""
    if Auctionator and Auctionator.API then
        extra = " " .. L["PRICES_AUCTIONATOR"]
    end
    if last then
        return string.format(L["PRICES_SCAN"], ns.Group(count), ns.Age(last)) .. extra
    elseif count > 0 then
        return string.format(L["PRICES_SEEN"], ns.Group(count)) .. extra
    end
    return L["PRICES_NONE"] .. extra
end

----------------------------------------------------------------------
-- Session page
----------------------------------------------------------------------

local function BuildSessionPage()
    local page = CreateFrame("Frame", nil, ui.body)
    page:SetAllPoints()

    page.big = Text(page, "GameFontNormalHuge", C.gold)
    page.big:SetPoint("TOP", 0, -2)
    page.big:SetJustifyH("CENTER")
    page.bigLabel = Text(page, "GameFontHighlightSmall", C.muted)
    page.bigLabel:SetPoint("TOP", page.big, "BOTTOM", 0, -2)
    page.bigLabel:SetText(L["PER_HOUR"])

    page.state = Text(page, "GameFontHighlightSmall", C.text)
    page.state:SetPoint("TOP", page.bigLabel, "BOTTOM", 0, -4)

    local card = Box(page, C.card, C.cardBorder)
    card:SetPoint("TOPLEFT", 0, -70)
    card:SetSize(INNER, 4 * 20 + 14)
    page.lines = {}
    for i = 1, 4 do
        local l = StatLine(card, INNER - 20)
        l:SetPoint("TOPLEFT", 10, -7 - (i - 1) * 20)
        page.lines[i] = l
    end

    local half = (INNER - 6) / 2
    page.pause = FlatButton(page, half, 24, L["PAUSE"])
    page.pause:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, -8)
    page.pause:SetScript("OnClick", function()
        ns.TogglePause()
    end)
    page.new = FlatButton(page, half, 24, L["NEW_SESSION"])
    page.new:SetPoint("TOPRIGHT", card, "BOTTOMRIGHT", 0, -8)
    page.new:SetScript("OnClick", function()
        ns.ResetSession()
    end)

    page.lootTitle = Text(page, "GameFontNormal", C.gold)
    page.lootTitle:SetPoint("TOPLEFT", page.pause, "BOTTOMLEFT", 0, -12)
    page.lootTitle:SetText(L["BEST_LOOT"])

    page.list = ScrollList(page, 22, function(row)
        row.name = Text(row, "GameFontHighlightSmall", C.text)
        row.name:SetPoint("LEFT", 6, 0)
        row.value = Text(row, "GameFontHighlightSmall", C.text)
        row.value:SetPoint("RIGHT", -6, 0)
        row.value:SetJustifyH("RIGHT")
        row.name:SetPoint("RIGHT", row.value, "LEFT", -8, 0)
        HoverRow(row, function(self)
            if self.itemID then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetItemByID(self.itemID)
                GameTooltip:Show()
            end
        end)
    end)
    page.list:SetPoint("TOPLEFT", page.lootTitle, "BOTTOMLEFT", 0, -6)
    page.list:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    return page
end

local function SourceMark(source)
    if source == "ah" then
        return " |cffffd200" .. L["MARK_AH"] .. "|r"
    elseif source == "vendor" then
        return " |cffaaaaaa" .. L["MARK_VENDOR"] .. "|r"
    end
    return " |cffaa6655?|r"
end

local function RefreshSessionPage(page)
    local s = ns.char.session
    local total, coins, items = ns.SessionValue()
    local perHour = ns.PerHour()
    page.big:SetText(perHour and ns.Money(perHour, true) or "-")
    if s.paused then
        page.state:SetText("|cffff7766" .. (s.autoPaused and L["STATE_AFK"] or L["STATE_PAUSED"]) .. "|r")
        page.pause.label:SetText(L["RESUME"])
    else
        page.state:SetText(perHour and L["STATE_RUNNING"] or L["STATE_WARMUP"])
        page.pause.label:SetText(L["PAUSE"])
    end
    SetLine(page.lines[1], L["LINE_TIME"], ns.Duration(s.active))
    SetLine(page.lines[2], L["LINE_COINS"], ns.Money(coins))
    SetLine(page.lines[3], L["LINE_ITEMS"], ns.Money(items))
    SetLine(page.lines[4], L["LINE_TOTAL"], ns.Money(total))

    local list = ns.SessionItems()
    local shown = math.min(#list, 60)
    for i = 1, shown do
        local e, row = list[i], page.list:Row(i)
        row.itemID = e.id
        local _, source = ns.ItemValue(e.id)
        row.name:SetText(ns.ColoredItem(e.id) .. (e.count > 1 and (" x" .. e.count) or ""))
        row.value:SetText(ns.Money(e.total) .. SourceMark(source))
    end
    page.list:Finish(shown, L["LOOT_EMPTY"])
end

----------------------------------------------------------------------
-- Spots page
----------------------------------------------------------------------

local function SpotTooltip(row)
    local e = row.entry
    if not e then
        return
    end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if e.dungeon then
        GameTooltip:AddLine(L["DUNGEON_" .. e.dungeon.key], 1, 0.82, 0)
        GameTooltip:AddLine(L["DUNGEON_" .. e.dungeon.key .. "_TEXT"], 1, 1, 1, true)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["DUNGEON_NOTE"], 0.7, 0.64, 0.55, true)
        GameTooltip:Show()
        return
    end
    local spot = e.spot
    GameTooltip:AddLine(L["SPOT_" .. spot.key], 1, 0.82, 0)
    GameTooltip:AddLine(ns.ZoneName(spot.zone) .. "  " .. string.format(L["LEVELS"], spot.min, spot.max), 1, 1, 1)
    for _, npcID in ipairs(spot.mobs) do
        local mob = ns.MOBS[npcID]
        local loot, skin = ns.MobValue(npcID)
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine(ns.MobName(npcID) .. " |cffaaaaaa(" .. mob.min .. "-" .. mob.max .. ")|r",
            ns.Money(loot) .. (skin > 0 and (" |cffaaaaaa+ " .. ns.Money(skin, true) .. "|r") or ""), 1, 1, 1, 1, 1, 1)
        for _, d in ipairs(ns.TopDrops(npcID, 4)) do
            GameTooltip:AddDoubleLine("   " .. ns.ColoredItem(d.id) .. " |cffaaaaaa" .. ns.Percent(d.chance)
                .. (d.skin and (" " .. L["SKINNED"]) or "") .. "|r", ns.Money(d.unit), 1, 1, 1, 0.9, 0.9, 0.9)
        end
    end
    GameTooltip:AddLine(" ")
    if spot.elite then
        GameTooltip:AddLine(L["NOTE_ELITE"], 1, 0.5, 0.4, true)
    end
    if spot.contested then
        GameTooltip:AddLine(L["NOTE_CONTESTED"], 1, 0.7, 0.4, true)
    end
    if L["SPOT_" .. spot.key .. "_TIP"] ~= "SPOT_" .. spot.key .. "_TIP" then
        GameTooltip:AddLine(L["SPOT_" .. spot.key .. "_TIP"], 0.9, 0.9, 0.8, true)
    end
    if e.unknown > 0 then
        GameTooltip:AddLine(string.format(L["UNKNOWN_PRICES"], e.unknown), 0.7, 0.64, 0.55, true)
    end
    GameTooltip:AddLine(L["SPOT_FOOTNOTE"], 0.7, 0.64, 0.55, true)
    GameTooltip:Show()
end

local function BuildSpotsPage()
    local page = CreateFrame("Frame", nil, ui.body)
    page:SetAllPoints()
    local half = (INNER - 6) / 2
    page.filter = {}
    for i, key in ipairs({ "mine", "all" }) do
        local b = FlatButton(page, half, 22, key == "mine" and L["SPOTS_MINE"] or L["SPOTS_ALL"], true)
        b:SetPoint("TOPLEFT", (i - 1) * (half + 6), 0)
        b:SetScript("OnClick", function()
            ns.db.spotsAll = (key == "all")
            ns.Refresh()
        end)
        page.filter[key] = b
    end
    page.hint = Text(page, "GameFontHighlightSmall", C.muted, INNER)
    page.hint:SetPoint("TOPLEFT", 0, -28)

    page.list = ScrollList(page, ROW, function(row)
        row.name = Text(row, "GameFontHighlight", C.text)
        row.name:SetPoint("TOPLEFT", 6, -3)
        row.value = Text(row, "GameFontHighlight", C.gold)
        row.value:SetPoint("TOPRIGHT", -6, -3)
        row.value:SetJustifyH("RIGHT")
        row.name:SetPoint("RIGHT", row.value, "LEFT", -8, 0)
        row.sub = Text(row, "GameFontDisableSmall", C.muted)
        row.sub:SetPoint("BOTTOMLEFT", 6, 4)
        row.extra = Text(row, "GameFontDisableSmall", C.muted)
        row.extra:SetPoint("BOTTOMRIGHT", -6, 4)
        row.extra:SetJustifyH("RIGHT")
        row.sub:SetPoint("RIGHT", row.extra, "LEFT", -8, 0)
        HoverRow(row, SpotTooltip)
    end)
    page.list:SetPoint("TOPLEFT", 0, -60)
    page.list:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    return page
end

local function ClassName(classFile)
    local names = LOCALIZED_CLASS_NAMES_MALE
    return (names and names[classFile]) or classFile
end

local function RefreshSpotsPage(page)
    local all = ns.db.spotsAll == true
    Choose(page.filter, all and "all" or "mine")
    local level = UnitLevel and UnitLevel("player") or 60
    local skinning = ns.CanSkin()
    page.hint:SetText(skinning and L["SPOTS_HINT_SKIN"] or L["SPOTS_HINT"])

    local entries = ns.SpotList(all)
    if all or level >= 55 then
        for _, d in ipairs(ns.DUNGEONS) do
            entries[#entries + 1] = { dungeon = d }
        end
    end
    for i, e in ipairs(entries) do
        local row = page.list:Row(i)
        row.entry = e
        if e.dungeon then
            local d = e.dungeon
            row.name:SetText(L["DUNGEON_" .. d.key])
            row.value:SetText(string.format(L["GOLD_PER_HOUR_GUIDE"], d.gold))
            row.sub:SetText(L["DUNGEON_TAG"] .. (d.class and (" - " .. ClassName(d.class)) or ""))
            row.extra:SetText(L["FROM_GUIDES"])
        else
            local spot = e.spot
            row.name:SetText(L["SPOT_" .. spot.key])
            row.value:SetText(ns.Money(e.total) .. " |cffaaaaaa" .. L["PER_KILL"] .. "|r")
            row.sub:SetText(ns.ZoneName(spot.zone) .. "  " .. string.format(L["LEVELS"], spot.min, spot.max)
                .. (spot.elite and ("  " .. L["ELITE"]) or ""))
            if e.skin > 0 and not skinning then
                row.extra:SetText(string.format(L["WITH_SKINNING"], ns.Money(e.skin, true)))
            elseif e.skin > 0 then
                row.extra:SetText(L["SKIN_INCLUDED"])
            else
                row.extra:SetText("")
            end
        end
    end
    page.list:Finish(#entries, L["SPOTS_EMPTY"])
end

----------------------------------------------------------------------
-- Gathering page
----------------------------------------------------------------------

local function GatherTooltip(row)
    local e = row.entry
    if not e then
        return
    end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(e.g.item)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(string.format(L["SKILL_NEEDED"], L["PROF_" .. e.g.line], e.g.skill), 1, 0.82, 0)
    local zones = {}
    for _, z in ipairs(e.g.zones) do
        zones[#zones + 1] = ns.ZoneName(z)
    end
    if #zones > 0 then
        GameTooltip:AddLine(table.concat(zones, ", "), 1, 1, 1, true)
    elseif L["GATHER_NOTE_" .. e.g.item] ~= "GATHER_NOTE_" .. e.g.item then
        GameTooltip:AddLine(L["GATHER_NOTE_" .. e.g.item], 1, 1, 1, true)
    end
    GameTooltip:Show()
end

local function BuildGatherPage()
    local page = CreateFrame("Frame", nil, ui.body)
    page:SetAllPoints()
    page.hint = Text(page, "GameFontHighlightSmall", C.muted, INNER)
    page.hint:SetPoint("TOPLEFT", 0, -2)
    page.hint:SetText(L["GATHER_HINT"])
    page.list = ScrollList(page, ROW, function(row)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(24, 24)
        row.icon:SetPoint("LEFT", 4, 0)
        row.name = Text(row, "GameFontHighlight", C.text)
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 6, 1)
        row.value = Text(row, "GameFontHighlight", C.gold)
        row.value:SetPoint("TOPRIGHT", -6, -3)
        row.value:SetJustifyH("RIGHT")
        row.name:SetPoint("RIGHT", row.value, "LEFT", -8, 0)
        row.sub = Text(row, "GameFontDisableSmall", C.muted)
        row.sub:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 6, -1)
        row.sub:SetPoint("RIGHT", -6, 0)
        HoverRow(row, GatherTooltip)
    end)
    page.list:SetPoint("TOPLEFT", 0, -34)
    page.list:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    return page
end

local function RefreshGatherPage(page)
    local list = ns.GatherList()
    for i, e in ipairs(list) do
        local row = page.list:Row(i)
        row.entry = e
        local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(e.g.item)
        row.icon:SetTexture(icon or 134400)
        row.name:SetText(ns.ColoredItem(e.g.item))
        row.value:SetText(e.value > 0 and (ns.Money(e.value) .. SourceMark(e.source)) or "-")
        local prof = L["PROF_" .. e.g.line]
        if e.rank == nil then
            row.sub:SetText(string.format(L["SKILL_SHORT"], prof, e.g.skill))
            row.icon:SetDesaturated(true)
        elseif e.rank >= e.g.skill then
            row.sub:SetText("|cff80d873" .. string.format(L["SKILL_OK"], prof, e.g.skill) .. "|r")
            row.icon:SetDesaturated(false)
        else
            row.sub:SetText("|cffff7766" .. string.format(L["SKILL_MISSING"], prof, e.g.skill, e.rank) .. "|r")
            row.icon:SetDesaturated(true)
        end
    end
    page.list:Finish(#list)
end

----------------------------------------------------------------------
-- Pocket counter: gold per hour of the session
----------------------------------------------------------------------

local function CounterTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(L["TITLE"])
    local s = ns.char.session
    local total, coins, items = ns.SessionValue()
    GameTooltip:AddDoubleLine(L["LINE_TIME"], ns.Duration(s.active), 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddDoubleLine(L["LINE_COINS"], ns.Money(coins), 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddDoubleLine(L["LINE_ITEMS"], ns.Money(items), 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddDoubleLine(L["LINE_TOTAL"], ns.Money(total), 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L["TT_HINT_LEFT"], 0.7, 0.64, 0.55)
    GameTooltip:AddLine(L["TT_HINT_RIGHT"], 0.7, 0.64, 0.55)
    GameTooltip:AddLine(L["TT_HINT_SHIFT"], 0.7, 0.64, 0.55)
    GameTooltip:AddLine(ns.db.lockCounter and L["TT_HINT_LOCKED"] or L["TT_HINT_DRAG"], 0.7, 0.64, 0.55)
    GameTooltip:Show()
end

local function BuildCounter()
    counter = CreateFrame("Button", "GoldRushCounter", UIParent, "BackdropTemplate")
    counter:SetSize(150, 30)
    counter:SetFrameStrata("LOW")
    counter:SetClampedToScreen(true)
    Paint(counter, C.bg, C.cardBorder)
    counter:SetMovable(true)
    counter:RegisterForDrag("LeftButton")
    counter:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    counter:SetScript("OnDragStart", function(self)
        if not ns.db.lockCounter then
            self:StartMoving()
        end
    end)
    counter:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition(self, "counterPosition")
    end)
    counter:SetScript("OnClick", function(_, button)
        if IsShiftKeyDown() then
            ns.TogglePause()
        elseif button == "RightButton" then
            ns.OpenSettings()
        else
            ns.ToggleWindow()
        end
    end)
    counter:SetScript("OnEnter", CounterTooltip)
    counter:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    local icon = counter:CreateTexture(nil, "ARTWORK")
    icon:SetSize(22, 22)
    icon:SetPoint("LEFT", 5, 0)
    icon:SetTexture(LOGO)
    counter.text = Text(counter, "GameFontHighlight", C.text)
    counter.text:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    counter.text:SetPoint("RIGHT", -6, 0)
    RestorePosition(counter, "counterPosition", "TOP", 180, -24)
end

local lastWindowRefresh = 0

function ns.RefreshCounter()
    if counter and counter:IsShown() then
        local perHour = ns.PerHour()
        local text = perHour and (ns.Money(perHour) .. " " .. L["PER_HOUR_SHORT"]) or L["COUNTER_WARMUP"]
        if ns.IsPaused() then
            text = "|cffff7766" .. L["COUNTER_PAUSED"] .. "|r"
        end
        counter.text:SetText(text)
    end
    if frame and frame:IsShown() and ns.db.tab == "session" and GetTime() - lastWindowRefresh > 1 then
        lastWindowRefresh = GetTime()
        ns.Refresh()
    end
end

function ns.SetCounterShown(show, quiet)
    ns.db.showCounter = show and true or false
    if counter then
        counter:SetShown(ns.db.showCounter)
        ns.RefreshCounter()
    end
    if not quiet then
        ns.Print(ns.db.showCounter and L["COUNTER_ON"] or L["COUNTER_OFF"])
    end
end

----------------------------------------------------------------------
-- Scan button on the auction house
----------------------------------------------------------------------

function ns.RefreshScanButton()
    if not scanButton then
        return
    end
    local wait = ns.ScanWait()
    if ns.IsScanning() then
        scanButton:SetText(L["SCAN_RUNNING"])
        scanButton:Disable()
    elseif wait > 0 then
        scanButton:SetText(string.format(L["SCAN_BUTTON_WAIT"], math.ceil(wait / 60)))
        scanButton:Disable()
    else
        scanButton:SetText(L["SCAN_BUTTON"])
        scanButton:Enable()
    end
end

function ns.ShowScanButton()
    local parent = AuctionHouseFrame
    if not parent then
        return
    end
    if not scanButton then
        scanButton = CreateFrame("Button", "GoldRushScanButton", parent, "UIPanelButtonTemplate")
        scanButton:SetSize(150, 22)
        scanButton:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -60, -1)
        scanButton:SetScript("OnClick", function()
            ns.StartScan()
        end)
        scanButton:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(L["TITLE"])
            GameTooltip:AddLine(L["SCAN_TIP"], 1, 1, 1, true)
            GameTooltip:AddLine(PriceStatus(), 0.7, 0.64, 0.55, true)
            GameTooltip:Show()
        end)
        scanButton:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        C_Timer.NewTicker(5, ns.RefreshScanButton)
    end
    ns.RefreshScanButton()
end

----------------------------------------------------------------------
-- Public functions
----------------------------------------------------------------------

function ns.CreateUI()
    if frame then
        return
    end
    BuildShell()
    ui.pages.session = BuildSessionPage()
    ui.pages.spots = BuildSpotsPage()
    ui.pages.gather = BuildGatherPage()
    BuildCounter()
    counter:SetShown(ns.db.showCounter)
    ns.RefreshCounter()
end

function ns.SelectTab(key)
    ns.db.tab = key
    for k, tab in pairs(ui.tabs) do
        local on = (k == key)
        tab.selected = on
        tab:SetBackdropColor(unpack(on and C.tabOn or C.tabOff))
        tab.underline:SetShown(on)
        ui.pages[k]:SetShown(on)
    end
    ns.Refresh()
end

function ns.ShowWindow(tab)
    ns.CreateUI()
    frame:Show()
    ns.SelectTab(tab or ns.db.tab or "session")
end

function ns.ToggleWindow()
    if frame and frame:IsShown() then
        frame:Hide()
    else
        ns.ShowWindow()
    end
end

function ns.Refresh()
    if not frame or not frame:IsShown() then
        return
    end
    local key = ns.db.tab or "session"
    if key == "spots" then
        RefreshSpotsPage(ui.pages.spots)
    elseif key == "gather" then
        RefreshGatherPage(ui.pages.gather)
    else
        RefreshSessionPage(ui.pages.session)
    end
    ui.footer:SetText(PriceStatus())
end
