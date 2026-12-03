local _, ns = ...
local L = ns.L

----------------------------------------------------------------------
-- Dungeon entries of the last hour.
--
-- Since the hotfixes of 20 November 2026, WoW Forever lets a player
-- reset and enter each dungeon at most 5 times per hour. A new entry
-- is a dungeon entered after it was reset, after its copy emptied for
-- 30 minutes, or for the first time. Kept for the whole account, as
-- Blizzard has not said whether the limit is per character.
----------------------------------------------------------------------

ns.INSTANCE_LIMIT = 5
local HOUR = 3600
local EMPTY_RESET = 30 * 60

local current -- dungeon the player is in

local function Book()
    return ns.db.instances
end

local function Prune()
    local now = time()
    local entries = Book().entries
    for i = #entries, 1, -1 do
        if now - entries[i].t >= HOUR then
            table.remove(entries, i)
        end
    end
end

-- Entries of the last hour, all dungeons or one.
function ns.InstanceEntries(name)
    Prune()
    local count, oldest = 0, nil
    for _, e in ipairs(Book().entries) do
        if not name or e.name == name then
            count = count + 1
            oldest = oldest and math.min(oldest, e.t) or e.t
        end
    end
    -- Seconds until the oldest entry leaves the hour.
    local wait = oldest and math.max(0, oldest + HOUR - time()) or 0
    return count, wait
end

-- Each dungeon entered this hour, the most used first.
function ns.InstanceSummary()
    Prune()
    local seen, list = {}, {}
    for _, e in ipairs(Book().entries) do
        if not seen[e.name] then
            seen[e.name] = true
            local count, wait = ns.InstanceEntries(e.name)
            list[#list + 1] = { name = e.name, count = count, wait = wait }
        end
    end
    table.sort(list, function(a, b) return a.count > b.count end)
    return list
end

function ns.CurrentInstance()
    return current
end

local function Enter(name)
    local book = Book()
    local copy = book.active[name]
    local now = time()
    if copy and (not copy.left or now - copy.left < EMPTY_RESET) then
        copy.left = nil
        return
    end
    book.active[name] = {}
    table.insert(book.entries, { t = now, name = name })
    local count, wait = ns.InstanceEntries(name)
    local text = string.format(L["INSTANCE_ENTERED"], name, count, ns.INSTANCE_LIMIT)
    if count >= ns.INSTANCE_LIMIT then
        text = text .. " " .. string.format(L["INSTANCE_FULL"], ns.Duration(wait))
    end
    ns.Print(text)
end

local function Update()
    local inInstance, kind = IsInInstance()
    local name = inInstance and kind == "party" and GetInstanceInfo and GetInstanceInfo() or nil
    if current and current ~= name then
        local copy = Book().active[current]
        if copy then
            copy.left = time()
        end
    end
    if name and name ~= current then
        Enter(name)
    end
    current = name
end

-- "Stratholme has been reset."
local RESET_PATTERN
do
    local format = INSTANCE_RESET_SUCCESS
    if type(format) == "string" then
        local escaped = format:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
        RESET_PATTERN = "^" .. escaped:gsub("%%s", "(.+)") .. "$"
    end
end

local function OnSystem(text)
    if type(text) ~= "string" or not RESET_PATTERN or (issecretvalue and issecretvalue(text)) then
        return
    end
    local name = text:match(RESET_PATTERN)
    if name then
        Book().active[name] = nil
    end
end

function ns.StartDungeons()
    local f = CreateFrame("Frame")
    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "CHAT_MSG_SYSTEM", "GROUP_LEFT" }) do
        pcall(f.RegisterEvent, f, event)
    end
    f:SetScript("OnEvent", function(_, event, arg1)
        if event == "CHAT_MSG_SYSTEM" then
            OnSystem(arg1)
        elseif event == "GROUP_LEFT" then
            -- Leaving a group puts the player in new copies of the dungeons.
            for name in pairs(Book().active) do
                if name ~= current then
                    Book().active[name] = nil
                end
            end
        else
            Update()
        end
        if ns.Refresh then
            ns.Refresh()
        end
    end)
    Update()
end
