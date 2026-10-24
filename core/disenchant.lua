EasyAH_module 'EasyAH.core.disenchant'

local T = require 'T'
local history = require 'EasyAH.core.history'

-- WotLK 3.3.5a disenchanting is driven by the *item level* (4th return of
-- GetItemInfo), not by the required level like the old 1.12 tables were.
-- Brackets/quantities follow the 3.3.5a server data (AzerothCore
-- disenchant_loot_template + item_template DisenchantID ranges) cross-checked
-- with Wowhead (WotLK) disenchanting statistics. Values are estimates.

local UNCOMMON, RARE, EPIC = 2, 3, 4

local ARMOR = T.set(
	'INVTYPE_HEAD',
	'INVTYPE_NECK',
	'INVTYPE_SHOULDER',
	'INVTYPE_BODY',
	'INVTYPE_CHEST',
	'INVTYPE_ROBE',
	'INVTYPE_WAIST',
	'INVTYPE_LEGS',
	'INVTYPE_FEET',
	'INVTYPE_WRIST',
	'INVTYPE_HAND',
	'INVTYPE_FINGER',
	'INVTYPE_TRINKET',
	'INVTYPE_CLOAK',
	'INVTYPE_HOLDABLE',
	'INVTYPE_RELIC' -- librams/idols/totems/sigils (3.3.5a)
)

local WEAPON = T.set(
	'INVTYPE_2HWEAPON',
	'INVTYPE_WEAPONMAINHAND',
	'INVTYPE_WEAPON',
	'INVTYPE_WEAPONOFFHAND',
	'INVTYPE_SHIELD',
	'INVTYPE_RANGED',
	'INVTYPE_RANGEDRIGHT',
	'INVTYPE_THROWN' -- 3.3.5a
)

-- Items that are known not to be disenchantable although their slot/quality
-- would suggest otherwise.
local NOT_DISENCHANTABLE = T.set(
	20406, 20407, 20408, -- Twilight Cultist set
	11287, 11288, 11289, 11290 -- enchanter made wands
)

-- Uncommon items: max item level of the bracket, dust (id, min, max),
-- essence (id, min, max), shard id (always 1),
-- percentages {dust, essence, shard} for armor and for weapons.
local UNCOMMON_TABLE = {
	{15, 10940, 1, 2, 10938, 1, 2, nil, {80, 20, 0}, {20, 80, 0}}, -- Strange Dust / Lesser Magic Essence
	{20, 10940, 2, 3, 10939, 1, 2, 10978, {75, 20, 5}, {20, 75, 5}}, -- Greater Magic Essence / Small Glimmering Shard
	{25, 10940, 4, 6, 10998, 1, 2, 10978, {75, 15, 10}, {15, 75, 10}}, -- Lesser Astral Essence
	{30, 11083, 1, 2, 11082, 1, 2, 11084, {75, 20, 5}, {20, 75, 5}}, -- Soul Dust / Greater Astral / Large Glimmering
	{35, 11083, 2, 5, 11134, 1, 2, 11138, {75, 20, 5}, {20, 75, 5}}, -- Lesser Mystic / Small Glowing
	{40, 11137, 1, 2, 11135, 1, 2, 11139, {75, 20, 5}, {20, 75, 5}}, -- Vision Dust / Greater Mystic / Large Glowing
	{45, 11137, 2, 5, 11174, 1, 2, 11177, {75, 20, 5}, {20, 75, 5}}, -- Lesser Nether / Small Radiant
	{50, 11176, 1, 2, 11175, 1, 2, 11178, {75, 20, 5}, {20, 75, 5}}, -- Dream Dust / Greater Nether / Large Radiant
	{55, 11176, 2, 5, 16202, 1, 2, 14343, {75, 20, 5}, {22, 75, 3}}, -- Lesser Eternal / Small Brilliant
	{60, 16204, 1, 2, 16203, 1, 2, 14344, {75, 20, 5}, {22, 75, 3}}, -- Illusion Dust / Greater Eternal / Large Brilliant
	{65, 16204, 2, 5, 16203, 2, 3, 14344, {75, 20, 5}, {22, 75, 3}},
	{80, 22445, 1, 3, 22447, 1, 3, 22448, {75, 22, 3}, {22, 75, 3}}, -- Arcane Dust / Lesser Planar / Small Prismatic
	{99, 22445, 2, 3, 22447, 2, 3, 22448, {75, 22, 3}, {22, 75, 3}},
	{120, 22445, 2, 5, 22446, 1, 2, 22449, {75, 22, 3}, {22, 75, 3}}, -- Greater Planar / Large Prismatic
	{151, 34054, 1, 3, 34056, 1, 2, 34053, {75, 22, 3}, {22, 75, 3}}, -- Infinite Dust / Lesser Cosmic / Small Dream Shard
	{math.huge, 34054, 4, 7, 34055, 1, 2, 34052, {75, 22, 3}, {22, 75, 3}}, -- Greater Cosmic / Dream Shard
}

