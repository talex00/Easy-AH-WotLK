EasyAH_module 'EasyAH'

-- 3.3.5a passes the addon (folder) name to every file of the addon
local addon_name = ... or 'EasyAH'

local T = require 'T'
local post = require 'EasyAH.tabs.post'

function M.print(...)
	local parts = T.temp-T.acquire()
	for i = 1, select('#', ...) do
		parts[i] = tostring((select(i, ...)))
	end
	DEFAULT_CHAT_FRAME:AddMessage(LIGHTYELLOW_FONT_COLOR_CODE .. '<EasyAH> ' .. table.concat(parts, ' '))
end

local bids_loaded
function M.bids_loaded() return bids_loaded end

local current_owner_page
function M.current_owner_page() return current_owner_page end

local event_frame = CreateFrame'Frame'
for event in pairs(T.temp-T.set('ADDON_LOADED', 'PLAYER_LOGIN', 'AUCTION_HOUSE_SHOW', 'AUCTION_HOUSE_CLOSED', 'AUCTION_BIDDER_LIST_UPDATE', 'AUCTION_OWNED_LIST_UPDATE')) do
	event_frame:RegisterEvent(event)
end

local set_handler = {}
M.handle = setmetatable({}, {__metatable=false, __newindex=function(_, k, v) set_handler[k](v) end})

do
	local handlers, handlers2 = {}, {}
	function set_handler.LOAD(f)
		tinsert(handlers, f)
	end
	function set_handler.LOAD2(f)
		tinsert(handlers2, f)
	end
	-- 3.3.5a: VARIABLES_LOADED is no longer tied to the addon saved variables
	-- (it can fire after PLAYER_LOGIN), the saved variables of an addon are
	-- available on its own ADDON_LOADED. PLAYER_LOGIN is only a fallback.
	local loaded
	local function load()
		if loaded then return end
		loaded = true
		for _, f in ipairs(handlers) do
			local ok, err = pcall(f)
			if not ok and DEFAULT_CHAT_FRAME then
				DEFAULT_CHAT_FRAME:AddMessage('|cffff2020<EasyAH LOAD error> ' .. tostring(err) .. '|r')
			end
		end
	end
	event_frame:SetScript('OnEvent', function(self, event, arg1)
		if event == 'ADDON_LOADED' then
			if arg1 == 'Blizzard_AuctionUI' then
                auction_ui_loaded()
			elseif arg1 == addon_name then
				load()
			end
		elseif event == 'PLAYER_LOGIN' then
			load()
			for _, f in ipairs(handlers2) do
				local ok, err = pcall(f)
				if not ok and DEFAULT_CHAT_FRAME then
					DEFAULT_CHAT_FRAME:AddMessage('|cffff2020<EasyAH LOAD2 error> ' .. tostring(err) .. '|r')
				end
			end
			-- another addon may have loaded the Blizzard auction UI before EasyAH
			if IsAddOnLoaded('Blizzard_AuctionUI') then auction_ui_loaded() end
			print('loaded - /eah')
		else
			_M[event]()
		end
	end)
end

function handle.LOAD()
    _G.EasyAH = _G.EasyAH or {}
    local data = _G.EasyAH
    assign(data, {
        account = {},
        realm = {},
        faction = {},
        character = {},
    })
    M.account_data = assign(data.account, {
        scale = 1,
        ignore_owner = true,
        crafting_cost = true,
        post_bid = false,
        post_duration = post.DURATION_24,
		post_stack = true,
        undercut = 1,
        undercut_mode = 'fixed',
        round_prices = false,
        remember_prices = false,
        min_profit_margin = 5,
        auto_budget = 10000,
        auto_max_lot = 1000,
        auto_reserve = 10000,
        auto_max_quantity = 20,
        market_ttl = 300,
        autoprice = {},
        market_percentile = 0,
        items = {},
        item_ids = {},
        auctionable_items = {},
        merchant_buy = {},
        merchant_sell = {},
    })
    do
        local key = format('%s|%s', GetRealmName(), UnitName'player')
        data.character[key] = data.character[key] or {}
        M.character_data = assign(data.character[key], {
            tooltip = {}
        })
        -- `assign` only fills in keys that are missing and it does not recurse,
        -- so the tooltip defaults are seeded separately. Otherwise an option
        -- added in a later version would stay nil for every character whose
        -- saved variables already contain a `tooltip` table.
        assign(character_data.tooltip, {
            value = true,
            daily = false,
            disenchant_value = false,
            disenchant_distribution = false,
            merchant_sell = true,
            merchant_buy = false,
            merchant_stack = true,
            merchant_unknown = false,
        })
    end
    do
        local key = GetRealmName()
        data.realm[key] = data.realm[key] or {}
        M.realm_data = assign(data.realm[key], {
            characters = {},
            recent_searches = {},
            favorite_searches = {},
        })
    end
