local _, ns = ...
local L = ns.L

----------------------------------------------------------------------
-- What to sell: the items in the bags, the bank (read when it is open)
-- and the mailbox (read when it is open), where each one sells best,
-- and selling every grey item at a merchant in one click.
----------------------------------------------------------------------

local atMerchant = false
local selling = false

local function GetSlots(bag)
    if C_Container and C_Container.GetContainerNumSlots then
        return C_Container.GetContainerNumSlots(bag) or 0
    end
    return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end

-- itemID, count, quality, bound, noValue of one bag slot.
local function SlotInfo(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info and info.itemID then
            return info.itemID, info.stackCount or 1, info.quality, info.isBound, info.hasNoValue
        end
        return nil
    end
    if GetContainerItemInfo then
        local _, count, _, quality, _, _, link, _, noValue, itemID, bound = GetContainerItemInfo(bag, slot)
        itemID = itemID or ns.ItemIDFromLink(link)
        if itemID then
            return itemID, count or 1, quality, bound, noValue
        end
    end
    return nil
end

local function BagList(first, last)
    local list = {}
    for bag = first, last do
        list[#list + 1] = bag
    end
    return list
end

local function NumBags()
    return NUM_BAG_SLOTS or 4
end

local function BankBags()
    local list = { BANK_CONTAINER or -1 }
    local first = NumBags() + 1
    for bag = first, first + (NUM_BANKBAGSLOTS or 6) - 1 do
        list[#list + 1] = bag
    end
    return list
end

-- { ["itemID:b"] = { id, count, bound } } for a list of bags.
local function ReadBags(bags, into)
    into = into or {}
    for _, bag in ipairs(bags) do
        for slot = 1, GetSlots(bag) do
            local itemID, count, _, bound, noValue = SlotInfo(bag, slot)
            if itemID and not noValue then
                local key = itemID .. (bound and ":b" or "")
                local e = into[key]
                if e then
                    e.count = e.count + count
                else
                    into[key] = { id = itemID, count = count, bound = bound and true or nil }
                end
            end
        end
    end
    return into
end

local function ReadBank()
    ns.char.bank = ReadBags(BankBags())
    ns.char.bankTime = time()
end

local function ReadMail()
    if not (GetInboxNumItems and GetInboxHeaderInfo and GetInboxItem) then
        return
    end
    local items, money = {}, 0
    for i = 1, GetInboxNumItems() do
        local _, _, _, _, gold, cod = GetInboxHeaderInfo(i)
        if (cod or 0) == 0 then
            money = money + (gold or 0)
            for j = 1, ATTACHMENTS_MAX_RECEIVE or 16 do
                local _, itemID, _, count = GetInboxItem(i, j)
                if itemID then
                    local key = tostring(itemID)
                    local e = items[key]
                    if e then
                        e.count = e.count + (count or 1)
                    else
                        items[key] = { id = itemID, count = count or 1 }
                    end
                end
            end
        end
    end
    ns.char.mail = items
    ns.char.mailMoney = money
    ns.char.mailTime = time()
end

----------------------------------------------------------------------
-- Where an item sells best
----------------------------------------------------------------------

-- One entry of the What to sell list.
local function Advise(e, place)
    local vendor = ns.VendorPrice(e.id) or 0
    local auction = ns.AuctionPrice(e.id)
    local fromAuction = auction and math.floor(auction * 0.95) or 0
    local quality = ns.ItemQuality(e.id)
    local where, unit
    if e.bound or (quality == 0) or fromAuction <= vendor then
        where, unit = (vendor > 0) and "vendor" or nil, vendor
    else
        where, unit = "ah", fromAuction
    end
    return {
        id = e.id, count = e.count, bound = e.bound, place = place, quality = quality,
        where = where, unit = unit, total = unit * e.count, vendor = vendor, auction = fromAuction,
        -- Worth much more at the auction house than at a merchant.
        better = where == "ah" and vendor > 0 and fromAuction >= vendor * 2,
    }
end

-- Totals of the bags, the bank and the mail, and the list for a place
-- ("bags", "bank", "mail" or "all"), best value first.
function ns.SellList(which)
    local sets = {
        bags = ReadBags(BagList(0, NumBags())),
        bank = ns.char.bank or {},
        mail = ns.char.mail or {},
    }
    local totals = { bags = 0, bank = 0, mail = ns.char.mailMoney or 0, junk = 0, junkCount = 0 }
    local list = {}
    for place, set in pairs(sets) do
        for _, e in pairs(set) do
            local a = Advise(e, place)
            totals[place] = totals[place] + a.total
            if place == "bags" and a.quality == 0 and a.vendor > 0 then
                totals.junk = totals.junk + a.total
                totals.junkCount = totals.junkCount + e.count
            end
            if (which == "all" or which == place) and a.total > 0 then
                list[#list + 1] = a
            end
        end
    end
    table.sort(list, function(a, b)
        if a.total ~= b.total then
            return a.total > b.total
        end
        return a.id < b.id
    end)
    return list, totals
end

function ns.InventoryTimes()
    return ns.char.bankTime, ns.char.mailTime
end

----------------------------------------------------------------------
-- Sell every grey item at a merchant
----------------------------------------------------------------------

local function UseItem(bag, slot)
    if C_Container and C_Container.UseContainerItem then
        C_Container.UseContainerItem(bag, slot)
    elseif UseContainerItem then
        UseContainerItem(bag, slot)
    end
end

function ns.AtMerchant()
    return atMerchant
end

function ns.SellJunk()
    if not atMerchant then
        ns.Print(L["JUNK_NO_MERCHANT"])
        return
    end
    if selling then
        return
    end
    local slots, value, items = {}, 0, 0
    for bag = 0, NumBags() do
        for slot = 1, GetSlots(bag) do
            local itemID, count, quality, _, noValue = SlotInfo(bag, slot)
            if itemID and quality == 0 and not noValue then
                local price = ns.VendorPrice(itemID) or 0
                if price > 0 then
                    slots[#slots + 1] = { bag, slot }
                    value = value + price * count
                    items = items + count
                end
            end
        end
    end
    if #slots == 0 then
        ns.Print(L["JUNK_NONE"])
        return
    end
    selling = true
    local i = 0
    -- A few items at a time, so the merchant takes them all.
    local function Step()
        if not atMerchant then
            selling = false
            ns.Print(L["JUNK_STOPPED"])
            return
        end
        for _ = 1, 6 do
            i = i + 1
            local s = slots[i]
            if not s then
                selling = false
                ns.Print(string.format(L["JUNK_DONE"], items, ns.Money(value)))
                if ns.Refresh then
                    ns.Refresh()
                end
                return
            end
            UseItem(s[1], s[2])
        end
        C_Timer.After(0.25, Step)
    end
    Step()
end

-- A button on the merchant window.
local junkButton
local function ShowJunkButton()
    local parent = MerchantFrame
    if not parent then
        return
    end
    if not junkButton then
        junkButton = CreateFrame("Button", "GoldRushJunkButton", parent, "UIPanelButtonTemplate")
        junkButton:SetSize(140, 22)
        junkButton:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -30, -28)
        junkButton:SetText(L["JUNK_BUTTON"])
        junkButton:SetScript("OnClick", ns.SellJunk)
        junkButton:SetScript("OnEnter", function(self)
            local _, totals = ns.SellList("bags")
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(L["TITLE"])
            GameTooltip:AddLine(string.format(L["JUNK_TIP"], totals.junkCount, ns.Money(totals.junk)), 1, 1, 1, true)
            GameTooltip:Show()
        end)
        junkButton:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
    end
    junkButton:Show()
end

----------------------------------------------------------------------
-- Events
----------------------------------------------------------------------

function ns.StartInventory()
    local f = CreateFrame("Frame")
    local bankOpen = false
    for _, event in ipairs({ "MERCHANT_SHOW", "MERCHANT_CLOSED", "MERCHANT_UPDATE", "BANKFRAME_OPENED",
        "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED", "BAG_UPDATE_DELAYED", "MAIL_INBOX_UPDATE",
        "MAIL_SHOW", "MAIL_CLOSED" }) do
        pcall(f.RegisterEvent, f, event)
    end
    local pending = false
    local function Later()
        if pending then
            return
        end
        pending = true
        C_Timer.After(0.5, function()
            pending = false
            if ns.Refresh then
                ns.Refresh()
            end
        end)
    end
    f:SetScript("OnEvent", function(_, event)
        if event == "MERCHANT_SHOW" then
            atMerchant = true
            ns.RecordMerchant()
            ShowJunkButton()
        elseif event == "MERCHANT_UPDATE" then
            ns.RecordMerchant()
        elseif event == "MERCHANT_CLOSED" then
            atMerchant = false
        elseif event == "BANKFRAME_OPENED" then
            bankOpen = true
            ReadBank()
        elseif event == "BANKFRAME_CLOSED" then
            bankOpen = false
        elseif event == "PLAYERBANKSLOTS_CHANGED" or (event == "BAG_UPDATE_DELAYED" and bankOpen) then
            ReadBank()
        elseif event == "MAIL_SHOW" or event == "MAIL_INBOX_UPDATE" then
            ReadMail()
        end
        Later()
    end)
end
