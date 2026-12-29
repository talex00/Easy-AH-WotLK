EasyAH_module 'EasyAH.util.info'

local T = require 'T'
local EasyAH = require 'EasyAH'

CreateFrame('GameTooltip', 'EasyAHTooltip', nil, 'GameTooltipTemplate')
EasyAHTooltip:SetScript('OnTooltipAddMoney', function(self, money)
	self.money = money
end)

do
	local inventory_index_map = {
		INVTYPE_AMMO = {0},
		INVTYPE_HEAD = {1},
		INVTYPE_NECK = {2},
		INVTYPE_SHOULDER = {3},
		INVTYPE_BODY = {4},
		INVTYPE_CHEST = {5},
		INVTYPE_ROBE = {5},
		INVTYPE_WAIST = {6},
		INVTYPE_LEGS = {7},
		INVTYPE_FEET = {8},
		INVTYPE_WRIST = {9},
		INVTYPE_HAND = {10},
		INVTYPE_FINGER = {11, 12},
		INVTYPE_TRINKET = {13, 14},
		INVTYPE_CLOAK = {15},
		INVTYPE_2HWEAPON = {16, 17},
		INVTYPE_WEAPONMAINHAND = {16, 17},
		INVTYPE_WEAPON = {16, 17},
		INVTYPE_WEAPONOFFHAND = {16, 17},
		INVTYPE_HOLDABLE = {16, 17},
		INVTYPE_SHIELD = {16, 17},
		INVTYPE_RANGED = {18},
		INVTYPE_RANGEDRIGHT = {18},
		INVTYPE_THROWN = {18},
		INVTYPE_RELIC = {18},
		INVTYPE_TABARD = {19},
	}
	function M.inventory_index(slot)
	    return unpack(inventory_index_map[slot] or T.temp-T.acquire())
	end
end

function M.container_item(bag, slot)
	local link = GetContainerItemLink(bag, slot)
    if link then
        local item_id, suffix_id, unique_id, enchant_id = parse_link(link)
        local item_info = T.temp-item(item_id, suffix_id, unique_id, enchant_id)
        if not item_info then return end

        local texture, count, locked, quality, readable, lootable = GetContainerItemInfo(bag, slot) -- quality not working?
        local tooltip, tooltip_money = tooltip('bag', bag, slot)
        local max_charges = max_item_charges(item_id)
        local charges = max_charges and item_charges(tooltip)
        local aux_quantity = charges or count
        return T.map(
            'item_id', item_id,
            'suffix_id', suffix_id,
            'unique_id', unique_id,
            'enchant_id', enchant_id,

            'link', link,
            'itemstring', item_info.itemstring,
            'item_key', item_id .. ':' .. suffix_id,

            'name', item_info.name,
            'texture', texture,
            'level', item_info.level,
            'item_level', item_info.item_level,
            'type', item_info.class,
            'subtype', item_info.subclass,
            'slot', item_info.slot,
            'quality', item_info.quality,
            'max_stack', item_info.max_stack,

            'count', count,
            'locked', locked,
            'readable', readable,
            'lootable', lootable,

            'tooltip', tooltip,
    	    'tooltip_money', tooltip_money,
            'max_charges', max_charges,
            'charges', charges,
            'aux_quantity', aux_quantity
        )
    end
end

-- 3.3.5a: name, texture, count, quality, canUse, price, pricePerUnit, stackCount, totalCount
function M.auction_sell_item()
	local name, texture, count, quality, usable, vendor_price, unit_vendor_price, max_stack, total_count = GetAuctionSellItemInfo()
	if name then
        return T.map(
			'name', name,
			'texture', texture,
            'quality', quality,
			'count', count,
			'usable', usable,
            'vendor_price', vendor_price, -- for charge items this is the price for full charges
            'unit_vendor_price', unit_vendor_price,
            'max_stack', max_stack,
            'total_count', total_count
		)
	end
end

-- Preserve the native return positions, including nil bidder/owner fields.
function M.capture_auction(index)
    local row = {GetAuctionItemInfo('list', index)}
    row.link = GetAuctionItemLink('list', index)
    row.duration = GetAuctionItemTimeLeft('list', index)
    -- Remaining charges are auction-specific, unlike a generic item link.
    local id = row.link and tonumber(strmatch(row.link, 'item:(%d+)'))
    if id and max_item_charges(id) then
        row.tooltip, row.money = tooltip('auction', 'list', index)
    end
    return row
end

local function auction_fields(index, query_type, row)
    if row then return unpack(row, 1, 13) end
    return GetAuctionItemInfo(query_type, index)
end