end

function handle.LOAD2()
    _G.EasyAH = _G.EasyAH or {}
    _G.EasyAH.faction = _G.EasyAH.faction or {}
    local data = _G.EasyAH
    local key = format('%s|%s', GetRealmName(), UnitFactionGroup'player')
    data.faction[key] = data.faction[key] or {}
    M.faction_data = assign(data.faction[key], {
        history = {},
        history_neutral = {},
        post = {},
    })
end

-- One-time migration from the old "aux" addon (if it is still installed alongside this one).
-- Overwrites freshly-seeded defaults with the old real values, without discarding new keys.
-- item caches are client specific and are rebuilt by EasyAH itself
local MIGRATION_SKIP = {items=true, item_ids=true, auctionable_items=true, cache_version=true}
local function migrate_merge(dst, src)
    for k, v in pairs(src) do
        if MIGRATION_SKIP[k] then
            -- skip
        elseif type(v) == 'table' then
            if type(dst[k]) ~= 'table' then dst[k] = {} end
            migrate_merge(dst[k], v)
        else
            dst[k] = v
        end
    end
end

function handle.LOAD2()
    if _G.aux and type(_G.aux) == 'table' and not EasyAH.account.migrated_from_aux then
        if _G.aux.account then migrate_merge(EasyAH.account, _G.aux.account) end
        if _G.aux.realm then migrate_merge(EasyAH.realm, _G.aux.realm) end
        if _G.aux.faction then migrate_merge(EasyAH.faction, _G.aux.faction) end
        if _G.aux.character then migrate_merge(EasyAH.character, _G.aux.character) end
        EasyAH.account.migrated_from_aux = true
        print('|cffffff00<EasyAH>|r settings, price history, and favorites migrated from the old aux addon. You can now remove the old aux-addon folder.')
    end
end

tab_info = {}
function M.tab(name)
	local tab = T.map('name', name)
	local tab_event = {
		OPEN = function(f) tab.OPEN = f end,
		CLOSE = function(f) tab.CLOSE = f end,
		USE_ITEM = function(f) tab.USE_ITEM = f end,
		CLICK_LINK = function(f) tab.CLICK_LINK = f end,
	}
	tinsert(tab_info, tab)
	return setmetatable({}, {__metatable=false, __newindex=function(_, k, v) tab_event[k](v) end})
end

do
	local index
	function M.get_tab() return tab_info[index] end
	function on_tab_click(i)
		CloseDropDownMenus()
		do (index and get_tab().CLOSE or pass)() end
		index = i
		do (index and get_tab().OPEN or pass)() end
	end
end

M.orig = setmetatable({[_G]=T.acquire()}, {__index=function(self, key) return self[_G][key] end})
-- Replaces object[name] with handler and remembers the original in orig.
-- hook(name, handler) or hook(name, object, handler).
-- NOTE (3.3.5a port): replacing Blizzard functions taints the execution path.
-- The port uses hooksecurefunc everywhere it can; this helper is only kept for
-- non-secure, addon-owned code paths.
function M.hook(...)
	local name, object, handler
	if select('#', ...) >= 3 then
		name, object, handler = ...
	else
		object, name, handler = _G, ...
	end
	assert(type(handler) == 'function', 'hook: handler expected')
	orig[object] = orig[object] or T.acquire()
	assert(not orig[object][name], '"' .. name .. '" is already hooked into.')
	orig[object][name], object[name] = object[name], handler
	return hook
end

local safety = require 'EasyAH.core.safety'
function M.bid_in_progress() return safety.busy() end
function M.cancel_in_progress() return safety.busy() end

