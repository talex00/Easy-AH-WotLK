EasyAH_module 'EasyAH.util.info'

local T = require 'T'
local EasyAH = require 'EasyAH'
local persistence = require 'EasyAH.util.persistence'
local scan = require 'EasyAH.core.scan'

local MIN_ITEM_ID = 1
-- 3.3.5a item ids go up to ~56800 (vanilla stopped below 30000)
local MAX_ITEM_ID = 57000

local items_schema = {'tuple', '#', {name='string'}, {quality='number'}, {level='number'}, {class='string'}, {subclass='string'}, {slot='string'}, {max_stack='number'}, {texture='string'}, {item_level='number'}, {vendor_price='number'}}
local merchant_buy_schema = {'tuple', '#', {unit_price='number'}, {limited='boolean'}}

-- bump when items_schema changes; the item cache is rebuilt automatically
local CACHE_VERSION = 335

function EasyAH.handle.LOAD()
	local account = EasyAH.account_data
	if account.cache_version ~= CACHE_VERSION then
		account.items, account.item_ids, account.auctionable_items = {}, {}, {}
		account.cache_version = CACHE_VERSION
	end
	scan_wdb()

	-- 3.3.5a: GetItemInfo returns the vendor sell price, so the bag scan that
	-- the 1.12 version ran on every BAG_UPDATE at a merchant is gone. Only the
	-- merchant *buy* prices still have to be observed.
	EasyAH.event_listener('MERCHANT_SHOW', on_merchant_show)
	EasyAH.event_listener('MERCHANT_CLOSED', on_merchant_closed)
	EasyAH.event_listener('MERCHANT_UPDATE', on_merchant_update)

	EasyAH.event_listener('NEW_AUCTION_UPDATE', function()
		local data = auction_sell_item()
		if data and data.vendor_price and data.vendor_price > 0 then
			local item_id = item_id(data.name)
			if item_id then
				EasyAH.account_data.merchant_sell[item_id] = data.vendor_price / (max_item_charges(item_id) or data.count)
			end
		end
	end)
end

do
	local characters = {}
	function M.is_player(name)
		return not not characters[name]
	end
	function EasyAH.handle.LOAD()
		characters = EasyAH.realm_data.characters
		for k, v in pairs(characters) do
			if type(v) ~= 'number' or time() > v + 60 * 60 * 24 * 30 then
				characters[k] = nil
			end
		end
		characters[UnitName'player'] = time()
	end
end

do
	local incomplete_buy_data
	function on_merchant_show()
		incomplete_buy_data = not merchant_buy_scan()
	end
	function on_merchant_closed()
		incomplete_buy_data = false
	end
	function on_merchant_update()
		if incomplete_buy_data then
			incomplete_buy_data = not merchant_buy_scan()
		end
	end
end

function merchant_loaded()
	for i = 1, GetMerchantNumItems() do
		if not GetMerchantItemLink(i) then
			return false
		end
	end
	return true
end

function M.merchant_info(item_id)
	local buy_info
	if EasyAH.account_data.merchant_buy[item_id] then
		buy_info = persistence.read(merchant_buy_schema, EasyAH.account_data.merchant_buy[item_id])
	end
	return EasyAH.account_data.merchant_sell[item_id], buy_info and buy_info.unit_price, buy_info and buy_info.limited
end

-- Vendor sell price (per unit, per charge for charge items) used by the
-- tooltip, anywhere in the world.
--
-- 3.3.5a port: GetItemInfo returns the vendor price as its 11th value, so the
-- built-in vanilla price database and the ShaguTweaks database of the 1.12
-- version are no longer needed. Prices observed by EasyAH itself (auction sell
-- slot) and the item cache are only used when the item is not in the client
-- cache.
--
-- Returns the unit price plus a flag telling whether it came from a fallback.
function M.vendor_sell_price(item_id)
	if not item_id or item_id == 0 then return end

	-- Charge items (oils, gadgets) are priced for all charges by the game.
	local charges = max_item_charges(item_id) or 1

	local vendor_price = EasyAH.select(11, GetItemInfo(item_id))
	if type(vendor_price) == 'number' then
		if vendor_price > 0 then return vendor_price / charges, false end
		return 0, false -- Item cannot be sold to a merchant (vendor price is 0)
	end

	local own_price = EasyAH.account_data.merchant_sell[item_id]
	if type(own_price) == 'number' then return own_price, true end

	local cached = item_info(item_id)
	if cached and cached.vendor_price then
		return cached.vendor_price / charges, true
	end
	return 0, true
end

-- How many items we currently hold a vendor sell / buy price for.
local function table_size(t)
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	return n
end

function M.vendor_price_count()
	return table_size(EasyAH.account_data.merchant_sell), table_size(EasyAH.account_data.merchant_buy), 0
end