function M.auction(index, query_type, row)
    query_type = query_type or 'list'

    local link
    if row then link = row.link else link = GetAuctionItemLink(query_type, index) end
	if link then
        local item_id, suffix_id, unique_id, enchant_id = parse_link(link)
        local item_info = T.temp-item(item_id, suffix_id, unique_id, enchant_id)
        if not item_info then return end

        local name, texture, count, quality, usable, level, start_price, min_increment, buyout_price, high_bid, high_bidder, owner, sale_status = auction_fields(index, query_type, row)

        local duration
        if row then duration = row.duration else duration = GetAuctionItemTimeLeft(query_type, index) end
    	-- 3.3.5a: for sold own auctions this is the number of seconds until the
    	-- money is delivered, keep the time left bucket stable instead
    	local delivery_time
    	if sale_status == 1 then
    		delivery_time, duration = duration, 0
    	end
        local lines, tooltip_money
        if not row then lines, tooltip_money = tooltip('auction', query_type, index)
        elseif row.tooltip then lines, tooltip_money = row.tooltip, row.money
        else lines, tooltip_money = tooltip('link', link) end
        local tooltip = lines
        local max_charges = max_item_charges(item_id)
        local charges = max_charges and item_charges(tooltip)
        local aux_quantity = charges or count
        if not count or count < 1 or not high_bid or not start_price or not buyout_price or not min_increment then return end
        local blizzard_bid = high_bid > 0 and high_bid or start_price
        local bid_price = high_bid > 0 and (high_bid + min_increment) or start_price
        if buyout_price > 0 then bid_price = min(bid_price, buyout_price) end

        return T.map(
            'item_id', item_id,
            'suffix_id', suffix_id,
            'unique_id', unique_id,
            'enchant_id', enchant_id,

            'link', link,
            'itemstring', item_info.itemstring,
            'item_key', item_id .. ':' .. suffix_id,
            'search_signature', EasyAH.join(T.temp-T.list(item_id, suffix_id, enchant_id, start_price, buyout_price, bid_price, aux_quantity, duration, query_type == 'owner' and high_bidder or (high_bidder and 1 or 0), EasyAH.account_data.ignore_owner and (is_player(owner) and 0 or 1) or (owner or '?')), ':'),
            'sniping_signature', EasyAH.join(T.temp-T.list(item_id, suffix_id, enchant_id, start_price, buyout_price, aux_quantity, EasyAH.account_data.ignore_owner and (is_player(owner) and 0 or 1) or (owner or '?')), ':'),

            'name', name,
            'texture', texture,
            'level', item_info.level,
            'item_level', item_info.item_level,
            'type', item_info.class,
            'subtype', item_info.subclass,
            'slot', item_info.slot,
            'quality', quality,
            'max_stack', item_info.max_stack,

            'count', count,
            'start_price', start_price,
            'high_bid', high_bid,
            'min_increment', min_increment,
            'blizzard_bid', blizzard_bid,
            'bid_price', bid_price,
            'buyout_price', buyout_price,
            'unit_blizzard_bid', blizzard_bid / aux_quantity,
            'unit_bid_price', bid_price / aux_quantity,
            'unit_buyout_price', buyout_price / aux_quantity,
            'high_bidder', high_bidder,
            'owner', owner,
            'sale_status', sale_status,
            'delivery_time', delivery_time,
            'duration', duration,
            'usable', usable,

            'tooltip', tooltip,
    	    'tooltip_money', tooltip_money,
            'max_charges', max_charges,
            'charges', charges,
            'aux_quantity', aux_quantity
        )
    end
end

function M.bid_update(auction_record)
    auction_record.high_bid = auction_record.bid_price
    auction_record.blizzard_bid = auction_record.bid_price
    auction_record.min_increment = max(1, floor(auction_record.bid_price / 100) * 5)
    auction_record.bid_price = auction_record.bid_price + auction_record.min_increment
    auction_record.unit_blizzard_bid = auction_record.blizzard_bid / auction_record.aux_quantity
    auction_record.unit_bid_price = auction_record.bid_price / auction_record.aux_quantity
    auction_record.high_bidder = 1
    auction_record.search_signature = EasyAH.join(T.temp-T.list(auction_record.item_id, auction_record.suffix_id, auction_record.enchant_id, auction_record.start_price, auction_record.buyout_price, auction_record.bid_price, auction_record.aux_quantity, auction_record.duration, 1, EasyAH.account_data.ignore_owner and (is_player(auction_record.owner) and 0 or 1) or (auction_record.owner or '?')), ':')
end

function M.set_tooltip(itemstring, owner, anchor)
    GameTooltip:SetOwner(owner, anchor)
    GameTooltip:SetHyperlink(itemstring)
