local _, ns = ...
local L = ns.L

----------------------------------------------------------------------
-- Look and layout
----------------------------------------------------------------------

-- Default size of the window; the player can resize it from its corner.
local DEFAULT_W, DEFAULT_H = 620, 720
local MIN_W, MIN_H = 500, 560
local WIDTH, HEIGHT = DEFAULT_W, DEFAULT_H
local PAD = 14
local INNER = WIDTH - PAD * 2

-- Reads the saved size (kept within the screen).
local function LoadSize()
    local size = ns.db and ns.db.windowSize
    local maxW = math.max(MIN_W, math.floor((UIParent:GetWidth() or 1200) - 20))
    local maxH = math.max(MIN_H, math.floor((UIParent:GetHeight() or 800) - 20))
    WIDTH = math.floor(math.min(maxW, math.max(MIN_W, size and size[1] or DEFAULT_W)))
    HEIGHT = math.floor(math.min(maxH, math.max(MIN_H, size and size[2] or DEFAULT_H)))
    INNER = WIDTH - PAD * 2
end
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
        { "OPT_ALERT_SOUND", function() return ns.db.alertSound ~= false end, function(v) ns.db.alertSound = v end },
    },
    steppers = {
        { "OPT_ALERT", function()
            local v = ns.db.alertValue or 0
            return v > 0 and ns.Money(v) or L["OFF"]
        end, function(dir)
            local steps = { 0, 2500, 5000, 10000, 20000, 50000, 100000, 250000 }
            local now, index = ns.db.alertValue or 0, 1
            for i, v in ipairs(steps) do
                if v <= now then
                    index = i
                end
            end
            index = math.max(1, math.min(#steps, index + dir))
            ns.db.alertValue = steps[index]
        end },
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

-- A row of filter buttons along the top of a page, saved in ns.db[dbKey].
local function Filters(page, keys, labels, dbKey, y)
    local gap = 6
    local width = (INNER - gap * (#keys - 1)) / #keys
    local buttons = {}
    for i, key in ipairs(keys) do
        local b = FlatButton(page, width, 22, labels[i], true)
        b:SetPoint("TOPLEFT", (i - 1) * (width + gap), y or 0)
        b:SetScript("OnClick", function()
            ns.db[dbKey] = key
            ns.Refresh()
        end)
        buttons[key] = b
    end
    return buttons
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
    local box = Box(parent, { 0, 0, 0, 0.18 }, { 0, 0, 0, 0 })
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
            row.rule = row:CreateTexture(nil, "BORDER")
            row.rule:SetColorTexture(C.cardBorder[1], C.cardBorder[2], C.cardBorder[3], 0.6)
            row.rule:SetHeight(1)
            row.rule:SetPoint("BOTTOMLEFT", 4, 0)
            row.rule:SetPoint("BOTTOMRIGHT", -4, 0)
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
    if ns.db.windowSize then
        ns.db.windowSize = nil
        if ns.RebuildWindow then
            ns.RebuildWindow()
        end
    end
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

local TABS = { "session", "spots", "gather", "sell", "craft", "market", "ledger" }
local TABBAR = 58
local SHAPES = "Interface\\AddOns\\GoldRush\\Media\\Shapes\\"
local TAB_ICONS = {
    session = "Interface\\Icons\\INV_Misc_Coin_01",
    spots = "Interface\\Icons\\INV_Misc_Map_01",
    gather = "Interface\\Icons\\INV_Misc_Herb_07",
    sell = "Interface\\Icons\\INV_Misc_Bag_10",
    craft = "Interface\\Icons\\Trade_BlackSmithing",
    market = "Interface\\Icons\\INV_Misc_Spyglass_02",
    ledger = "Interface\\Icons\\INV_Misc_Book_09",
}

local function BuildShell()
    LoadSize()
    frame = CreateFrame("Frame", "GoldRushFrame", UIParent, "BackdropTemplate")
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetFrameStrata("HIGH")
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
    if not tContains or not tContains(UISpecialFrames, "GoldRushFrame") then
        tinsert(UISpecialFrames, "GoldRushFrame")
    end

    -- Resize from the bottom right corner: the content is laid out again
    -- for the new size when the mouse is released.
    frame:SetResizable(true)
    local maxW, maxH = UIParent:GetWidth() or 1200, UIParent:GetHeight() or 800
    if frame.SetResizeBounds then
        frame:SetResizeBounds(MIN_W, MIN_H, maxW, maxH)
    else
        if frame.SetMinResize then
            frame:SetMinResize(MIN_W, MIN_H)
        end
        if frame.SetMaxResize then
            frame:SetMaxResize(maxW, maxH)
        end
    end
    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(18, 18)
    grip:SetPoint("BOTTOMRIGHT", -3, 3)
    grip:SetFrameLevel(frame:GetFrameLevel() + 60)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then
            -- While the size changes, the old layout fades out and stays
            -- inside the window.
            for _, part in ipairs({ ui.body, ui.footer, ui.bar }) do
                part:SetAlpha(0.2)
            end
            if frame.SetClipsChildren then
                frame:SetClipsChildren(true)
            end
            frame:StartSizing("BOTTOMRIGHT")
        end
    end)
    grip:SetScript("OnMouseUp", function()
        frame:StopMovingOrSizing()
        SavePosition(frame, "position")
        local w, h = math.floor(frame:GetWidth() + 0.5), math.floor(frame:GetHeight() + 0.5)
        if w == WIDTH and h == HEIGHT then
            for _, part in ipairs({ ui.body, ui.footer, ui.bar }) do
                part:SetAlpha(1)
            end
            if frame.SetClipsChildren then
                frame:SetClipsChildren(false)
            end
            return
        end
        ns.db.windowSize = { w, h }
        ns.RebuildWindow()
    end)
    grip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L["RESIZE_TIP"], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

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
    logo:SetSize(30, 30)
    logo:SetPoint("LEFT", 16, 0)
    logo:SetTexture(LOGO)

    local title = Text(header, "GameFontNormalLarge", C.gold)
    title:SetPoint("LEFT", logo, "RIGHT", 10, 1)
    title:SetText(L["TITLE"])

    local close = CreateFrame("Button", nil, header, "UIPanelCloseButton")
    close:SetPoint("RIGHT", -8, 0)
    close:SetScale(0.85)
    close:SetScript("OnClick", function()
        frame:Hide()
    end)

    -- Coin tabs along the bottom: a round icon and its name.
    local bar = CreateFrame("Frame", nil, frame)
    bar:SetPoint("BOTTOMLEFT", 2, 2)
    bar:SetPoint("BOTTOMRIGHT", -2, 2)
    bar:SetHeight(TABBAR)
    ui.bar = bar
    local barBg = bar:CreateTexture(nil, "BACKGROUND")
    barBg:SetAllPoints()
    barBg:SetColorTexture(0, 0, 0, 0.32)
    local barLine = bar:CreateTexture(nil, "BORDER")
    barLine:SetPoint("TOPLEFT")
    barLine:SetPoint("TOPRIGHT")
    barLine:SetHeight(1)
    barLine:SetColorTexture(unpack(C.border))

    ui.tabs = {}
    local tabWidth = (WIDTH - 4) / #TABS
    for i, key in ipairs(TABS) do
        local tab = CreateFrame("Button", nil, bar)
        tab:SetSize(tabWidth, TABBAR)
        tab:SetPoint("TOPLEFT", (i - 1) * tabWidth, 0)
        tab.key = key
        tab.coin = tab:CreateTexture(nil, "BACKGROUND", nil, 1)
        tab.coin:SetTexture(SHAPES .. "Disc")
        tab.coin:SetSize(30, 30)
        tab.coin:SetPoint("TOP", 0, -6)
        tab.coin:SetVertexColor(unpack(C.gold))
        tab.icon = tab:CreateTexture(nil, "ARTWORK")
        tab.icon:SetSize(22, 22)
        tab.icon:SetPoint("CENTER", tab.coin, "CENTER")
        tab.icon:SetTexture(TAB_ICONS[key])
        if tab.icon.SetMask then
            tab.icon:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        else
            tab.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
        tab.ring = tab:CreateTexture(nil, "OVERLAY")
        tab.ring:SetTexture(SHAPES .. "RingThin")
        tab.ring:SetSize(30, 30)
        tab.ring:SetPoint("CENTER", tab.coin, "CENTER")
        tab.label = Text(tab, "GameFontNormalSmall", C.muted)
        tab.label:SetPoint("TOP", tab.coin, "BOTTOM", 0, -3)
        tab.label:SetJustifyH("CENTER")
        tab.label:SetText(L["TAB_" .. key:upper()])
        tab:SetScript("OnClick", function(self)
            ns.SelectTab(self.key)
        end)
        tab:SetScript("OnEnter", function(self) self.label:SetTextColor(unpack(C.text)) end)
        tab:SetScript("OnLeave", function(self) self.label:SetTextColor(unpack(self.selected and C.gold or C.muted)) end)
        ui.tabs[key] = tab
    end

    ui.footer = Text(frame, "GameFontDisableSmall", C.muted, INNER)
    ui.footer:SetPoint("BOTTOM", bar, "TOP", 0, 7)

    -- The pages end above the footer, whatever its number of lines.
    ui.body = CreateFrame("Frame", nil, frame)
    ui.body:SetPoint("TOPLEFT", header, "BOTTOMLEFT", PAD - 1, -12)
    ui.body:SetPoint("RIGHT", frame, "RIGHT", -PAD, 0)
    ui.body:SetPoint("BOTTOM", ui.footer, "TOP", 0, 6)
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

local COIN_COLORS = {
    g = { 1.00, 0.82, 0.29 }, s = { 0.82, 0.82, 0.86 }, c = { 0.88, 0.56, 0.35 },
}

-- Big gold / silver / copper digits, each followed by its coin.
local function CoinAmount(parent)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(10, 40)
    holder.parts = {}
    for _, unit in ipairs({ "g", "s", "c" }) do
        local p = {}
        p.text = Text(holder, "GameFontNormalHuge", COIN_COLORS[unit])
        p.coin = holder:CreateTexture(nil, "ARTWORK")
        p.coin:SetTexture(SHAPES .. "Disc")
        p.coin:SetVertexColor(unpack(COIN_COLORS[unit]))
        p.coin:SetSize(12, 12)
        holder.parts[unit] = p
    end
    function holder:SetCopper(copper)
        local values
        if copper then
            copper = math.max(0, math.floor(copper + 0.5))
            values = { g = math.floor(copper / 10000), s = math.floor((copper % 10000) / 100), c = copper % 100 }
        end
        local width, prev = 0, nil
        for _, unit in ipairs({ "g", "s", "c" }) do
            local p = self.parts[unit]
            local show = values and (unit ~= "g" or values.g > 0) and (unit ~= "c" or (values.g or 0) < 100)
            if show then
                p.text:SetText(unit == "g" and ns.Group(values[unit]) or string.format("%02d", values[unit]))
                p.text:ClearAllPoints()
                p.coin:ClearAllPoints()
                if prev then
                    p.text:SetPoint("LEFT", prev, "RIGHT", 6, 0)
                else
                    p.text:SetPoint("LEFT", self, "LEFT", 0, 0)
                end
                p.coin:SetPoint("LEFT", p.text, "RIGHT", 3, -4)
                p.text:Show()
                p.coin:Show()
                prev = p.coin
                width = width + (p.text:GetStringWidth() or 30) + 3 + 12 + 6
            else
                p.text:Hide()
                p.coin:Hide()
            end
        end
        if not values then
            local p = self.parts.g
            p.text:SetText("-")
            p.text:ClearAllPoints()
            p.text:SetPoint("LEFT", self, "LEFT", 0, 0)
            p.text:Show()
            width = 20
        end
        self:SetWidth(math.max(10, width - 6))
    end
    return holder
end

local function BigButton(parent, width, label, draw)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(width, 62)
    Paint(b, { 0, 0, 0, 0.28 }, C.border)
    b.glyph = CreateFrame("Frame", nil, b)
    b.glyph:SetSize(22, 22)
    b.glyph:SetPoint("TOP", 0, -10)
    draw(b.glyph)
    b.label = Text(b, "GameFontHighlight", C.text)
    b.label:SetPoint("BOTTOM", 0, 9)
    b.label:SetText(label)
    b:SetScript("OnEnter", function(self) self:SetBackdropColor(C.gold[1], C.gold[2], C.gold[3], 0.14) end)
    b:SetScript("OnLeave", function(self) self:SetBackdropColor(0, 0, 0, 0.28) end)
    return b
end

local function DrawPause(g)
    for _, x in ipairs({ 5, 13 }) do
        local t = g:CreateTexture(nil, "ARTWORK")
        t:SetColorTexture(unpack(C.gold))
        t:SetSize(4, 18)
        t:SetPoint("TOPLEFT", x, -2)
    end
end

local function DrawNew(g)
    local ring = g:CreateTexture(nil, "ARTWORK")
    ring:SetTexture(SHAPES .. "RingThin")
    ring:SetVertexColor(unpack(C.gold))
    ring:SetAllPoints()
    local dot = g:CreateTexture(nil, "OVERLAY")
    dot:SetTexture(SHAPES .. "Disc")
    dot:SetVertexColor(unpack(C.gold))
    dot:SetSize(8, 8)
    dot:SetPoint("CENTER")
end

local function BuildSessionPage()
    local page = CreateFrame("Frame", nil, ui.body)
    page:SetAllPoints()

    -- The vault: gold per hour in big coins.
    local vault = Box(page, { C.gold[1], C.gold[2], C.gold[3], 0.08 }, C.border)
    vault:SetPoint("TOPLEFT", 0, 0)
    vault:SetSize(INNER, 112)
    local shine = vault:CreateTexture(nil, "BORDER")
    shine:SetTexture(SHAPES .. "Glow")
    shine:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 0.18)
    shine:SetSize(260, 130)
    shine:SetPoint("TOP", 0, 30)
    page.bigLabel = Text(vault, "GameFontHighlightSmall", C.muted)
    page.bigLabel:SetPoint("TOP", 0, -10)
    page.bigLabel:SetText(L["PER_HOUR_CAPS"])
    page.amount = CoinAmount(vault)
    page.amount:SetPoint("TOP", 0, -28)

    local pill = Box(vault, { 0, 0, 0, 0.35 }, { 0, 0, 0, 0 })
    pill:SetHeight(20)
    pill:SetPoint("BOTTOM", 0, 10)
    pill.dot = pill:CreateTexture(nil, "ARTWORK")
    pill.dot:SetTexture(SHAPES .. "Disc")
    pill.dot:SetSize(8, 8)
    pill.dot:SetPoint("LEFT", 9, 0)
    pill.text = Text(pill, "GameFontHighlightSmall", C.text)
    pill.text:SetPoint("LEFT", pill.dot, "RIGHT", 6, 0)
    page.pill = pill

    -- Two big buttons.
    local half = (INNER - 10) / 2
    page.pause = BigButton(page, half, L["PAUSE"], DrawPause)
    page.pause:SetPoint("TOPLEFT", vault, "BOTTOMLEFT", 0, -10)
    page.pause:SetScript("OnClick", function()
        ns.TogglePause()
    end)
    page.new = BigButton(page, half, L["NEW_SESSION"], DrawNew)
    page.new:SetPoint("TOPRIGHT", vault, "BOTTOMRIGHT", 0, -10)
    page.new:SetScript("OnClick", function()
        ns.ResetSession()
    end)

    -- Coins and loot of the session on one line.
    page.split = {}
    local third = INNER / 3
    for i = 1, 3 do
        local f = CreateFrame("Frame", nil, page)
        f:SetSize(third, 32)
        f:SetPoint("TOPLEFT", page.pause, "BOTTOMLEFT", (i - 1) * third, -10)
        f.label = Text(f, "GameFontHighlightSmall", C.muted)
        f.label:SetPoint("TOP", 0, 0)
        f.label:SetJustifyH("CENTER")
        f.value = Text(f, "GameFontHighlight", C.text)
        f.value:SetPoint("TOP", f.label, "BOTTOM", 0, -3)
        f.value:SetJustifyH("CENTER")
        page.split[i] = f
    end

    page.lootTitle = Text(page, "GameFontNormal", C.gold)
    page.lootTitle:SetPoint("TOPLEFT", page.pause, "BOTTOMLEFT", 0, -54)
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
    page.amount:SetCopper(perHour)
    local state, color
    if s.paused then
        state = s.autoPaused and L["STATE_AFK"] or L["STATE_PAUSED"]
        color = C.red
        page.pause.label:SetText(L["RESUME"])
    else
        state = perHour and L["STATE_RUNNING"] or L["STATE_WARMUP"]
        color = perHour and C.green or C.gold
        page.pause.label:SetText(L["PAUSE"])
    end
    page.pill.text:SetText(state .. "  ·  " .. ns.Duration(s.active))
    page.pill.text:SetTextColor(unpack(color))
    page.pill.dot:SetVertexColor(color[1], color[2], color[3], 1)
    page.pill:SetWidth((page.pill.text:GetStringWidth() or 120) + 30)

    local sp = page.split
    sp[1].label:SetText(L["LINE_COINS"])
    sp[1].value:SetText(ns.Money(coins))
    sp[2].label:SetText(L["LINE_ITEMS"])
    sp[2].value:SetText(ns.Money(items))
    sp[3].label:SetText(L["LINE_TOTAL"])
    sp[3].value:SetText(ns.Money(total))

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
    if e.avoid then
        GameTooltip:AddLine(L["AVOID_" .. e.avoid.key], 1, 0.82, 0)
        GameTooltip:AddLine(L["AVOID_" .. e.avoid.key .. "_TEXT"], 1, 1, 1, true)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["AVOID_NOTE"], 0.7, 0.64, 0.55, true)
        GameTooltip:Show()
        return
    end
    if e.dungeon then
        GameTooltip:AddLine(L["DUNGEON_" .. e.dungeon.key], 1, 0.82, 0)
        GameTooltip:AddLine(L["DUNGEON_" .. e.dungeon.key .. "_TEXT"], 1, 1, 1, true)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["DUNGEON_NOTE"], 0.7, 0.64, 0.55, true)
        GameTooltip:Show()
        return
    end
    local spot = e.spot
    GameTooltip:AddLine(ns.SpotName(spot), 1, 0.82, 0)
    GameTooltip:AddLine(ns.ZoneName(spot.zone) .. " · " .. string.format(L["LEVELS"], spot.min, spot.max), 1, 1, 1)
    if spot.dungeon then
        GameTooltip:AddLine(" ")
        for _, npcID in ipairs(spot.mobs) do
            local mob = ns.MOBS[npcID]
            local loot, skin = ns.MobValue(npcID)
            GameTooltip:AddDoubleLine(ns.MobName(npcID) .. " |cffaaaaaa(" .. mob.min .. "-" .. mob.max .. ")|r",
                ns.Money(loot + (ns.CanSkin() and skin or 0)), 1, 1, 1, 1, 1, 1)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["DUNGEON_BEST_DROPS"], 1, 0.82, 0)
        for _, d in ipairs(ns.SpotTopDrops(spot, 6)) do
            GameTooltip:AddDoubleLine("   " .. ns.ColoredItem(d.id) .. " |cffaaaaaa" .. ns.Percent(d.chance) .. "|r",
                ns.Money(d.unit), 1, 1, 1, 0.9, 0.9, 0.9)
        end
    end
    for _, npcID in ipairs(spot.dungeon and {} or spot.mobs) do
        local mob = ns.MOBS[npcID]
        local loot, skin = ns.MobValue(npcID)
        GameTooltip:AddLine(" ")
        local pos = ns.MobPos(npcID)
        GameTooltip:AddDoubleLine(ns.MobName(npcID) .. " |cffaaaaaa(" .. mob.min .. "-" .. mob.max .. ")|r"
            .. (pos and (" |cff80c8ff" .. ns.PosText(pos) .. "|r") or ""),
            ns.Money(loot) .. (skin > 0 and (" |cffaaaaaa+ " .. ns.Money(skin, true) .. "|r") or ""), 1, 1, 1, 1, 1, 1)
        for _, d in ipairs(ns.TopDrops(npcID, 4)) do
            GameTooltip:AddDoubleLine("   " .. ns.ColoredItem(d.id) .. " |cffaaaaaa" .. ns.Percent(d.chance)
                .. (d.skin and (" " .. L["SKINNED"]) or "") .. "|r", ns.Money(d.unit), 1, 1, 1, 0.9, 0.9, 0.9)
        end
    end
    GameTooltip:AddLine(" ")
    if spot.dungeon then
        local count = ns.InstanceEntries(ns.ZoneName(spot.zone))
        GameTooltip:AddLine(string.format(L["NOTE_DUNGEON"], count, ns.INSTANCE_LIMIT), 1, 0.7, 0.4, true)
    elseif spot.elite then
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
    if ns.SpotPos(spot) then
        GameTooltip:AddLine(L["WAYPOINT_HINT"], 0.5, 0.78, 1, true)
    end
    GameTooltip:AddLine(L["SPOT_FOOTNOTE"], 0.7, 0.64, 0.55, true)
    GameTooltip:Show()
