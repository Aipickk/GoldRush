local _, ns = ...
local L = ns.L

----------------------------------------------------------------------
-- Prices
--
-- An addon can't read prices on the Internet, so Gold Rush uses what
-- the game shows:
--   * the auction house of the player's realm and faction: a full scan
--     (allowed every 15 minutes) and every search the player makes;
--   * Auctionator or TradeSkillMaster when they are installed;
--   * the price a merchant pays for the item.
-- The value of an item is what selling it brings: the lowest auction
-- price minus the auction house cut, or the merchant price when that
-- is better.
----------------------------------------------------------------------

local AH_CUT = 0.05
local SCAN_WAIT = 15 * 60
local FRESH = 3 * 86400 -- older auction prices are still used, but marked

local scanning, scanTotals, scanIndex, scanCount

local function RealmKey()
    local realm = GetRealmName and GetRealmName() or ""
    local faction = UnitFactionGroup and UnitFactionGroup("player") or ""
    return realm .. "|" .. faction
end
ns.RealmKey = RealmKey

local function Book()
    local key = RealmKey()
    ns.db.prices[key] = ns.db.prices[key] or {}
    return ns.db.prices[key]
end

-- Remembers the lowest unit price seen for an item.
function ns.RecordPrice(itemID, unitPrice, quantity, stamp)
    if type(itemID) ~= "number" or type(unitPrice) ~= "number" or unitPrice <= 0 then
        return
    end
    Book()[itemID] = { p = math.floor(unitPrice), q = quantity or 0, t = stamp or time() }
end

function ns.VendorPrice(itemID)
    local price
    if C_Item and C_Item.GetItemInfo then
        price = select(11, C_Item.GetItemInfo(itemID))
    elseif GetItemInfo then
        price = select(11, GetItemInfo(itemID))
    end
    if price == nil then
        ns.ItemName(itemID) -- asks the server, the value fills in when it answers
    end
    return price
end

-- Other addons' prices, when one of them is loaded.
local function OtherAddonPrice(itemID)
    if Auctionator and Auctionator.API and Auctionator.API.v1 and Auctionator.API.v1.GetAuctionPriceByItemID then
        local ok, price = pcall(Auctionator.API.v1.GetAuctionPriceByItemID, "Gold Rush", itemID)
        if ok and type(price) == "number" and price > 0 then
            return price, "Auctionator"
        end
    end
    if TSM_API and TSM_API.GetCustomPriceValue then
        local ok, price = pcall(TSM_API.GetCustomPriceValue, "dbminbuyout", "i:" .. itemID)
        if ok and type(price) == "number" and price > 0 then
            return price, "TSM"
        end
    end
    return nil
end

-- The auction price of an item: { price, source, stamp, quantity }.
function ns.AuctionPrice(itemID)
    local own = Book()[itemID]
    local other, source = OtherAddonPrice(itemID)
    if own and (not other or time() - own.t < FRESH) then
        return own.p, "scan", own.t, own.q
    end
    if other then
        return other, source
    end
    return nil
end

-- What selling one unit brings, and where that number comes from:
-- "ah" (auction house, after its cut), "vendor", or nil when unknown.
function ns.ItemValue(itemID)
    local vendor = ns.VendorPrice(itemID) or 0
    local auction = ns.AuctionPrice(itemID)
    local fromAuction = auction and math.floor(auction * (1 - AH_CUT)) or 0
    if fromAuction > vendor then
        return fromAuction, "ah"
    elseif vendor > 0 then
        return vendor, "vendor"
    end
    return 0, nil
end

function ns.PriceCount()
    local n = 0
    for _ in pairs(Book()) do
        n = n + 1
    end
    return n
end

function ns.LastScan()
    return ns.db.scans[RealmKey()]
end

----------------------------------------------------------------------
-- Full scan
----------------------------------------------------------------------

function ns.ScanWait()
    local last = ns.LastScan()
    if not last then
        return 0
    end
    return math.max(0, SCAN_WAIT - (time() - last))
end

local function ScanStatusChanged()
    if ns.RefreshScanButton then
        ns.RefreshScanButton()
    end
    if ns.Refresh then
        ns.Refresh()
    end
end