end

function M.set_shopping_tooltip(slot)
    local index1, index2 = inventory_index(slot)
    local tooltips = T.temp-T.acquire()
    if index1 then
        local tooltip = tooltip('inventory', 'player', index1)
        if getn(tooltip) > 0 then
            tinsert(tooltips, tooltip)
        end
    end
    if index2 then
        local tooltip = tooltip('inventory', 'player', index2)
        if getn(tooltip) > 0 then
            tinsert(tooltips, tooltip)
        end
    end

    if tooltips[1] then
        tinsert(tooltips[1], 1, T.temp-T.map('left_text', 'Currently Equipped', 'left_color', T.temp-T.list(.5, .5, .5)))
        ShoppingTooltip1:SetOwner(GameTooltip, 'ANCHOR_NONE')
        ShoppingTooltip1:SetPoint('TOPLEFT', GameTooltip, 'TOPRIGHT', 0, -10)
        load_tooltip(ShoppingTooltip1, tooltips[1])
    end

    if tooltips[2] then
        tinsert(tooltips[2], 1, T.temp-T.map('left_text', 'Currently Equipped', 'left_color', T.temp-T.list(.5, .5, .5)))
        ShoppingTooltip2:SetOwner(ShoppingTooltip1, 'ANCHOR_NONE')
        ShoppingTooltip2:SetPoint('TOPLEFT', ShoppingTooltip1, 'TOPRIGHT')
        load_tooltip(ShoppingTooltip2, tooltips[2])
    end
end

function M.tooltip_match(entry, tooltip)
    return EasyAH.any(tooltip, function(line)
        local left_match = line.left_text and strupper(line.left_text) == strupper(entry)
        local right_match = line.right_text and strupper(line.right_text) == strupper(entry)
        return left_match or right_match
    end)
end

function M.tooltip_find(pattern, tooltip)
    local count = 0
    for _, line in pairs(tooltip) do
        if line.left_text and strfind(line.left_text, pattern) then
            count = count + 1
        end
        if line.right_text and strfind(line.right_text, pattern) then
            count = count + 1
        end
    end
    return count
end

function M.load_tooltip(frame, tooltip)
    frame:ClearLines()
    for _, line in ipairs(tooltip) do
        if line.right_text then
            frame:AddDoubleLine(line.left_text, line.right_text, line.left_color[1], line.left_color[2], line.left_color[3], line.right_color[1], line.right_color[2], line.right_color[3])
        else
            frame:AddLine(line.left_text, line.left_color[1], line.left_color[2], line.left_color[3], true)
        end
    end
    for i = 1, getn(tooltip) do -- TODO why is this needed?
	    _G[frame:GetName() .. 'TextLeft' .. i]:SetJustifyH('LEFT')
	    _G[frame:GetName() .. 'TextRight' .. i]:SetJustifyH('LEFT')
    end
    frame:Show()
end

function M.display_name(item_id, no_brackets, no_color)
	local item_info = item(item_id)
    if item_info then
        local name = item_info.name
        if not no_brackets then
            name = '[' .. name .. ']'
        end
        if not no_color then
            name = EasyAH.select(4, GetItemQualityColor(item_info.quality)) .. name .. FONT_COLOR_CODE_CLOSE
        end
        return name
    end
end

function M.auctionable(tooltip, quality, strict)
    local durability, max_durability = durability(tooltip)
    return (not quality or quality < 6)
            and not tooltip_match(ITEM_BIND_ON_PICKUP, tooltip)
            and not tooltip_match(ITEM_BIND_QUEST, tooltip)
            and not tooltip_match(ITEM_SOULBOUND, tooltip)
            -- account bound items (heirlooms) exist since 3.0
            and not (ITEM_BIND_TO_ACCOUNT and tooltip_match(ITEM_BIND_TO_ACCOUNT, tooltip))
            and not (ITEM_ACCOUNTBOUND and tooltip_match(ITEM_ACCOUNTBOUND, tooltip))
            and (not tooltip_match(ITEM_CONJURED, tooltip) or tooltip_find(ITEM_MIN_LEVEL, tooltip) > 1)
            and not (strict and durability and durability < max_durability)
end