end

local function FishingTooltip(row)
    local z = row.entry and row.entry.fishing
    if not z then
        return
    end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:AddLine(ns.ZoneName(z.zone), 1, 0.82, 0)
    GameTooltip:AddLine(string.format(L["FISHING_PER_CATCH"], ns.Money(row.entry.value)), 1, 1, 1)
    GameTooltip:AddLine(" ")
    local items = {}
    for _, it in ipairs(z.items) do
        local unit = ns.ItemValue(it[1])
        items[#items + 1] = { id = it[1], chance = it[2], unit = unit, part = it[2] * unit }
    end
    table.sort(items, function(a, b) return a.part > b.part end)
    for i = 1, math.min(10, #items) do
        local d = items[i]
        GameTooltip:AddDoubleLine("   " .. ns.ColoredItem(d.id) .. " |cffaaaaaa" .. ns.Percent(d.chance) .. "|r",
            ns.Money(d.unit), 1, 1, 1, 0.9, 0.9, 0.9)
    end
    GameTooltip:AddLine(" ")
    if row.entry.unknown > 0 then
        GameTooltip:AddLine(string.format(L["UNKNOWN_PRICES"], row.entry.unknown), 0.7, 0.64, 0.55, true)
    end
    GameTooltip:AddLine(L["FISHING_NOTE"], 0.7, 0.64, 0.55, true)
    GameTooltip:Show()
end

local function BuildSpotsPage()
    local page = CreateFrame("Frame", nil, ui.body)
    page:SetAllPoints()
    page.filter = Filters(page, { "mine", "all", "dungeons", "fishing" },
        { L["SPOTS_MINE"], L["SPOTS_ALL"], L["SPOTS_DUNGEONS"], L["SPOTS_FISHING"] }, "spotsView")
    page.hint = Text(page, "GameFontHighlightSmall", C.muted, INNER)
    page.hint:SetPoint("TOPLEFT", 0, -28)

    -- Dungeon entries of the hour (Dungeons view).
    page.instances = Box(page, { C.gold[1], C.gold[2], C.gold[3], 0.06 }, C.cardBorder)
    page.instances:SetPoint("TOPLEFT", 0, -58)
    page.instances:SetSize(INNER, 40)
    page.instances.text = Text(page.instances, "GameFontHighlightSmall", C.text, INNER - 20)
    page.instances.text:SetPoint("LEFT", 10, 0)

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
        HoverRow(row, function(self)
            if self.entry and self.entry.fishing then
                FishingTooltip(self)
            else
                SpotTooltip(self)
            end
        end)
        -- Click: waypoint on the spot.
        row:SetScript("OnMouseUp", function(self, button)
            if button == "LeftButton" and self.entry and self.entry.spot then
                ns.SpotWaypoint(self.entry.spot)
            end
        end)
    end)
    page.list:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    return page
end

local function ClassName(classFile)
    local names = LOCALIZED_CLASS_NAMES_MALE
    if type(classFile) == "table" then
        local parts = {}
        for i, c in ipairs(classFile) do
            parts[i] = (names and names[c]) or c
        end
        return table.concat(parts, ", ")
    end
    return (names and names[classFile]) or classFile
end

local function InstanceText()
    local list = ns.InstanceSummary()
    if #list == 0 then
        return string.format(L["INSTANCES_NONE"], ns.INSTANCE_LIMIT)
    end
    local parts = {}
    for _, e in ipairs(list) do
        local color = e.count >= ns.INSTANCE_LIMIT and "|cffff7766" or "|cffffd24a"
        local part = e.name .. " " .. color .. e.count .. "/" .. ns.INSTANCE_LIMIT .. "|r"
        if e.count >= ns.INSTANCE_LIMIT then
            part = part .. " " .. string.format(L["INSTANCE_NEXT"], ns.Duration(e.wait))
        end
        parts[#parts + 1] = part
    end
    return L["INSTANCES_HOUR"] .. " " .. table.concat(parts, " · ")
end
ns.InstanceText = InstanceText

local function RefreshSpotsPage(page)
    local view = ns.db.spotsView or "mine"
    Choose(page.filter, view)
    local skinning = ns.CanSkin()
    local dungeons = view == "dungeons"
    if view == "fishing" then
        page.hint:SetText(L["SPOTS_HINT_FISHING"])
    else
        page.hint:SetText(dungeons and L["SPOTS_HINT_DUNGEONS"] or (skinning and L["SPOTS_HINT_SKIN"] or L["SPOTS_HINT"]))
    end
    page.instances:SetShown(dungeons)
    page.list:ClearAllPoints()
    page.list:SetPoint("TOPLEFT", 0, dungeons and -104 or -60)
    page.list:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    if dungeons then
        page.instances.text:SetText(InstanceText())
    end

    local entries = view == "fishing" and ns.FishingList() or ns.SpotList(view)
    if dungeons then
        for _, d in ipairs(ns.DUNGEONS) do
            entries[#entries + 1] = { dungeon = d }
        end
    end
    -- Farms the guides advise against, at the bottom of the list.
    for _, a in ipairs(ns.AVOID or {}) do
        if a.views[view] then
            entries[#entries + 1] = { avoid = a }
        end
    end
    for i, e in ipairs(entries) do
        local row = page.list:Row(i)
        row.entry = e
        if e.fishing then
            row.name:SetText(ns.ZoneName(e.fishing.zone))
            row.value:SetText(ns.Money(e.value) .. " |cffaaaaaa" .. L["PER_CATCH"] .. "|r")
            local best, bestPart = nil, -1
            for _, it in ipairs(e.fishing.items) do
                local part = it[2] * ns.ItemValue(it[1])
                if part > bestPart then
                    best, bestPart = it[1], part
                end
            end
            row.sub:SetText(best and string.format(L["FISHING_BEST"], ns.ColoredItem(best)) or "")
            row.extra:SetText(e.fishing.skill and string.format(L["FISHING_SKILL"], e.fishing.skill) or "")
        elseif e.avoid then
            row.name:SetText(L["AVOID_" .. e.avoid.key])
            row.value:SetText("|cfff07a62" .. L["AVOID_TAG"] .. "|r")
            row.sub:SetText(L["AVOID_" .. e.avoid.key .. "_SHORT"])
            row.extra:SetText("")
        elseif e.dungeon then
            local d = e.dungeon
            row.name:SetText(L["DUNGEON_" .. d.key])
            row.value:SetText(string.format(L["GOLD_PER_HOUR_GUIDE"], d.gold))
            row.sub:SetText(L["DUNGEON_TAG"] .. (d.class and (" - " .. ClassName(d.class)) or ""))
            row.extra:SetText(L["FROM_GUIDES"])
        else
            local spot = e.spot
            row.name:SetText(ns.SpotName(spot))
            row.value:SetText(ns.Money(e.total) .. " |cffaaaaaa" .. L["PER_KILL"] .. "|r")
            local pos = ns.SpotPos(spot)
            row.sub:SetText((spot.dungeon and (L["DUNGEON_TAG_SHORT"] .. " · ") or (ns.ZoneName(spot.zone)
                .. (pos and (" |cff80c8ff" .. ns.PosText(pos) .. "|r") or "") .. " · "))
                .. string.format(L["LEVELS"], spot.min, spot.max)
                .. ((spot.elite and not spot.dungeon) and (" · " .. L["ELITE"]) or ""))
            if e.skin > 0 and not skinning then
                row.extra:SetText(string.format(L["WITH_SKINNING"], ns.Money(e.skin, true)))
            elseif e.skin > 0 then
                row.extra:SetText(L["SKIN_INCLUDED"])
            else
                row.extra:SetText("")
            end
        end
    end
    page.list:Finish(#entries, view == "fishing" and L["FISHING_EMPTY"] or L["SPOTS_EMPTY"])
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
-- Rows with an icon and two lines, for the new tabs
----------------------------------------------------------------------

local function IconRow(row)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(24, 24)
    row.icon:SetPoint("LEFT", 4, 0)
    row.name = Text(row, "GameFontHighlight", C.text)
    row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 7, 1)
    row.value = Text(row, "GameFontHighlight", C.gold)
    row.value:SetPoint("TOPRIGHT", -6, -3)
    row.value:SetJustifyH("RIGHT")
    row.name:SetPoint("RIGHT", row.value, "LEFT", -8, 0)
    row.sub = Text(row, "GameFontDisableSmall", C.muted)
    row.sub:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 7, -1)
    row.extra = Text(row, "GameFontDisableSmall", C.muted)
    row.extra:SetPoint("BOTTOMRIGHT", -6, 4)
    row.extra:SetJustifyH("RIGHT")
    row.sub:SetPoint("RIGHT", row.extra, "LEFT", -8, 0)
end

local function SetIcon(row, texture, gray)
    if texture then
        row.icon:SetTexture(texture)
        row.icon:SetDesaturated(gray and true or false)
        row.icon:Show()
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 7, 1)
        row.sub:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 7, -1)
    else
        row.icon:Hide()
        row.name:SetPoint("TOPLEFT", 6, -3)
        row.sub:SetPoint("BOTTOMLEFT", 6, 4)
    end
end

-- A heading row inside a list.
local function Heading(row, text)
    SetIcon(row, nil)
    row.name:SetText("|cffffd24a" .. text .. "|r")
    row.value:SetText("")
    row.sub:SetText("")
    row.extra:SetText("")
    row.entry = nil
end

local function ItemTooltip(row, extra)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(row.itemID)
    if extra then
        GameTooltip:AddLine(" ")
        extra()
    end
    GameTooltip:Show()
end

local function Card(page, height)
    local card = Box(page, { C.gold[1], C.gold[2], C.gold[3], 0.06 }, C.cardBorder)
    card:SetSize(INNER, height)
    return card
end

----------------------------------------------------------------------
-- What to sell
----------------------------------------------------------------------

local PLACE_LABEL = { bags = "SELL_BAGS", bank = "SELL_BANK", mail = "SELL_MAIL" }

local function SellTooltip(row)
    local a = row.entry
    if not (a and row.itemID) then
        return
    end
    ItemTooltip(row, function()
        GameTooltip:AddDoubleLine(L["SELL_AT_AH"], a.auction > 0 and ns.Money(a.auction) or "-", 1, 0.82, 0, 1, 1, 1)
        GameTooltip:AddDoubleLine(L["SELL_AT_VENDOR"], a.vendor > 0 and ns.Money(a.vendor) or "-", 1, 0.82, 0, 1, 1, 1)
        if a.bound then
            GameTooltip:AddLine(L["SELL_BOUND"], 0.8, 0.8, 0.8, true)
        end
        GameTooltip:AddLine(L["SELL_AH_NOTE"], 0.7, 0.64, 0.55, true)
    end)
end

local function BuildSellPage()
    local page = CreateFrame("Frame", nil, ui.body)
    page:SetAllPoints()
    page.card = Card(page, 50)
    page.card:SetPoint("TOPLEFT", 0, 0)
    page.cols = {}
    local third = INNER / 3
    for i, key in ipairs({ "bags", "bank", "mail" }) do
        local f = CreateFrame("Frame", nil, page.card)
        f:SetSize(third, 40)
        f:SetPoint("TOPLEFT", (i - 1) * third, -5)
        f.label = Text(f, "GameFontHighlightSmall", C.muted)
        f.label:SetPoint("TOP", 0, -2)
        f.value = Text(f, "GameFontHighlight", C.text)
        f.value:SetPoint("TOP", f.label, "BOTTOM", 0, -4)
        page.cols[key] = f
    end
    page.junk = FlatButton(page, INNER, 26, "", true)
    page.junk:SetPoint("TOPLEFT", page.card, "BOTTOMLEFT", 0, -8)
    page.junk:SetScript("OnClick", function()
        ns.SellJunk()
    end)
    page.filter = Filters(page, { "bags", "bank", "mail", "all" },
        { L["SELL_BAGS"], L["SELL_BANK"], L["SELL_MAIL"], L["SELL_ALL"] }, "sellView", -92)
    page.list = ScrollList(page, ROW, function(row)
        IconRow(row)
        HoverRow(row, SellTooltip)
    end)
    page.list:SetPoint("TOPLEFT", 0, -120)
    page.list:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    return page
end

local function RefreshSellPage(page)
    local view = ns.db.sellView or "bags"
    Choose(page.filter, view)
    local list, totals = ns.SellList(view)
    local bankTime, mailTime = ns.InventoryTimes()
    for key, f in pairs(page.cols) do
        f.label:SetText(L[PLACE_LABEL[key]])
        if key == "bank" and not bankTime then
            f.value:SetText("|cffaaaaaa" .. L["SELL_OPEN_BANK"] .. "|r")
        elseif key == "mail" and not mailTime then
            f.value:SetText("|cffaaaaaa" .. L["SELL_OPEN_MAIL"] .. "|r")
        else
            f.value:SetText(ns.Money(totals[key]))
        end
    end
    if totals.junkCount > 0 then
        page.junk.label:SetText(string.format(ns.AtMerchant() and L["JUNK_SELL"] or L["JUNK_GO"], totals.junkCount,
            ns.Money(totals.junk)))
    else
        page.junk.label:SetText(L["JUNK_EMPTY"])
    end
    local shown = math.min(#list, 120)
    for i = 1, shown do
        local a, row = list[i], page.list:Row(i)
        row.entry, row.itemID = a, a.id
        SetIcon(row, ns.ItemIcon(a.id))
        row.name:SetText(ns.ColoredItem(a.id) .. (a.count > 1 and (" x" .. a.count) or ""))
        row.value:SetText(ns.Money(a.total))
        local where
        if a.where == "ah" then
            where = "|cffffd24a" .. string.format(L["SELL_WHERE_AH"], ns.Money(a.unit, true)) .. "|r"
            if a.vendor > 0 then
                where = where .. "  " .. string.format(L["SELL_VS_VENDOR"], ns.Money(a.vendor, true))
            end
        else
            where = string.format(L["SELL_WHERE_VENDOR"], ns.Money(a.unit, true))
        end
        row.sub:SetText(where)
        local tag = view == "all" and L[PLACE_LABEL[a.place]] or ""
        if a.better then
            tag = "|cff80d873" .. L["SELL_BETTER"] .. "|r" .. (tag ~= "" and (" · " .. tag) or "")
        end
        row.extra:SetText(tag)
    end
    local empty = L["SELL_EMPTY"]
    if view == "bank" and not bankTime then
        empty = L["SELL_BANK_HINT"]
    elseif view == "mail" and not mailTime then
        empty = L["SELL_MAIL_HINT"]
    end
    page.list:Finish(shown, empty)
end

----------------------------------------------------------------------
-- What to craft
----------------------------------------------------------------------

local SOURCE_LABEL = { bags = "SRC_BAGS", ah = "SRC_AH", merchant = "SRC_MERCHANT", estimate = "SRC_ESTIMATE" }

local function CraftTooltip(row)
    local e = row.entry
    if not (e and row.itemID) then
        return
    end
    ItemTooltip(row, function()
        GameTooltip:AddLine(e.prof, 1, 0.82, 0)
        for _, part in ipairs(e.parts) do
            local src = part.source and L[SOURCE_LABEL[part.source]] or "?"
            GameTooltip:AddDoubleLine(part.need .. " x " .. ns.ColoredItem(part.id) .. " |cffaaaaaa(" .. src .. ", "
                .. string.format(L["CRAFT_HAVE"], part.have) .. ")|r", ns.Money(part.unit * part.need), 1, 1, 1, 1, 1, 1)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine(L["CRAFT_COST"], ns.Money(e.cost), 1, 0.82, 0, 1, 1, 1)
        GameTooltip:AddDoubleLine(string.format(L["CRAFT_SELLS"], e.made), ns.Money(e.value), 1, 0.82, 0, 1, 1, 1)
        GameTooltip:AddDoubleLine(L["CRAFT_PROFIT"], ns.Money(e.profit), 1, 0.82, 0,
            e.profit >= 0 and 0.5 or 0.95, e.profit >= 0 and 0.85 or 0.45, e.profit >= 0 and 0.45 or 0.4)
        GameTooltip:AddLine(L["CRAFT_NOTE"], 0.7, 0.64, 0.55, true)
    end)
end

----------------------------------------------------------------------
-- Waylaid Crates: the cost of a point of Merchant's Favor
----------------------------------------------------------------------

local GREEN, GREY = "|cff80d873", "|cffaaaaaa"

local function PerFavor(copper, noColor)
    return string.format(L["CRATE_PER"], ns.Money(copper, noColor))
end

local function CrateTooltip(row)
    local e = row.crate
    if not (e and row.itemID) then
        return
    end
    ItemTooltip(row, function()
        GameTooltip:AddDoubleLine(L["CRATE_FAVOR"], string.format(L["CRATE_FAVOR_N"], e.c.favor), 1, 0.82, 0, 1, 1, 1)
        GameTooltip:AddLine(L["CRATE_BUNDLES"], 1, 0.82, 0)
        for i, o in ipairs(e.options) do
            local src = o.source and L[SOURCE_LABEL[o.source]] or "?"
            local left = o.need .. " x " .. ns.ColoredItem(o.id) .. " |cffaaaaaa(" .. src .. ", "
                .. string.format(L["CRAFT_HAVE"], o.have) .. ")|r"
            local right
            if o.missing then
                right = GREY .. L["CRATE_NO_PRICE"] .. "|r"
            else
                right = ns.Money(o.cost) .. "  " .. (i == 1 and GREEN or GREY) .. PerFavor(o.per, true) .. "|r"
            end
            GameTooltip:AddDoubleLine(left, right, 1, 1, 1, 1, 1, 1)
        end
        if e.crateValue and e.crateValue > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine(L["CRATE_SELL_EMPTY"], ns.Money(e.crateValue), 1, 0.82, 0, 1, 1, 1)
        end
        if (UnitLevel and UnitLevel("player") or 60) < e.c.level then
            GameTooltip:AddLine(string.format(L["CRATE_LEVEL"], e.c.level), 1, 0.45, 0.4, true)
        end
        local fixed = ns.CrateFixedItems(e.c)
        if #fixed > 0 then
            local names = {}
            for _, id in ipairs(fixed) do
                names[#names + 1] = ns.ItemName(id)
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(string.format(L["CRATE_FIXED"], table.concat(names, ", ")), 0.5, 0.85, 0.45, true)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["CRATE_WHERE"], 0.7, 0.64, 0.55, true)
        GameTooltip:AddLine(L["CRAFT_NOTE"], 0.7, 0.64, 0.55, true)
    end)
end

local QUEST_ICON = "Interface\\GossipFrame\\AvailableQuestIcon"
local WRIT_ICON = "Interface\\Icons\\INV_Scroll_03"

-- The one-time quests of Dokimi and Marcy Baker, and the writs.
local function QuestRowTooltip(row)
    local e = row.quest
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if e.writs then
        GameTooltip:AddLine(L["WRIT_ROW"], 1, 0.82, 0)
        local levels = { "WRIT_JOURNEYMAN", "WRIT_EXPERT", "WRIT_ARTISAN" }
        for i, key in ipairs(levels) do
            GameTooltip:AddDoubleLine(ns.ColoredItem(ns.WRIT_SEALED[i]), L[key], 1, 1, 1, 1, 1, 1)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["WRIT_TEXT"], 1, 1, 1, true)
    else
        local q = e.q
        GameTooltip:AddLine(ns.QuestTitle(e.id, "QUEST_" .. q.key), 1, 0.82, 0)
        GameTooltip:AddLine(L["QUEST_" .. q.key .. "_TEXT"], 1, 1, 1, true)
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine(L["CRATE_FAVOR"], string.format(L["QUEST_FAVOR"], q.favor), 1, 0.82, 0, 1, 1, 1)
        if not e.ready then
            GameTooltip:AddLine(string.format(L["QUEST_AFTER"], L[q.afterKey]), 1, 0.45, 0.4, true)
        end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L["QUEST_NOTE"], 0.7, 0.64, 0.55, true)
    GameTooltip:Show()