-- Rare items: max item level, shard id, optional crystal id (0.5% chance).
local RARE_TABLE = {
	{25, 10978}, -- Small Glimmering Shard
	{30, 11084}, -- Large Glimmering Shard
	{35, 11138}, -- Small Glowing Shard
	{40, 11139}, -- Large Glowing Shard
	{45, 11177}, -- Small Radiant Shard
	{50, 11178}, -- Large Radiant Shard
	{55, 14343}, -- Small Brilliant Shard
	{70, 14344, 20725}, -- Large Brilliant Shard / Nexus Crystal
	{99, 22448, 20725}, -- Small Prismatic Shard / Nexus Crystal
	{120, 22449, 22450}, -- Large Prismatic Shard / Void Crystal
	{165, 34053, 34057}, -- Small Dream Shard / Abyss Crystal
	{math.huge, 34052, 34057}, -- Dream Shard / Abyss Crystal
}

-- Epic items: max item level, item id, min, max.
local EPIC_TABLE = {
	{40, 11139, 2, 4}, -- Large Glowing Shard
	{45, 11177, 2, 4}, -- Small Radiant Shard
	{50, 11178, 2, 4}, -- Large Radiant Shard
	{55, 14343, 2, 4}, -- Small Brilliant Shard
	{60, 20725, 1, 1}, -- Nexus Crystal
	{94, 20725, 1, 2},
	{199, 22450, 1, 2}, -- Void Crystal
	{math.huge, 34057, 1, 1}, -- Abyss Crystal
}

local function bracket(tbl, level)
	for _, row in ipairs(tbl) do
		if level <= row[1] then
			return row
		end
	end
end

local function event(item_id, min_quantity, max_quantity, probability)
	return T.temp-T.map('item_id', item_id, 'min_quantity', min_quantity, 'max_quantity', max_quantity, 'probability', probability)
end

-- The real item level is taken from the client item cache when possible so
-- that callers passing the required level (old 1.12 semantics) still get the
-- right bracket.
local function effective_level(level, item_id)
	if item_id then
		local _, _, _, item_level = GetItemInfo(item_id)
		if item_level and item_level > 0 then
			return item_level
		end
	end
	return level
end

function M.value(slot, quality, level, item_id)
    local expectation
    for _, event in pairs(distribution(slot, quality, level, item_id)) do
        local value = history.value(event.item_id .. ':' .. 0)
		if not value then
            return
        end
		local market_value = history.market_value(event.item_id .. ':' .. 0)
		if market_value then
			value=min(value,market_value)
		end
		expectation = (expectation or 0) + event.probability * (event.min_quantity + event.max_quantity) / 2 * value
    end
    return expectation
end

function M.distribution(slot, quality, level, item_id)
	level = effective_level(level, item_id)
    if not ARMOR[slot] and not WEAPON[slot] or not level or level == 0 then
        return T.acquire()
	elseif item_id and NOT_DISENCHANTABLE[item_id] then
		return T.acquire()
    end

    if quality == UNCOMMON then
		local row = bracket(UNCOMMON_TABLE, level)
		local pct = WEAPON[slot] and row[10] or row[9]
		local events = T.temp-T.acquire()
		if pct[1] > 0 then
			tinsert(events, event(row[2], row[3], row[4], pct[1] / 100))
		end
		if pct[2] > 0 then
			tinsert(events, event(row[5], row[6], row[7], pct[2] / 100))
		end
		if row[8] and pct[3] > 0 then
			tinsert(events, event(row[8], 1, 1, pct[3] / 100))
		end
		return events
    elseif quality == RARE then
		local row = bracket(RARE_TABLE, level)
		if row[3] then
			return T.temp-T.list(event(row[2], 1, 1, .995), event(row[3], 1, 1, .005))
		end
		return T.temp-T.list(event(row[2], 1, 1, 1))
    elseif quality == EPIC then
		local row = bracket(EPIC_TABLE, level)
		return T.temp-T.list(event(row[2], row[3], row[4], 1))
    end
    return T.acquire()
end
