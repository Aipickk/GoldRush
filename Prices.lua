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
    if not stamp then
        ns.RecordHistory(itemID, unitPrice)
    end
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

-- Merchant price without asking the server (for the thousands of items
-- of a full scan): nil when the game doesn't know the item yet.
local function CachedVendorPrice(itemID)
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    return getInfo and select(11, getInfo(itemID)) or nil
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
    -- Mister Graphed (Riverglades) sells some rare materials at a fixed
    -- price: nobody pays more than that at the auction house.
    local cap = ns.PRICE_CAP and ns.PRICE_CAP[itemID]
    if cap and fromAuction > cap then
        fromAuction = cap
    end
    if fromAuction > vendor then
        return fromAuction, "ah"
    elseif vendor > 0 then
        return vendor, "vendor"
    end
    return 0, nil
end

----------------------------------------------------------------------
-- Price history: the lowest price of each day an item was seen (14
-- days), the usual price (median of the days before today) and the
-- trend of today's price against it.
----------------------------------------------------------------------

local HISTORY_DAYS = 14

local function HistoryBook()
    local key = RealmKey()
    ns.db.history[key] = ns.db.history[key] or {}
    return ns.db.history[key]
end

-- hist = { day1, price1, day2, price2, ... }, oldest first.
function ns.RecordHistory(itemID, price, stamp)
    if type(itemID) ~= "number" or type(price) ~= "number" or price <= 0 then
        return
    end
    local book = HistoryBook()
    local day = ns.DayNumber(stamp)
    local hist = book[itemID]
    if not hist then
        book[itemID] = { day, math.floor(price) }
        return
    end
    local n = #hist
    if hist[n - 1] == day then
        hist[n] = math.min(hist[n], math.floor(price))
    else
        hist[n + 1], hist[n + 2] = day, math.floor(price)
    end
    while #hist > HISTORY_DAYS * 2 or (hist[1] and hist[1] < day - HISTORY_DAYS) do
        table.remove(hist, 1)
        table.remove(hist, 1)
    end
end

function ns.PriceHistory(itemID)
    return HistoryBook()[itemID]
end

