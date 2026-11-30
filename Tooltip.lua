local _, ns = ...
local L = ns.L

----------------------------------------------------------------------
-- Item tooltips: what the item sells for at the auction house and at
-- a merchant, with the age of the auction price.
----------------------------------------------------------------------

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
    if vendor and vendor > 0 then
        parts[#parts + 1] = string.format(L["TT_VENDOR"], ns.Money(vendor))
    end
    tooltip:AddDoubleLine(L["TITLE"], table.concat(parts, "  "), 1, 0.82, 0, 1, 1, 1)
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