function M.tooltip(setter, arg1, arg2)
    EasyAHTooltip:SetOwner(UIParent, 'ANCHOR_NONE')
    EasyAHTooltip.money = 0
    if setter == 'auction' then
	    EasyAHTooltip:SetAuctionItem(arg1, arg2)
    elseif setter == 'bag' then
	    EasyAHTooltip:SetBagItem(arg1, arg2)
    elseif setter == 'inventory' then
	    EasyAHTooltip:SetInventoryItem(arg1, arg2)
    elseif setter == 'link' then
	    EasyAHTooltip:SetHyperlink(arg1)
    end
    local tooltip = T.acquire()
    for i = 1, EasyAHTooltip:NumLines() do
        tinsert(tooltip, T.map(
            'left_text', _G['EasyAHTooltipTextLeft' .. i]:GetText(),
            'left_color', T.list(_G['EasyAHTooltipTextLeft' .. i]:GetTextColor()),
            'right_text', _G['EasyAHTooltipTextRight' .. i]:IsVisible() and _G['EasyAHTooltipTextRight' .. i]:GetText(),
            'right_color', T.list(_G['EasyAHTooltipTextRight' .. i]:GetTextColor())
        ))
    end
    return tooltip, EasyAHTooltip.money
end

do
	-- 3.3.5a: ITEM_SPELL_CHARGES = "%d |4Charge:Charges;" (plural forms,
	-- ruRU has three of them); ITEM_SPELL_CHARGES_P1 no longer exists.
	local patterns = {}
	local template = ITEM_SPELL_CHARGES or ITEM_SPELL_CHARGES_P1 or '%d Charges'
	local prefix, forms, suffix = strmatch(template, '^(.-)|4([^;]*);(.*)$')
	local variants = {}
	if forms then
		for form in string.gmatch(forms, '[^:]+') do tinsert(variants, prefix .. form .. suffix) end
	else
		tinsert(variants, template)
		if ITEM_SPELL_CHARGES_P1 and ITEM_SPELL_CHARGES_P1 ~= template then tinsert(variants, ITEM_SPELL_CHARGES_P1) end
	end
	for _, variant in ipairs(variants) do
		variant = gsub(variant, '%%%d?%$?d', '\001')
		variant = gsub(variant, '([%^%$%(%)%%%.%[%]%*%+%-%?])', '%%%1')
		variant = gsub(variant, '\001', '(%%d+)')
		tinsert(patterns, '^' .. variant .. '$')
	end
	local function match(text)
		if not text then return end
		for _, pattern in ipairs(patterns) do
			local charges = strmatch(text, pattern)
			if charges then return tonumber(charges) end
		end
	end
	-- returns nil when the tooltip has no charges line (the original returned 1,
	-- which made the "or max_charges" fallbacks dead code)
	function M.item_charges(tooltip)
		for _, line in pairs(tooltip) do
	        local charges = match(line.left_text) or match(line.right_text)
			if charges then
				return max(1, charges) -- TODO kronos bug? should never be 0
			end
	    end
	end
end

do
	local data = {
		-- wizard oil
		[20744] = 5,
		[20746] = 5,
		[20750] = 5,
		[20749] = 5,

		-- mana oil
		[20745] = 5,
		[20747] = 5,
		[20748] = 5,

		-- discombobulator
		[4388] = 5,

		-- recombobulator
		[4381] = 10,
		[18637] = 10,

        -- deflector
        [4376] = 5,
        [4386] = 5,

        -- TBC oils (verified against WotLK item data)
        [22521] = 5, -- superior mana oil
        [22522] = 5, -- superior wizard oil

		-- ... TODO
	}
	function M.max_item_charges(item_id)
	    return data[item_id]
	end
end

do
	local pattern = '^' .. gsub(gsub(DURABILITY_TEMPLATE, '%%d', '(%%d+)'), '%%%d+%$d', '(%%d+)') .. '$'
	function M.durability(tooltip)
	    for _, line in pairs(tooltip) do
	        local _, _, left_durability_string, left_max_durability_string = strfind(line.left_text or '', pattern)
	        local _, _, right_durability_string, right_max_durability_string = strfind(line.right_text or '', pattern)
	        local durability = tonumber(left_durability_string) or tonumber(right_durability_string)
	        local max_durability = tonumber(left_max_durability_string) or tonumber(right_max_durability_string)
	        if durability then
	            return durability, max_durability
	        end
	    end
	end
end

function M.item_key(link)
    local item_id, suffix_id = parse_link(link)
    return item_id .. ':' .. suffix_id
end

