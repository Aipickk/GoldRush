local _, ns = ...
local L = ns.L

----------------------------------------------------------------------
-- What to craft: the recipes of each profession, read when its window
-- is open, with the cost of their materials and what the item sells
-- for, and the cooldowns worth using (transmutes, Mooncloth...).
----------------------------------------------------------------------

-- Recipes with a long cooldown, by spell ID.
local COOLDOWN_SPELLS = {
    [17187] = true, -- Transmute: Arcanite
    [18560] = true, -- Mooncloth
    [11479] = true, -- Transmute: Iron to Gold
    [11480] = true, -- Transmute: Mithril to Truesilver
    [17559] = true, [17560] = true, [17561] = true, [17562] = true,
    [17563] = true, [17564] = true, [17565] = true, [17566] = true, -- elemental transmutes
    [25146] = true, -- Transmute: Elemental Fire
}

local function SpellFromLink(link)
    return type(link) == "string" and tonumber(link:match("enchant:(%d+)") or link:match("spell:(%d+)")) or nil
end

-- Modern profession window.
local function ReadModern()
    local info = C_TradeSkillUI.GetBaseProfessionInfo and C_TradeSkillUI.GetBaseProfessionInfo()
    local prof = info and info.professionName
    if not prof or prof == "" then
        return nil
    end
    local list = {}
    for _, recipeID in ipairs(C_TradeSkillUI.GetAllRecipeIDs() or {}) do
        local r = C_TradeSkillUI.GetRecipeInfo(recipeID)
        local s = r and r.learned and C_TradeSkillUI.GetRecipeSchematic
            and C_TradeSkillUI.GetRecipeSchematic(recipeID, false)
        if s and s.outputItemID then
            local mats = {}
            for _, slot in ipairs(s.reagentSlotSchematics or {}) do
                local reagent = slot.reagents and slot.reagents[1]
                if reagent and reagent.itemID and (slot.quantityRequired or 0) > 0 then
                    mats[#mats + 1] = { reagent.itemID, slot.quantityRequired }
                end
            end
            local cd = C_TradeSkillUI.GetRecipeCooldown and C_TradeSkillUI.GetRecipeCooldown(recipeID)
            list[#list + 1] = { item = s.outputItemID, min = s.quantityMin or 1, max = s.quantityMax or 1,
                mats = mats, spell = recipeID, name = r.name, cd = cd }
        end
    end
    return prof, list
end

-- Trade skill window of older clients.
local function ReadClassic()
    local prof = GetTradeSkillLine and GetTradeSkillLine()
    if not prof or prof == "" or prof == "UNKNOWN" then
        return nil
    end
    local list = {}
    for i = 1, GetNumTradeSkills() do
        local name, kind = GetTradeSkillInfo(i)
        local item = kind ~= "header" and ns.ItemIDFromLink(GetTradeSkillItemLink(i))
        if item then
            local mats = {}
            for j = 1, GetTradeSkillNumReagents(i) do
                local _, _, count = GetTradeSkillReagentInfo(i, j)
                local id = ns.ItemIDFromLink(GetTradeSkillReagentItemLink(i, j))
                if id and count then
                    mats[#mats + 1] = { id, count }
                end
            end
            local low, high = GetTradeSkillNumMade(i)
            list[#list + 1] = { item = item, min = low or 1, max = high or low or 1, mats = mats,
                spell = GetTradeSkillRecipeLink and SpellFromLink(GetTradeSkillRecipeLink(i)), name = name,
                cd = GetTradeSkillCooldown and GetTradeSkillCooldown(i) }
        end
    end
    return prof, list
end

-- Craft window (Enchanting on Classic clients): only recipes that make
-- an item (wands, oils, rods).
local function ReadCraft()
    local prof = GetCraftDisplaySkillLine and GetCraftDisplaySkillLine()
    if not prof then
        return nil
    end
    local list = {}
    for i = 1, GetNumCrafts() do
        local name, _, kind = GetCraftInfo(i)
        local item = kind ~= "header" and GetCraftItemLink and ns.ItemIDFromLink(GetCraftItemLink(i))
        if item then
            local mats = {}
            for j = 1, GetCraftNumReagents(i) do
                local _, _, count = GetCraftReagentInfo(i, j)
                local id = ns.ItemIDFromLink(GetCraftReagentItemLink(i, j))
                if id and count then
                    mats[#mats + 1] = { id, count }
                end
            end
            list[#list + 1] = { item = item, min = 1, max = 1, mats = mats, name = name }
        end
    end
    return prof, list
end

local function Save(prof, list)
    if not prof or not list or #list == 0 then
        return
    end
    local now = time()
    local cds = ns.char.cooldowns
    for _, r in ipairs(list) do
        if r.spell and (COOLDOWN_SPELLS[r.spell] or (r.cd and r.cd > 0)) then
            cds[r.spell] = { name = r.name, item = r.item, ready = now + (r.cd or 0), prof = prof,
                min = r.min, max = r.max, mats = r.mats }
        end
        r.cd = nil
    end
    ns.char.recipes[prof] = { t = now, list = list }
end

function ns.ReadProfession()
    local craftShown = _G.CraftFrame and _G.CraftFrame:IsShown()
    local readers = {}
    if craftShown and GetNumCrafts then
        readers[#readers + 1] = ReadCraft
    end
    if C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeSchematic then
        readers[#readers + 1] = ReadModern
    end
    if GetNumTradeSkills and GetTradeSkillItemLink then
        readers[#readers + 1] = ReadClassic
    end
    -- The first way of reading that finds recipes wins.
    for _, read in ipairs(readers) do
        local ok, prof, list = pcall(read)
        if ok and prof and list and #list > 0 then
            Save(prof, list)
            return
        end
    end
end

----------------------------------------------------------------------
-- Profit of a recipe
----------------------------------------------------------------------

-- Cost of the materials of one craft. Materials already in the bags
-- count for what selling them would bring; the others for what buying
-- them costs. Also: how many crafts the bags allow, and whether a
-- material has no price at all.
function ns.RecipeCost(r)
    local cost, missing, canMake = 0, false, math.huge
    local parts = {}
    for _, m in ipairs(r.mats) do
        local id, need = m[1], m[2]
        local have = C_Item and C_Item.GetItemCount and C_Item.GetItemCount(id) or (GetItemCount and GetItemCount(id)) or 0
        canMake = math.min(canMake, math.floor(have / need))
        local unit, source
        if have >= need then
            unit, source = ns.ItemValue(id), "bags"
        end
        if not unit or unit <= 0 then
            unit, source = ns.BuyPrice(id)
        end
        if not unit then
            missing = true
            unit = 0
        end
        cost = cost + unit * need
        parts[#parts + 1] = { id = id, need = need, have = have, unit = unit, source = source }
    end
    if canMake == math.huge then
        canMake = 0
    end
    return cost, canMake, missing, parts
end

function ns.RecipeEntry(r, prof)
    local cost, canMake, missing, parts = ns.RecipeCost(r)
    local unit, source = ns.ItemValue(r.item)
    local made = ((r.min or 1) + (r.max or r.min or 1)) / 2
    local value = unit * made
    return { r = r, prof = prof, cost = cost, value = value, profit = value - cost, canMake = canMake,
        missing = missing, parts = parts, source = source, made = made }
end

-- Every recipe read so far, best profit first. "profitable" keeps the
-- recipes that earn something.
function ns.CraftList(profitable)
    local list = {}
    for prof, book in pairs(ns.char.recipes) do
        for _, r in ipairs(book.list) do
            local e = ns.RecipeEntry(r, prof)
            if (not profitable or e.profit > 0) and not e.missing and e.source then
                list[#list + 1] = e
            end
        end
    end
    table.sort(list, function(a, b)
        if a.profit ~= b.profit then
            return a.profit > b.profit
        end
        return a.r.item < b.r.item
    end)
    return list
end

function ns.Professions()
    local list = {}
    for prof, book in pairs(ns.char.recipes) do
        list[#list + 1] = { name = prof, t = book.t, count = #book.list }
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

-- Cooldowns, the ready ones first.
function ns.CooldownList()
    local now = time()
    local list = {}
    for spell, c in pairs(ns.char.cooldowns) do
        local e = ns.RecipeEntry(c, c.prof)
        e.spell, e.wait = spell, math.max(0, (c.ready or 0) - now)
        list[#list + 1] = e
    end
    table.sort(list, function(a, b)
        if a.wait ~= b.wait then
            return a.wait < b.wait
        end
        return a.profit > b.profit
    end)
    return list
end

-- Says in the chat when a cooldown that earns something is ready.
local told = {}
local function CheckCooldowns(atLogin)
    local now = time()
    for spell, c in pairs(ns.char.cooldowns) do
        local ready = (c.ready or 0) <= now
        if ready and not told[spell] then
            told[spell] = true
            local e = ns.RecipeEntry(c, c.prof)
            if e.profit > 0 then
                ns.Print(string.format(L["CD_READY"], c.name or ns.ItemName(c.item), ns.Money(e.profit)))
            end
        elseif not ready then
            told[spell] = nil
        end
    end
end

-- After a cooldown recipe is cast, the window may be closed before it
-- updates: start the wait from the cast.
local function OnCast(spellID)
    local c = spellID and ns.char.cooldowns[spellID]
    if c then
        c.ready = math.max(c.ready or 0, time() + 3600)
        told[spellID] = nil
        C_Timer.After(1, ns.ReadProfession)
    end
end

function ns.StartCrafting()
    local f = CreateFrame("Frame")
    for _, event in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_UPDATE",
        "CRAFT_SHOW", "CRAFT_UPDATE", "UNIT_SPELLCAST_SUCCEEDED" }) do
        pcall(f.RegisterEvent, f, event)
    end
    local pending = false
    f:SetScript("OnEvent", function(_, event, unit, _, spellID)
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            if unit == "player" then
                OnCast(spellID)
            end
            return
        end
        if pending then
            return
        end
        pending = true
        C_Timer.After(0.5, function()
            pending = false
            ns.ReadProfession()
            if ns.Refresh then
                ns.Refresh()
            end
        end)
    end)
    C_Timer.After(10, function() CheckCooldowns(true) end)
    C_Timer.NewTicker(60, CheckCooldowns)
end