-- Reads the replicated list a few thousand auctions per frame so the
-- game doesn't freeze.
local function ReadChunk()
    if not scanning then
        return
    end
    local last = math.min(scanCount - 1, scanIndex + 2000)
    for i = scanIndex, last do
        local info = { C_AuctionHouse.GetReplicateItemInfo(i) }
        local count, buyout, itemID = info[3], info[10], info[17]
        if itemID and count and count > 0 and buyout and buyout > 0 then
            local unit = buyout / count
            local t = scanTotals[itemID]
            if t then
                if unit < t.p then
                    t.p = unit
                end
                t.q = t.q + count
            else
                scanTotals[itemID] = { p = unit, q = count }
            end
        end
    end
    scanIndex = last + 1
    if scanIndex < scanCount then
        C_Timer.After(0, ReadChunk)
        return
    end
    local stamp, items = time(), 0
    for itemID, t in pairs(scanTotals) do
        ns.RecordPrice(itemID, t.p, t.q, stamp)
        items = items + 1
    end
    ns.db.scans[RealmKey()] = stamp
    scanning, scanTotals = nil, nil
    ns.Print(string.format(L["SCAN_DONE"], ns.Group(scanCount), ns.Group(items)))
    ScanStatusChanged()
end

function ns.StartScan()
    if scanning then
        return
    end
    if not (C_AuctionHouse and C_AuctionHouse.ReplicateItems) then
        ns.Print(L["SCAN_UNAVAILABLE"])
        return
    end
    local wait = ns.ScanWait()
    if wait > 0 then
        ns.Print(string.format(L["SCAN_WAIT"], math.ceil(wait / 60)))
        return
    end
    scanning = "waiting"
    C_AuctionHouse.ReplicateItems()
    ns.Print(L["SCAN_STARTED"])
    ScanStatusChanged()
end

function ns.IsScanning()
    return scanning ~= nil
end

local function OnReplicateList()
    if scanning ~= "waiting" then
        return
    end
    scanning = "reading"
    scanTotals, scanIndex = {}, 0
    scanCount = C_AuctionHouse.GetNumReplicateItems() or 0
    ReadChunk()
end

----------------------------------------------------------------------
-- Prices seen while the player browses the auction house
----------------------------------------------------------------------

local function RecordBrowse()
    if not (C_AuctionHouse and C_AuctionHouse.GetBrowseResults) then
        return
    end
    local ok, results = pcall(C_AuctionHouse.GetBrowseResults)
    if not ok or type(results) ~= "table" then
        return
    end
    for _, r in ipairs(results) do
        local key = r.itemKey
        if key and key.itemID and r.minPrice and r.minPrice > 0 then
            ns.RecordPrice(key.itemID, r.minPrice, r.totalQuantity)
        end
    end
end

local function RecordCommodity(itemID)
    if not (itemID and C_AuctionHouse and C_AuctionHouse.GetCommoditySearchResultInfo) then
        return
    end
    local ok, first = pcall(C_AuctionHouse.GetCommoditySearchResultInfo, itemID, 1)
    if ok and type(first) == "table" and first.unitPrice then
        local quantity = C_AuctionHouse.GetCommoditySearchResultsQuantity
            and C_AuctionHouse.GetCommoditySearchResultsQuantity(itemID) or nil
        ns.RecordPrice(itemID, first.unitPrice, quantity)
    end
end

local function RecordItemSearch(itemKey)
    if not (itemKey and itemKey.itemID and C_AuctionHouse and C_AuctionHouse.GetItemSearchResultInfo) then
        return
    end
    local ok, first = pcall(C_AuctionHouse.GetItemSearchResultInfo, itemKey, 1)
    if ok and type(first) == "table" and first.buyoutAmount and first.buyoutAmount > 0 then
        local quantity = C_AuctionHouse.GetItemSearchResultsQuantity
            and C_AuctionHouse.GetItemSearchResultsQuantity(itemKey) or nil
        ns.RecordPrice(itemKey.itemID, first.buyoutAmount / math.max(1, first.quantity or 1), quantity)
    end
end

----------------------------------------------------------------------
-- Start
----------------------------------------------------------------------

function ns.StartPrices()
    local f = CreateFrame("Frame")
    for _, event in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "REPLICATE_ITEM_LIST_UPDATE",
        "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
        "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED" }) do
        pcall(f.RegisterEvent, f, event)
    end
    f:SetScript("OnEvent", function(_, event, arg1)
        if event == "AUCTION_HOUSE_SHOW" then
            ns.atAuction = true
            if ns.ShowScanButton then
                ns.ShowScanButton()
            end
        elseif event == "AUCTION_HOUSE_CLOSED" then
            ns.atAuction = false
            if scanning == "waiting" then
                scanning = nil
            end
        elseif event == "REPLICATE_ITEM_LIST_UPDATE" then
            OnReplicateList()
        elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
            RecordBrowse()
        elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
            RecordCommodity(arg1)
        elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
            RecordItemSearch(arg1)
        end
    end)
end