function M.place_bid(query_type, index, amount, on_success, on_failure, auto_record)
    local function fail(reason)
        safety.log('bid', 'rejected', reason, amount)
        if on_failure then thread(on_failure, reason) else print('Bid not sent:', reason) end
        return false
    end
    if not safety.money(amount) or amount < 1 then return fail('invalid_price') end
    if GetMoney() < amount then return fail('insufficient_money') end
    if auto_record then
        local ok, reason = safety.auto_check(auto_record, amount)
        if not ok then return fail(reason) end
        local current = require('EasyAH.util.info').auction(index, query_type)
        if not current or current.search_signature ~= auto_record.search_signature then return fail('auction_changed') end
    end
    local id, reason = safety.begin('bid', ERR_AUCTION_BID_PLACED, function()
        if auto_record then safety.reserve_auto(auto_record, amount) end
        PlaceAuctionBid(query_type, index, amount)
    end, function(result, detail)
        if result == 'success' then
            do (on_success or pass)() end
        elseif on_failure then
            on_failure(detail or result)
        else
            print('Bid not confirmed:', detail or result)
        end
    end, auto_record and auto_record.name or ('auction ' .. index), amount)
    if not id then return fail(reason) end
    return true
end
function M.cancel_auction(index, on_success, on_failure)
    local id, reason = safety.begin('cancel', ERR_AUCTION_REMOVED, function() CancelAuction(index) end,
        function(result, detail)
            if result == 'success' then (on_success or pass)()
            elseif on_failure then on_failure(detail or result)
            else print('Cancel not confirmed:', detail or result) end
        end, 'auction ' .. index)
    if not id then
        if on_failure then thread(on_failure, reason) else print('Cancel not sent:', reason) end
    end
    return id
end

function handle.LOAD2()
	frame:SetScale(account_data.scale)
end

function AUCTION_HOUSE_SHOW()
    safety.open()
	-- UIParent may already have opened the Blizzard frame (e.g. when another
	-- addon re-hooked AuctionFrame_Show); close it through the panel manager.
	if AuctionFrame and AuctionFrame:IsShown() then HideUIPanel(AuctionFrame) end
	frame:Show()
	set_tab(1)
end

do
	local handlers = {}
	function set_handler.CLOSE(f)
		tinsert(handlers, f)
	end
	function AUCTION_HOUSE_CLOSED()
        safety.close()
		bids_loaded = false
		current_owner_page = nil
		for _, handler in pairs(handlers) do
			handler()
		end
		set_tab()
		frame:Hide()
	end
end

function AUCTION_BIDDER_LIST_UPDATE()
	bids_loaded = true
end

do
	local last_owner_page_requested
	-- secure post-hook instead of replacing the global (no taint)
	hooksecurefunc('GetOwnerAuctionItems', function(index)
		last_owner_page_requested = index
	end)
	function AUCTION_OWNED_LIST_UPDATE()
		current_owner_page = last_owner_page_requested or 0
	end
end

local auction_ui_hooked
function auction_ui_loaded()
	-- only once: replacing AuctionFrame_Show twice would make it call itself
	if auction_ui_hooked or not AuctionFrame then return end
	auction_ui_hooked = true
	-- In 3.3.5a UIParent opens the Blizzard auction house by calling
	-- AuctionFrame_Show() on AUCTION_HOUSE_SHOW. The original port hooked the
	-- global ShowUIPanel for this, which taints every UI panel in the game.
	-- Only the auction house specific global is replaced now; the Blizzard
	-- frame can still be opened with the "Blizzard UI" button.
	orig[_G].AuctionFrame_Show = AuctionFrame_Show
	_G.AuctionFrame_Show = function()
		-- only refresh the Blizzard frame when the user opened it on purpose
		if AuctionFrame:IsShown() then
			return orig[_G].AuctionFrame_Show()
		end
	end
	-- The Blizzard OnHide calls CloseAuctionHouse(), which would close the
	-- auction house when EasyAH hides the Blizzard frame.
	AuctionFrame:SetScript('OnHide', function()
		StaticPopup_Hide('BUYOUT_AUCTION')
		StaticPopup_Hide('CANCEL_AUCTION')
		if AuctionDressUpFrame then HideUIPanel(AuctionDressUpFrame) end
		SetAuctionsTabShowing(frame:IsShown() and true or false)
	end)
	-- XML binds the OnEvent handler directly (function="..."), so the script
	-- itself is wrapped: the hidden Blizzard auctions tab does not need to
	-- redraw on every owner list update EasyAH requests.
	local auctions_on_event = AuctionFrameAuctions:GetScript('OnEvent')
	if auctions_on_event then
		AuctionFrameAuctions:SetScript('OnEvent', function(...)
			if AuctionFrameAuctions:IsVisible() then
				return auctions_on_event(...)
			end
		end)
	end
end

function M.stop_all()
    require('EasyAH.tabs.post').stop_all()
    require('EasyAH.core.scan').abort()
    safety.cancel('Stopped by user')
    safety.disarm()
end