function M.item_info(item_id)
	local data_string = EasyAH.account_data.items[item_id]
	if data_string then
		local cached_data = persistence.read(items_schema, data_string)
		return T.map(
			'name', cached_data.name,
			'itemstring', itemstring(item_id),
			'quality', cached_data.quality,
			'level', cached_data.level,
			'item_level', cached_data.item_level,
			'vendor_price', cached_data.vendor_price,
			'class', cached_data.class,
			'subclass', cached_data.subclass,
			'slot', cached_data.slot,
			'max_stack', cached_data.max_stack,
			'texture', cached_data.texture
		)
	end
end

function M.item_id(item_name)
	if not EasyAH.account_data or not EasyAH.account_data.item_ids or not item_name then return end
	return EasyAH.account_data.item_ids[strlower(item_name)]
end

function merchant_buy_scan()
	local incomplete_data
	for i = 1, GetMerchantNumItems() do
		-- 3.3.5a: name, texture, price, quantity, numAvailable, isUsable, extendedCost
		local _, _, price, count, stock, _, extended_cost = GetMerchantItemInfo(i)
		local link = GetMerchantItemLink(i)
		-- items that cost honor/arena points/tokens are skipped: their gold
		-- price is 0 (or only a part of the cost) and would be recorded as the
		-- "vendor buy" price, which also broke crafting cost calculations
		if link and (extended_cost or not price or price <= 0 or not count or count < 1) then
			-- not a plain gold purchase
		elseif link then
			local item_id = parse_link(link)
			local new_unit_price, new_limited = price / count, stock >= 0
			if EasyAH.account_data.merchant_buy[item_id] then
				local buy_info = persistence.read(merchant_buy_schema, EasyAH.account_data.merchant_buy[item_id])

				local unit_price
				if buy_info.limited and not new_limited then
					unit_price = new_unit_price
				elseif new_limited and not buy_info.limited then
					unit_price = buy_info.unit_price
				else
					unit_price = min(buy_info.unit_price, new_unit_price)
				end

                EasyAH.account_data.merchant_buy[item_id] = persistence.write(merchant_buy_schema, T.temp-T.map(
					'unit_price', unit_price,
					'limited', buy_info.limited and new_limited
				))
			else
				EasyAH.account_data.merchant_buy[item_id] = persistence.write(merchant_buy_schema, T.temp-T.map(
					'unit_price', new_unit_price,
					'limited', new_limited
				))
			end
		else
			incomplete_data = true
		end
	end

	return not incomplete_data
end

function scan_wdb(item_id)
	item_id = item_id or MIN_ITEM_ID
    if scan.get_all_active() then
        return EasyAH.thread(EasyAH.when, EasyAH.later(.5), scan_wdb, item_id)
    end

	-- bounded work per step: at most 250 ids and 40 newly cached items
	local processed, added = 0, 0
	while processed < 250 and added < 40 and item_id <= MAX_ITEM_ID do
		local itemstring = 'item:' .. item_id
		local name, _, quality, item_level, level, class, subclass, max_stack, slot, texture, vendor_price = GetItemInfo(itemstring)
		if name and not EasyAH.account_data.item_ids[strlower(name)] then
			added = added + 1
            EasyAH.account_data.item_ids[strlower(name)] = item_id
			EasyAH.account_data.items[item_id] = persistence.write(items_schema, T.temp-T.map(
				'name', name,
				'quality', quality,
				'level', level,
				'class', class,
				'subclass', subclass,
				'slot', slot,
				'max_stack', max_stack,
				'texture', texture,
				'item_level', item_level,
				'vendor_price', vendor_price
			))
			local tooltip = tooltip('link', itemstring)
			if auctionable(tooltip, quality) then
				tinsert(EasyAH.account_data.auctionable_items, strlower(name))
			end
		end
		processed = processed + 1
		item_id = item_id + 1
	end

	if item_id <= MAX_ITEM_ID then
		EasyAH.thread(EasyAH.when, EasyAH.later(.25), scan_wdb, item_id)
	else
		sort(EasyAH.account_data.auctionable_items, function(a, b) return strlen(a) < strlen(b) or (strlen(a) == strlen(b) and a < b) end)
	end
end

-- Asks the server for every item that is not in the client cache yet.
-- Throttled to 10 requests per second: flooding item queries can get the
-- client disconnected on 3.3.5a servers.
function M.populate_wdb(item_id)
	item_id = item_id or MIN_ITEM_ID
	while item_id <= MAX_ITEM_ID and GetItemInfo('item:' .. item_id) do
		item_id = item_id + 1
	end
	if item_id > MAX_ITEM_ID then
		EasyAH.print('Cache populated.')
		return
	end
	if mod(item_id, 1000) < 10 then
		EasyAH.print(format('Fetching items... %d / %d', item_id, MAX_ITEM_ID))
	end
	EasyAHTooltip:SetOwner(UIParent, 'ANCHOR_NONE')
	EasyAHTooltip:SetHyperlink('item:' .. item_id)
	EasyAH.thread(EasyAH.when, EasyAH.later(.1), populate_wdb, item_id + 1)
end
function M.rebuild_cache()
    EasyAH.account_data.items = {}
    EasyAH.account_data.item_ids = {}
    EasyAH.account_data.auctionable_items = {}
    scan_wdb()
end