end

local function QuestRow(row, e)
    row.entry, row.crate, row.itemID, row.quest = nil, nil, nil, e
    if e.writs then
        SetIcon(row, WRIT_ICON)
        row.name:SetText(L["WRIT_ROW"])
        row.value:SetText("")
        row.sub:SetText(L["WRIT_SUB"])
        row.extra:SetText("")
        return
    end
    local q = e.q
    SetIcon(row, QUEST_ICON, not e.ready)
    row.name:SetText(ns.QuestTitle(e.id, "QUEST_" .. q.key) .. "  " .. GREY .. L["QUEST_ONCE"] .. "|r")
    row.value:SetText(string.format(L["QUEST_FAVOR"], q.favor))
    row.sub:SetText(L["QUEST_" .. q.key .. "_SUB"])
    if e.ready then
        row.extra:SetText(GREEN .. L["QUEST_READY"] .. "|r")
    else
        row.extra:SetText(GREY .. string.format(L["QUEST_AFTER"], L[q.afterKey]) .. "|r")
    end
end

local function RefreshCrates(page)
    local unread = ns.UnreadCrates()
    local hint = L["CRATE_HINT"]
    if unread > 0 then
        hint = string.format(L["CRATE_UNREAD"], unread)
    end
    page.hint:SetText(hint)
    local list = ns.CrateList()
    local level = UnitLevel and UnitLevel("player") or 60
    -- The one-time quests not done yet come first.
    local quests = ns.CrateQuests()
    for i, e in ipairs(quests) do
        QuestRow(page.list:Row(i), e)
    end
    local shift = #quests
    for n, e in ipairs(list) do
        local row = page.list:Row(n + shift)
        row.entry, row.crate, row.itemID, row.quest = nil, e, e.c.id, nil
        SetIcon(row, ns.ItemIcon(e.c.id), level < e.c.level)
        row.name:SetText(ns.ColoredItem(e.c.id) .. "  " .. GREY .. string.format(L["CRATE_FAVOR_N"], e.c.favor) .. "|r")
        if e.best then
            row.value:SetText(PerFavor(e.best.per))
            row.sub:SetText(string.format(L["CRATE_LINE"], e.best.need, ns.ItemName(e.best.id), ns.Money(e.best.cost, true)))
        else
            row.value:SetText(GREY .. L["CRATE_NO_PRICE"] .. "|r")
            row.sub:SetText(L["CRATE_SCAN"])
        end
        local tags = {}
        if e.owned > 0 then
            tags[#tags + 1] = GREEN .. string.format(L["CRATE_OWNED"], e.owned) .. "|r"
        end
        if e.fills > 0 then
            tags[#tags + 1] = GREEN .. string.format(L["CRATE_FILLS"], e.fills) .. "|r"
        end
        if level < e.c.level then
            tags[#tags + 1] = GREY .. string.format(L["CRATE_LEVEL_SHORT"], e.c.level) .. "|r"
        end
        row.extra:SetText(table.concat(tags, " · "))
    end
    -- What the Craftsman's Writs give, at the bottom.
    QuestRow(page.list:Row(#list + shift + 1), { writs = true })
    page.list:Finish(#list + shift + 1)
end

local function BuildCraftPage()
    local page = CreateFrame("Frame", nil, ui.body)
    page:SetAllPoints()
    page.filter = Filters(page, { "profit", "all", "cooldowns", "crates" },
        { L["CRAFT_PROFITABLE"], L["CRAFT_ALL"], L["CRAFT_COOLDOWNS"], L["CRAFT_CRATES"] }, "craftView")
    page.hint = Text(page, "GameFontHighlightSmall", C.muted, INNER)
    page.hint:SetPoint("TOPLEFT", 0, -28)
    page.list = ScrollList(page, ROW, function(row)
        IconRow(row)
        HoverRow(row, function(self)
            if self.quest then
                QuestRowTooltip(self)
            elseif self.crate then
                CrateTooltip(self)
            else
                CraftTooltip(self)
            end
        end)
    end)
    page.list:SetPoint("TOPLEFT", 0, -60)
    page.list:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    return page
end

local function ProfitText(profit)
    return (profit >= 0 and "|cff80d873+" or "|cffff7766") .. ns.Money(profit, true) .. "|r"
end

local function RefreshCraftPage(page)
    local view = ns.db.craftView or "profit"
    Choose(page.filter, view)
    if view == "crates" then
        RefreshCrates(page)
        return
    end
    local profs = ns.Professions()
    if #profs == 0 then
        page.hint:SetText(L["CRAFT_HINT_NONE"])
    else
        local names = {}
        for _, p in ipairs(profs) do
            names[#names + 1] = p.name .. " (" .. ns.Age(p.t) .. ")"
        end
        page.hint:SetText(string.format(L["CRAFT_HINT"], table.concat(names, ", ")))
    end
    local list = view == "cooldowns" and ns.CooldownList() or ns.CraftList(view == "profit")
    local shown = math.min(#list, 150)
    for i = 1, shown do
        local e, row = list[i], page.list:Row(i)
        row.entry, row.crate, row.itemID, row.quest = e, nil, e.r.item, nil
        SetIcon(row, ns.ItemIcon(e.r.item))
        local made = e.made > 1 and (" x" .. (e.r.min == e.r.max and e.r.min or (e.r.min .. "-" .. e.r.max))) or ""
        row.name:SetText(ns.ColoredItem(e.r.item) .. made)
        row.value:SetText(ProfitText(e.profit))
        row.sub:SetText(string.format(L["CRAFT_LINE"], ns.Money(e.cost, true), ns.Money(e.value, true)))
        if view == "cooldowns" then
            row.extra:SetText(e.wait <= 0 and ("|cff80d873" .. L["CD_READY_SHORT"] .. "|r")
                or string.format(L["CD_IN"], ns.Wait(e.wait)))
        elseif e.canMake > 0 then
            row.extra:SetText("|cff80d873" .. string.format(L["CRAFT_CAN"], e.canMake) .. "|r")
        else
            row.extra:SetText(e.prof)
        end
    end
    local empty = view == "cooldowns" and L["CD_EMPTY"] or (#profs == 0 and L["CRAFT_EMPTY_NONE"] or L["CRAFT_EMPTY"])
    page.list:Finish(shown, empty)
end

----------------------------------------------------------------------
-- Market: bargains and price moves
----------------------------------------------------------------------

local function MarketTooltip(row)
    local e = row.entry
    if not (e and row.itemID) then
        return
    end
    ItemTooltip(row, function()
        if e.kind then
            GameTooltip:AddLine(e.kind == "vendor" and L["DEAL_VENDOR_TIP"] or L["DEAL_RESALE_TIP"], 1, 1, 1, true)
            GameTooltip:AddDoubleLine(L["DEAL_COST"], ns.Money(e.cost), 1, 0.82, 0, 1, 1, 1)
            GameTooltip:AddDoubleLine(L["DEAL_PROFIT"], ns.Money(e.profit), 1, 0.82, 0, 0.5, 0.85, 0.45)
        end
        local hist = ns.PriceHistory(e.id)
        if hist and #hist >= 4 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L["HISTORY"], 1, 0.82, 0)
            local first = math.max(1, #hist - 13)
            if first % 2 == 0 then
                first = first + 1
            end
            for i = first, #hist, 2 do
                GameTooltip:AddDoubleLine(date("%d/%m", hist[i] * 86400 + 43200), ns.Money(hist[i + 1]),
                    0.8, 0.8, 0.8, 1, 1, 1)
            end
        end
        GameTooltip:AddLine(L["MARKET_NOTE"], 0.7, 0.64, 0.55, true)
    end)
end

local function SetLabel(b, text)
    if type(b.label) == "table" then
        b.label:SetText(text)
    else
        b:SetText(text)
    end
end

-- Puts one scan button (auction house or market tab) in the right state.
local function SetScanState(b)
    if not b then
        return
    end
    local wait = ns.ScanWait()
    if ns.IsScanning() then
        SetLabel(b, L["SCAN_RUNNING"])
        b:Disable()
    elseif wait > 0 then
        SetLabel(b, string.format(L["SCAN_BUTTON_WAIT"], math.ceil(wait / 60)))
        b:Disable()
    elseif not ns.atAuction then
        SetLabel(b, L["SCAN_BUTTON"])
        b:Disable()
    else
        SetLabel(b, L["SCAN_BUTTON"])
        b:Enable()
    end
    if type(b.label) == "table" then
        b.label:SetTextColor(unpack(b:IsEnabled() and C.gold or C.muted))
    end
end

local function ScanTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(L["TITLE"])
    GameTooltip:AddLine(L["SCAN_TIP"], 1, 1, 1, true)
    if not ns.atAuction then
        GameTooltip:AddLine(L["SCAN_AT_AH"], 1, 0.5, 0.4, true)
    end
    GameTooltip:AddLine(PriceStatus(), 0.7, 0.64, 0.55, true)
    GameTooltip:Show()
end

local function BuildMarketPage()
    local page = CreateFrame("Frame", nil, ui.body)
    page:SetAllPoints()
    page.filter = Filters(page, { "deals", "moves" }, { L["MARKET_DEALS"], L["MARKET_MOVES"] }, "marketView")
    page.hint = Text(page, "GameFontHighlightSmall", C.muted, INNER - 180)
    page.hint:SetPoint("TOPLEFT", 0, -30)
    -- The same scan as the button of the auction house.
    page.scan = FlatButton(page, 170, 24, L["SCAN_BUTTON"], true)
    page.scan:SetPoint("TOPRIGHT", 0, -28)
    page.scan:SetScript("OnClick", function()
        ns.StartScan()
    end)
    page.scan:HookScript("OnEnter", ScanTooltip)
    page.scan:HookScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    page.list = ScrollList(page, ROW, function(row)
        IconRow(row)
        HoverRow(row, MarketTooltip)
    end)
    page.list:SetPoint("TOPLEFT", 0, -60)
    page.list:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    return page
end

local function RefreshMarketPage(page)
    local view = ns.db.marketView or "deals"
    Choose(page.filter, view)
    SetScanState(page.scan)
    local count = 0
    if view == "deals" then
        local list, stamp = ns.Bargains()
        page.hint:SetText(stamp and string.format(L["DEALS_HINT"], ns.Age(stamp)) or L["DEALS_HINT_NONE"])
        for i, e in ipairs(list) do
            local row = page.list:Row(i)
            row.entry, row.itemID = e, e.id
            SetIcon(row, ns.ItemIcon(e.id))
            row.name:SetText(ns.ColoredItem(e.id))
            row.value:SetText("|cff80d873+" .. ns.Money(e.profit, true) .. "|r")
            if e.kind == "vendor" then
                row.sub:SetText(string.format(L["DEAL_VENDOR"], e.qty, ns.Money(e.price, true), ns.Money(e.vendor, true)))
                row.extra:SetText(L["DEAL_VENDOR_TAG"])
            else
                row.sub:SetText(string.format(L["DEAL_RESALE"], e.qty, ns.Money(e.price, true), ns.Money(e.usual, true)))
                row.extra:SetText(L["DEAL_RESALE_TAG"])
            end
            count = i
        end
        page.list:Finish(count, stamp and L["DEALS_EMPTY"] or L["DEALS_EMPTY_NOSCAN"])
    else
        page.hint:SetText(L["MOVES_HINT"])
        for i, e in ipairs(ns.PriceMoves()) do
            local row = page.list:Row(i)
            row.entry, row.itemID = e, e.id
            SetIcon(row, ns.ItemIcon(e.id))
            row.name:SetText(ns.ColoredItem(e.id))
            row.value:SetText(ns.TrendText(e.ratio))
            row.sub:SetText(string.format(L["MOVE_LINE"], ns.Money(e.now, true), ns.Money(e.usual, true)))
            row.extra:SetText("")
            count = i
        end
        page.list:Finish(count, L["MOVES_EMPTY"])
    end
end

----------------------------------------------------------------------
-- Ledger: goal, gold of the account, sessions, places and days
----------------------------------------------------------------------

local CLASS_ICON = "Interface\\TargetingFrame\\UI-Classes-Circles"

local function BuildLedgerPage()
    local page = CreateFrame("Frame", nil, ui.body)
    page:SetAllPoints()

    local goal = Card(page, 84)
    goal:SetPoint("TOPLEFT", 0, 0)
    goal.title = Text(goal, "GameFontNormal", C.gold)
    goal.title:SetPoint("TOPLEFT", 10, -9)
    goal.title:SetText(L["GOAL_TITLE"])
    goal.ok = FlatButton(goal, 44, 22, L["GOAL_OK"], true)
    goal.ok:SetPoint("TOPRIGHT", -8, -6)
    goal.box = CreateFrame("EditBox", nil, goal, "InputBoxTemplate")
    goal.box:SetSize(80, 20)
    goal.box:SetPoint("RIGHT", goal.ok, "LEFT", -8, 0)
    goal.box:SetAutoFocus(false)
    goal.box:SetNumeric(true)
    goal.box:SetMaxLetters(7)
    goal.unit = Text(goal, "GameFontHighlightSmall", C.muted)
    goal.unit:SetPoint("RIGHT", goal.box, "LEFT", -10, 0)
    goal.unit:SetText(L["GOAL_UNIT"])
    local function Apply()
        local n = tonumber(goal.box:GetText() or "")
        ns.SetGoal(n and n * 10000 or nil)
        goal.box:ClearFocus()
    end
    goal.box:SetScript("OnEnterPressed", Apply)
    goal.box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    goal.ok:SetScript("OnClick", Apply)
    goal.barBg = goal:CreateTexture(nil, "ARTWORK")
    goal.barBg:SetColorTexture(unpack(C.barBg or { 0, 0, 0, 0.5 }))
    goal.barBg:SetPoint("TOPLEFT", 10, -36)
    goal.barBg:SetSize(INNER - 20, 12)
    goal.bar = goal:CreateTexture(nil, "OVERLAY")
    goal.bar:SetColorTexture(unpack(C.gold))
    goal.bar:SetPoint("TOPLEFT", goal.barBg, "TOPLEFT")
    goal.bar:SetHeight(12)
    goal.text = Text(goal, "GameFontHighlightSmall", C.text, INNER - 20)
    goal.text:SetPoint("TOPLEFT", goal.barBg, "BOTTOMLEFT", 0, -7)
    page.goal = goal

    page.account = Text(page, "GameFontHighlight", C.text, INNER)
    page.account:SetPoint("TOPLEFT", goal, "BOTTOMLEFT", 2, -10)

    page.filter = Filters(page, { "chars", "sessions", "places", "days" },
        { L["LEDGER_CHARS"], L["LEDGER_SESSIONS"], L["LEDGER_PLACES"], L["LEDGER_DAYS"] }, "ledgerView", -124)
    page.list = ScrollList(page, ROW, function(row)
        IconRow(row)
    end)
    page.list:SetPoint("TOPLEFT", 0, -152)
    page.list:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    return page
end

local function RefreshGoal(goal)
    local target, money, left, hours, rate, from = ns.GoalStatus()
    if not target then
        goal.bar:Hide()
        goal.text:SetText(L["GOAL_NONE"])
        return
    end
    if not goal.box:HasFocus() then
        goal.box:SetText(tostring(math.floor(target / 10000)))
    end
    local ratio = math.min(1, money / target)
    goal.bar:SetShown(ratio > 0)
    goal.bar:SetWidth(math.max(1, (INNER - 20) * ratio))
    goal.bar:SetColorTexture(unpack(ratio >= 1 and (C.goalDone or C.green) or C.gold))
    local text = string.format(L["GOAL_PROGRESS"], ns.Money(money), ns.Money(target), math.floor(ratio * 100))
    if left <= 0 then
        text = text .. "  |cff80d873" .. L["GOAL_DONE"] .. "|r"
    elseif hours then
        text = text .. "  " .. string.format(from == "session" and L["GOAL_ETA_SESSION"] or L["GOAL_ETA_HISTORY"],
            ns.Money(left, true), ns.Duration(hours * 3600), ns.Money(rate, true))
    else
        text = text .. "  " .. string.format(L["GOAL_LEFT"], ns.Money(left, true))
    end
    goal.text:SetText(text)
end

local function ClassIcon(row, class)
    local coords = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if coords then
        SetIcon(row, CLASS_ICON)
        row.icon:SetTexCoord(unpack(coords))
    else
        SetIcon(row, LOGO)
        row.icon:SetTexCoord(0, 1, 0, 1)
    end
end

local function RefreshLedgerPage(page)
    RefreshGoal(page.goal)
    local total, day, week = ns.AccountGold()
    local function Change(v)
        if not v then
            return "|cffaaaaaa-|r"
        end
        return (v >= 0 and "|cff80d873+" or "|cffff7766") .. ns.Money(v, true) .. "|r"
    end
    page.account:SetText(string.format(L["ACCOUNT_LINE"], ns.Money(total), Change(day), Change(week)))

    local view = ns.db.ledgerView or "chars"
    Choose(page.filter, view)
    local n = 0
    local function Next()
        n = n + 1
        local row = page.list:Row(n)
        row.icon:SetTexCoord(0, 1, 0, 1)
        return row
    end
    if view == "chars" then
        for _, e in ipairs(ns.CharacterList()) do
            local row, c = Next(), e.c
            ClassIcon(row, c.class)
            row.name:SetText((e.me and "|cffffd24a" or "") .. (c.name or e.key) .. (e.me and "|r" or ""))
            row.value:SetText(ns.Money(c.money or 0))
            row.sub:SetText((c.realm or "") .. " · " .. string.format(L["LEVEL"], c.level or 0))
            row.extra:SetText(ns.Age(c.t))
        end
    elseif view == "sessions" then
        local best = ns.SessionList(true)
        if #best > 0 then
            Heading(Next(), L["SESSIONS_BEST"])
            for i = 1, math.min(3, #best) do
                local row, s = Next(), best[i].s
                SetIcon(row, "Interface\\Icons\\INV_Misc_Coin_01")
                row.name:SetText((s.zone or "?"))
                row.value:SetText(ns.Money(best[i].rate, true) .. " |cffaaaaaa" .. L["PER_HOUR_SHORT"] .. "|r")
                row.sub:SetText(date(L["DATE_FORMAT"], s.start) .. " · " .. ns.Duration(s.active))
                row.extra:SetText(ns.Money(s.value, true))
            end
            Heading(Next(), L["SESSIONS_RECENT"])
        end
        for _, e in ipairs(ns.SessionList(false)) do
            local row, s = Next(), e.s
            SetIcon(row, nil)
            row.name:SetText(s.zone or "?")
            row.value:SetText(ns.Money(e.rate, true) .. " |cffaaaaaa" .. L["PER_HOUR_SHORT"] .. "|r")
            row.sub:SetText(date(L["DATE_FORMAT"], s.start) .. " · " .. ns.Duration(s.active))
            row.extra:SetText(ns.Money(s.value, true))
        end
    elseif view == "places" then
        for _, p in ipairs(ns.PlaceList()) do
            local row = Next()
            SetIcon(row, nil)
            row.name:SetText(p.name)
            row.value:SetText(ns.Money(p.rate, true) .. " |cffaaaaaa" .. L["PER_HOUR_SHORT"] .. "|r")
            row.sub:SetText(string.format(L["PLACE_LINE"], ns.Duration(p.secs)))
            row.extra:SetText(ns.Money(p.value, true))
        end
    else
        for _, d in ipairs(ns.DayList()) do
            local row = Next()
            SetIcon(row, nil)
            local y, m, dd = d.day:match("(%d+)-(%d+)-(%d+)")
            local stamp = time({ year = tonumber(y), month = tonumber(m), day = tonumber(dd), hour = 12 })
            row.name:SetText(date(L["DAY_FORMAT"], stamp))
            row.value:SetText(ns.Money(d.value, true))
            row.sub:SetText(string.format(L["PLACE_LINE"], ns.Duration(d.secs)))
            row.extra:SetText(d.rate and (ns.Money(d.rate, true) .. " " .. L["PER_HOUR_SHORT"]) or "")
        end
    end
    for i = 1, n do
        local row = page.list.rows[i]
        row:SetScript("OnEnter", function(self) self.hover:Show() end)
        row:SetScript("OnLeave", function(self) self.hover:Hide() end)
    end
    local empty = ({ sessions = L["SESSIONS_EMPTY"], places = L["PLACES_EMPTY"], days = L["DAYS_EMPTY"] })[view]
    page.list:Finish(n, empty)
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
    if #ns.InstanceSummary() > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(ns.InstanceText(), 1, 0.82, 0.3, true)
    end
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
    SetScanState(scanButton)
    if ui.pages.market and ui.pages.market.scan then
        SetScanState(ui.pages.market.scan)
    end
end

-- The auction house window is loaded by the game when it first opens,
-- sometimes after our event: we look for it again for a few moments.
local function AuctionParent()
    return AuctionHouseFrame or AuctionFrame
end

local function PlaceScanButton()
    local parent = AuctionParent()
    if not parent then
        return false
    end
    if not scanButton then
        scanButton = CreateFrame("Button", "GoldRushScanButton", parent, "UIPanelButtonTemplate")
        scanButton:SetSize(170, 24)
        -- Under the bottom right corner, where neither the game nor other
        -- auction addons put anything.
        scanButton:SetPoint("TOPRIGHT", parent, "BOTTOMRIGHT", -6, -2)
        scanButton:SetFrameStrata(parent:GetFrameStrata() or "HIGH")
        scanButton:SetFrameLevel((parent:GetFrameLevel() or 1) + 50)
        scanButton:SetScript("OnClick", function()
            ns.StartScan()
        end)
        scanButton:SetScript("OnEnter", ScanTooltip)
        scanButton:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        if parent.HookScript then
            parent:HookScript("OnShow", function()
                ns.RefreshScanButton()
            end)
        end
        C_Timer.NewTicker(5, ns.RefreshScanButton)
    end
    scanButton:Show()
    ns.RefreshScanButton()
    return true
end

function ns.ShowScanButton()
    if PlaceScanButton() then
        return
    end
    local tries = 0
    C_Timer.NewTicker(0.25, function(ticker)
        tries = tries + 1
        if PlaceScanButton() or tries >= 40 or not ns.atAuction then
            ticker:Cancel()
        end
    end)
end

----------------------------------------------------------------------
-- Public functions
----------------------------------------------------------------------

local function BuildWindow()
    BuildShell()
    ui.pages.session = BuildSessionPage()
    ui.pages.spots = BuildSpotsPage()
    ui.pages.gather = BuildGatherPage()
    ui.pages.sell = BuildSellPage()
    ui.pages.craft = BuildCraftPage()
    ui.pages.market = BuildMarketPage()
    ui.pages.ledger = BuildLedgerPage()
end

-- Builds the window again at its new size (after a resize or a reset).
function ns.RebuildWindow()
    if not frame then
        return
    end
    local shown = frame:IsShown()
    frame:Hide()
    frame:SetScript("OnHide", nil)
    frame = nil
    ui = { pages = {} }
    BuildWindow()
    if shown then
        ns.ShowWindow(ns.db.tab)
    end
end

function ns.CreateUI()
    if frame then
        return
    end
    BuildWindow()
    BuildCounter()
    counter:SetShown(ns.db.showCounter)
    ns.RefreshCounter()
end

function ns.SelectTab(key)
    if not ui.pages[key] then
        key = "session"
    end
    ns.db.tab = key
    for k, tab in pairs(ui.tabs) do
        local on = (k == key)
        tab.selected = on
        tab.coin:SetShown(on)
        tab.ring:SetVertexColor(unpack(on and C.gold or C.cardBorder))
        tab.icon:SetDesaturated(not on)
        tab.icon:SetAlpha(on and 1 or 0.7)
        tab.label:SetTextColor(unpack(on and C.gold or C.muted))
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
    if not ui.pages[key] then
        key = "session"
    end
    local refresh = {
        spots = RefreshSpotsPage, gather = RefreshGatherPage, sell = RefreshSellPage, craft = RefreshCraftPage,
        market = RefreshMarketPage, ledger = RefreshLedgerPage, session = RefreshSessionPage,
    }
    refresh[key](ui.pages[key])
    ui.footer:SetText(PriceStatus())
end