-- Median of the days before today, with how many days it is made of.
-- Needs three days at least.
function ns.UsualPrice(itemID)
    local hist = HistoryBook()[itemID]
    if not hist then
        return nil
    end
    local today = ns.DayNumber()
    local values = {}
    for i = 1, #hist, 2 do
        if hist[i] < today then
            values[#values + 1] = hist[i + 1]
        end
    end
    if #values < 3 then
        return nil, #values
    end
    table.sort(values)
    local mid = math.floor((#values + 1) / 2)
    local median = (#values % 2 == 1) and values[mid] or (values[mid] + values[mid + 1]) / 2
    return median, #values
end

-- Today's auction price against the usual one: ratio - 1 (0.25 = 25 %
-- dearer), or nil while the history is too short.
function ns.PriceTrend(itemID)
    local usual = ns.UsualPrice(itemID)
    local now = ns.AuctionPrice(itemID)
    if not usual or not now or usual <= 0 then
        return nil
    end
    return now / usual - 1, now, usual
end

----------------------------------------------------------------------
-- What buying an item costs: the merchant price when a merchant was
-- seen selling it, the lowest auction price, or for the usual merchant
-- goods (thread, vials, dyes, flux, spices...) four times what a
-- merchant pays for them, until a merchant is seen.
----------------------------------------------------------------------

local MERCHANT_GOODS = {
    [159] = true, [1179] = true, [2320] = true, [2321] = true, [2324] = true, [2325] = true,
    [2604] = true, [2605] = true, [2678] = true, [2692] = true, [2880] = true, [3371] = true,
    [3372] = true, [3466] = true, [3713] = true, [3857] = true, [4289] = true, [4291] = true,
    [4340] = true, [4341] = true, [4342] = true, [4399] = true, [4400] = true, [4470] = true,
    [6217] = true, [6260] = true, [6261] = true, [8343] = true, [8925] = true, [10290] = true,
    [10647] = true, [10648] = true, [11291] = true, [14341] = true, [18256] = true, [30817] = true,
    [17194] = true, [17196] = true, [6530] = true, [2596] = true, [1708] = true,
}

function ns.RecordMerchant()
    if not (GetMerchantNumItems and GetMerchantItemInfo and GetMerchantItemLink) then
        return
    end
    for i = 1, GetMerchantNumItems() do
        local _, _, price, quantity, available, _, _, extended = GetMerchantItemInfo(i)
        local itemID = ns.ItemIDFromLink(GetMerchantItemLink(i))
        if itemID and price and price > 0 and not extended and available ~= 0 then
            ns.db.vendorBuy[itemID] = price / math.max(1, quantity or 1)
        end
    end
end

-- Cost of one unit and where it comes from: "merchant", "ah",
-- "estimate", or nil when unknown.
function ns.BuyPrice(itemID)
    local merchant = ns.db.vendorBuy[itemID]
    local auction = ns.AuctionPrice(itemID)
    if merchant and (not auction or merchant <= auction) then
        return merchant, "merchant"
    end
    if auction then
        return auction, "ah"
    end
    if MERCHANT_GOODS[itemID] then
        local sell = ns.VendorPrice(itemID)
        if sell and sell > 0 then
            return sell * 4, "estimate"
        end
    end
    return nil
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

----------------------------------------------------------------------
-- Bargains of a full scan:
--   "vendor": sold under what a merchant pays for it, buy and sell to
--             the merchant;
--   "resale": at 70 % of the usual price or less, buy and sell again
--             at the usual price (after the auction house cut).
----------------------------------------------------------------------

local BARGAIN_MIN = 2000 -- 20 silver of profit at least
local RESALE_RATIO = 0.7

function ns.FindBargain(itemID, t, out)
    local vendor = CachedVendorPrice(itemID) or 0
    local usual = ns.UsualPrice(itemID)
    local kind, limit, gain
    if vendor > 0 and t.p < vendor then
        kind, limit = "vendor", vendor
        gain = function(unit) return vendor - unit end
    elseif usual and t.p <= usual * RESALE_RATIO then
        local resale = usual * (1 - AH_CUT)
        kind, limit = "resale", usual * RESALE_RATIO
        gain = function(unit) return resale - unit end
    else
        return
    end
    local qty, cost, profit = 0, 0, 0
    local list = t.list
    for i = 1, #list, 2 do
        local unit, count = list[i], list[i + 1]
        if unit < limit and gain(unit) > 0 then
            qty = qty + count
            cost = cost + unit * count
            profit = profit + gain(unit) * count
        end
    end
    if qty > 0 and profit >= BARGAIN_MIN then
        out[#out + 1] = { id = itemID, kind = kind, price = math.floor(t.p), usual = usual and math.floor(usual),
            vendor = vendor, qty = qty, cost = math.floor(cost), profit = math.floor(profit) }
    end
end

function ns.Bargains()
    local b = ns.db.bargains[RealmKey()]
    return b and b.list or {}, b and b.t
end

-- Items whose price moved the most against their usual price, among
-- items worth at least 20 silver.
function ns.PriceMoves()
    local list = {}
    for itemID in pairs(HistoryBook()) do
        local ratio, now, usual = ns.PriceTrend(itemID)
        if ratio and usual >= 2000 and math.abs(ratio) >= 0.15 then
            list[#list + 1] = { id = itemID, ratio = ratio, now = now, usual = usual }
        end
    end
    table.sort(list, function(a, b) return math.abs(a.ratio) > math.abs(b.ratio) end)
    while #list > 80 do
        table.remove(list)
    end
    return list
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
                t = { p = unit, q = count, list = {} }
                scanTotals[itemID] = t
            end
            local list = t.list
            list[#list + 1] = unit
            list[#list + 1] = count
        end
    end
    scanIndex = last + 1
    if scanIndex < scanCount then
        C_Timer.After(0, ReadChunk)
        return
    end
    local stamp, items = time(), 0
    local bargains = {}
    for itemID, t in pairs(scanTotals) do
        ns.FindBargain(itemID, t, bargains)
        ns.RecordPrice(itemID, t.p, t.q, stamp)
        ns.RecordHistory(itemID, t.p, stamp)
        items = items + 1
    end
    table.sort(bargains, function(a, b) return a.profit > b.profit end)
    while #bargains > 80 do
        table.remove(bargains)
    end
    ns.db.bargains[RealmKey()] = { t = stamp, list = bargains }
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
            if ns.RefreshScanButton then
                ns.RefreshScanButton()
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