-- 3.3.5a item strings: item:id:enchant:gem1:gem2:gem3:gem4:suffix:unique:linklevel
-- (the random suffix id can be negative). Returns
-- item_id, suffix_id, unique_id, enchant_id, name, gem1, gem2, gem3, gem4
function M.parse_link(link)
    if not link then
        return 0, 0, 0, 0, nil
    end
    if type(link) == 'number' then
        return link, 0, 0, 0, nil
    end
    local item_string = strmatch(link, 'item:([%-%d:]+)')
    if item_string then
        local item_id, enchant_id, gem1, gem2, gem3, gem4, suffix_id, unique_id = strsplit(':', item_string)
        local name = strmatch(link, '|h%[(.-)%]|h')
        return tonumber(item_id) or 0, tonumber(suffix_id) or 0, tonumber(unique_id) or 0, tonumber(enchant_id) or 0, name,
            tonumber(gem1) or 0, tonumber(gem2) or 0, tonumber(gem3) or 0, tonumber(gem4) or 0
    end
    local item_id = strmatch(link, '^(%d+)$')
    return tonumber(item_id) or 0, 0, 0, 0, nil
end

function M.itemstring(item_id, suffix_id, unique_id, enchant_id)
    return 'item:' .. (item_id or 0) .. ':' .. (enchant_id or 0) .. ':0:0:0:0:' .. (suffix_id or 0) .. ':' .. (unique_id or 0)
end

-- 3.3.5a GetItemInfo: name, link, quality, iLevel, reqLevel, class, subclass,
-- maxStack, equipSlot, texture, vendorPrice
-- `level` keeps its 1.12 meaning (required level, used by the level filters),
-- `item_level` is new (used e.g. for disenchanting).
function M.item(item_id, suffix_id)
    local name, link, quality, item_level, level, class, subclass, max_stack, slot, texture, vendor_price = GetItemInfo(itemstring(item_id, suffix_id))
    return name and T.map(
        'item_id', item_id,
        'name', name,
        'link', link,
        'itemstring', strmatch(link or '', '(item:[%-%d:]+)') or itemstring(item_id, suffix_id),
        'quality', quality,
        'level', level,
        'item_level', item_level,
        'class', class,
        'subclass', subclass,
        'slot', slot,
        'max_stack', max_stack,
        'texture', texture,
        'vendor_price', vendor_price
    ) or item_info(item_id)
end

function M.item_class_index(item_class)
    for i, class in pairs(T.temp-T.list(GetAuctionItemClasses())) do
        if strupper(class) == strupper(item_class) then
            return i, class
        end
    end
end

function M.item_subclass_index(class_index, item_subclass)
    for i, subclass in pairs(T.temp-T.list(GetAuctionItemSubClasses(class_index))) do
        if strupper(subclass) == strupper(item_subclass) then
            return i, subclass
        end
    end
end

do
	-- 3.3.5a: GetAuctionInvTypes returns pairs (token, display flag), the
	-- query index of a slot is (i + 1) / 2
	local function find(slot_name, ...)
		for i = 1, select('#', ...), 2 do
			local slot = select(i, ...)
			if type(slot) == 'string' and (strupper(slot) == strupper(slot_name) or strupper(_G[slot] or slot) == strupper(slot_name)) then
				return (i + 1) / 2, _G[slot]
			end
		end
	end
	function M.item_slot_index(class_index, subclass_index, slot_name)
		return find(slot_name, GetAuctionInvTypes(class_index, subclass_index))
	end
	-- list of the localized slot names for a class/subclass
	function M.item_slots(class_index, subclass_index)
		local slots = T.acquire()
		local function collect(...)
			for i = 1, select('#', ...), 2 do
				local slot = select(i, ...)
				if type(slot) == 'string' then tinsert(slots, _G[slot] or slot) end
			end
		end
		collect(GetAuctionInvTypes(class_index, subclass_index))
		return slots
	end
end

function M.item_quality_index(item_quality)
    for i = 0, 4 do
        local quality = _G['ITEM_QUALITY' .. i .. '_DESC']
        if strupper(item_quality) == strupper(quality) then
            return i, quality
        end
    end
end

function M.inventory()
	local bag, slot = 0, 0
	return function()
		if not GetBagName(bag) or slot >= GetContainerNumSlots(bag) then
			repeat bag = bag + 1 until GetBagName(bag) or bag > 4
			slot = 1
		else
			slot = slot + 1
		end
		if bag <= 4 then return T.list(bag, slot), bag_type(bag) end
	end
end

function M.bag_type(bag)
	if bag == 0 then return 1 end
	-- 3.3.5a: the bag family is returned directly (0 = general purpose bag),
	-- this doesn't depend on the item cache or on localized subclass names
	local _, family = GetContainerNumFreeSlots(bag)
	if family == 0 then return 1 end
	local link = GetInventoryItemLink('player', ContainerIDToInventoryID(bag))
	if link then
		local item_id = parse_link(link)
		local item_info = item(item_id)
		return item_info and item_subclass_index(3, item_info.subclass)
	end
end
