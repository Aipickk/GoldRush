local _, ns = ...
local L = ns.L

----------------------------------------------------------------------
-- Item tooltips: what the item sells for at the auction house and at
-- a merchant, with the age of the auction price.
----------------------------------------------------------------------

local SHAPES = "Interface\\AddOns\\GoldRush\\Media\\Shapes\\"

-- An arrow and the change: up in green, down in red, flat in grey
-- (within 5 %).
function ns.TrendText(ratio)
    if math.abs(ratio) < 0.05 then
        return "|cffaaaaaa= " .. ns.SignedPercent(ratio) .. "|r"
    end
    local up = ratio > 0
    local r, g, b = up and 127 or 240, up and 211 or 122, up and 107 or 98
    local icon = string.format("|T%s%s:12:12:0:0:32:32:0:32:0:32:%d:%d:%d|t", SHAPES, up and "ArrowUp" or "ArrowDown", r, g, b)
    return icon .. string.format(" |cff%02x%02x%02x%s|r", r, g, b, ns.SignedPercent(ratio))
end

local function ItemIDFromTooltip(tooltip, data)
    if data and type(data.id) == "number" then
        return data.id
    end
    if tooltip.GetItem then
        local ok, _, link = pcall(tooltip.GetItem, tooltip)
        if ok and type(link) == "string" then
            return tonumber(link:match("item:(%d+)"))
        end
    end
    return nil
end

local function AddLines(tooltip, data)
    if not ns.db or ns.db.tooltip == false or tooltip.goldRushDone then
        return
    end
    local itemID = ItemIDFromTooltip(tooltip, data)
    if not itemID then
        return
    end
    tooltip.goldRushDone = true
    local crate = ns.CrateInfo and ns.CrateInfo(itemID)
    if crate then
        local text = string.format(L["CRATE_FAVOR_N"], crate.c.favor)
        if crate.best then
            text = text .. "  " .. string.format(L["TT_CRATE_BEST"], crate.best.need, ns.ItemName(crate.best.id),
                ns.Money(crate.best.per))
        end
        tooltip:AddDoubleLine(L["TITLE"], text, 1, 0.82, 0, 1, 1, 1)
    elseif itemID == ns.CRATE_UNREAD then
        tooltip:AddLine(L["TT_CRATE_UNREAD"], 1, 0.82, 0, true)
    end
    local auction, source, stamp = ns.AuctionPrice(itemID)
    local vendor = ns.VendorPrice(itemID)
    if not auction and not (vendor and vendor > 0) then
        return
    end
    local parts = {}
    if auction then
        local where = source == "scan" and ns.Age(stamp) or source
        parts[#parts + 1] = string.format(L["TT_AH"], ns.Money(auction), where)
    end
    local trend, _, usual = ns.PriceTrend(itemID)
    if vendor and vendor > 0 then
        parts[#parts + 1] = string.format(L["TT_VENDOR"], ns.Money(vendor))
    end
    tooltip:AddDoubleLine(L["TITLE"], table.concat(parts, "  "), 1, 0.82, 0, 1, 1, 1)
    if trend then
        tooltip:AddDoubleLine(" ", ns.TrendText(trend) .. "  " .. string.format(L["TT_USUAL"], ns.Money(usual)),
            1, 1, 1, 0.8, 0.8, 0.8)
    end
end

function ns.HookTooltips()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, AddLines)
    else
        GameTooltip:HookScript("OnTooltipSetItem", AddLines)
        if ItemRefTooltip then
            ItemRefTooltip:HookScript("OnTooltipSetItem", AddLines)
        end
    end
    for _, tooltip in ipairs({ GameTooltip, ItemRefTooltip }) do
        if tooltip then
            tooltip:HookScript("OnTooltipCleared", function(self)
                self.goldRushDone = nil
            end)
        end
    end
end
