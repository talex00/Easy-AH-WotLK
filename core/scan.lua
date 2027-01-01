EasyAH_module 'EasyAH.core.scan'

local T = require 'T'
local EasyAH = require 'EasyAH'
local info = require 'EasyAH.util.info'
local history = require 'EasyAH.core.history'
local safety = require 'EasyAH.core.safety'
local PAGE_SIZE = 50 -- NUM_AUCTION_ITEMS_PER_PAGE
local states = {}
local GETALL_COOLDOWN = 900
local GETALL_CHUNK = 40

function M.get_all_active()
    return states.list and states.list.params.get_all
end

-- 3.3.5a: the owner and bidder lists are not paged any more, the client gets
-- all of them in a single batch (GetNumAuctionItems can return more than 50).
-- GetAll scans also return the entire auction house in one batch.
local function page_size(s)
    if s.params.get_all then
        return EasyAH.huge
    end
    return s.params.type == 'list' and PAGE_SIZE or EasyAH.huge
end

local function cleanup(s)
    for _, id in ipairs(s.listeners) do EasyAH.kill_listener(id) end
    s.listeners = {}
end
local function finish(s, success, reason)
    if states[s.params.type] ~= s then return end
    cleanup(s)
    states[s.params.type] = nil
    EasyAH.kill_thread(s.id)
    if success and s.snapshot and not history.commit(s.snapshot) then success, reason = false, 'Incomplete market owners' end
    if success then (s.params.on_complete or pass)()
    else (s.params.on_abort or pass)(reason or 'cancelled') end
end
function M.abort(scan_id)
    local pending = {}
    for _, s in pairs(states) do if not scan_id or s.id == scan_id then tinsert(pending, s) end end
    for _, s in ipairs(pending) do finish(s, false, 'cancelled') end
end
function EasyAH.handle.CLOSE() abort() end
local function get_state()
    for _, s in pairs(states) do if s.id == EasyAH.thread_id() then return s end end
end
function M.stop()
    local s = get_state()
    if s then s.stopped = true end
end
function M.can_get_all()
    -- Relogging can reset the client flag before the server timer expires.
    local last = EasyAH.character_data.last_getall
    if last then
        local elapsed = time() - last
        if elapsed >= 0 and elapsed < GETALL_COOLDOWN then
            local left = GETALL_COOLDOWN - elapsed
            return false, format('Cooldown: %d:%02d', floor(left / 60), left % 60)
        end
    end
    local normal, bulk = CanSendAuctionQuery()
    if bulk ~= true and bulk ~= 1 then return false, 'GetAll unavailable or on cooldown' end
    if normal ~= true and normal ~= 1 then return false, 'Auction house busy' end
    return true
end

local function query(s) return s.params.queries[s.query_index] end
local function ignore_owner(s)
    if s.params.get_all then return true end
    if s.params.require_owner or safety.is_armed() then return false end
    if s.params.ignore_owner ~= nil then return s.params.ignore_owner end
    return true
end
local scan_next, submit, scan_page, accept

local function already_loaded(s)
    -- The client may not re-fire AUCTION_OWNED_LIST_UPDATE when the
    -- already-loaded owner page is re-requested (same for bidder data via
    -- AUCTION_BIDDER_LIST_UPDATE). Accept the cached page like the original
    -- scan did; otherwise revisiting the Auctions/Bids tab always aborts.
    if s.params.type == 'owner' then return EasyAH.current_owner_page() == s.page end
    if s.params.type == 'bidder' then return EasyAH.bids_loaded() end
    return false
end

scan_next = function()
    local s = get_state()
    if not s then return end
    if s.stopped then return finish(s, true) end
    s.query_index = s.query_index + 1
    local q = query(s)
    if not q then return finish(s, true) end
    do (s.params.on_start_query or pass)(s.query_index) end
    s.retries = 0
    if q.blizzard_query then
        s.page = q.blizzard_query.first_page or 0
        if s.page > (q.blizzard_query.last_page or EasyAH.huge) then return scan_next() end
        return submit()
    end
    s.page = nil
    s.batch, s.total = GetNumAuctionItems(s.params.type)
    s.batch = min(page_size(s), s.batch or 0)
    return scan_page(1)
end

scan_page = function(i)
    local s = get_state()
    if not s then return end
    if s.stopped then return finish(s, true) end
    i = i or 1
    -- Yield even when every item in a chunk is missing from the cache.
    if s.params.get_all and i > 1 and (i-1) % GETALL_CHUNK == 0 and not s.resuming then
        do (s.params.on_chunk or pass)(i-1, s.batch) end
        return EasyAH.wait(function()
            if states.list ~= s then return end
            s.resuming = true
            return scan_page(i)
        end)
    end
    s.resuming = nil
    if i > s.batch then
        do (s.params.on_page_scanned or pass)() end
        if query(s).blizzard_query and s.page and s.page < s.last_page then
            s.page = s.page + 1
            return submit()
        end
        return scan_next()
    end
    local ar = info.auction(i, s.params.type, s.captured and s.captured[i])
    if s.captured then s.captured[i] = nil end
    if not ar then
        return scan_page(i + 1)
    end
    ar.index, ar.page, ar.query_type = i, s.page, s.params.type
    ar.blizzard_query = query(s).blizzard_query
    if s.params.type == 'list' then
        history.process_auction(ar)
        if s.snapshot then history.observe(s.snapshot, ar) end
    end
    if ar.owner or ignore_owner(s) then
        local amount
        if not s.params.get_all and safety.is_armed() and ar.owner and not info.is_player(ar.owner) then
            if ar.buyout_price > 0 and (s.params.auto_buy_validator or pass)(ar) then amount = ar.buyout_price
            elseif not ar.high_bidder and (s.params.auto_bid_validator or pass)(ar) then amount = ar.bid_price end
        end
        if amount then
            local allowed, reason = safety.auto_check(ar, amount)
            if not allowed then
                safety.log('auto', 'skipped', reason .. ': ' .. ar.name, amount)
                if reason == 'budget_limit' or reason == 'gold_reserve' then safety.disarm() end
            else
                local result, failure
                EasyAH.when(function() return result ~= nil end, function()
                    if result then
                        -- Buyouts shift indexes. Never reuse an unrefreshed page.
                        return submit()
                    end
                    safety.disarm()
                    return finish(s, false, failure or 'Bid failed')
                end)
                return EasyAH.place_bid(ar.query_type, i, amount,
                    function() result = true end,
                    function(err) result = false; failure = err end, ar)
            end
        end
        if not query(s).validator or query(s).validator(ar) then (s.params.on_auction or pass)(ar) end
    end
    if states[s.params.type] ~= s then return end
    return scan_page(i + 1)
end

-- Copy cheap native fields before tooltip/history work. A sale can shift
-- every subsequent index. Restart only the local copy, never the query.
local function capture(s, first)
    if states.list ~= s then return end
    local n, total = GetNumAuctionItems('list')
    if not n or n ~= total or n > s.batch or (n <= PAGE_SIZE and s.batch > PAGE_SIZE) then
        return finish(s, false, 'GetAll list replaced during capture')
    end
    if n < s.batch then
        s.batch, s.total, first = n, n, 1
    end
    local last = min(first + 499, n)
    for i = first, last do s.captured[i] = info.capture_auction(i) end
    if last < n then return EasyAH.wait(function() return capture(s, last + 1) end) end
    do (s.params.on_page_loaded or pass)(1, 1, n) end
    return scan_page(1)
end

accept = function()
    local s = get_state()
    s.batch, s.total = GetNumAuctionItems(s.params.type)
    if s.params.get_all and (not s.batch or not s.total or s.batch ~= s.total) then
        return finish(s, false, format('Incomplete response: %s / %s', tostring(s.batch), tostring(s.total)))
    end
    s.batch, s.total = min(page_size(s), s.batch or 0), s.total or 0
    if s.params.get_all then
        s.last_page, s.captured = 0, {}
        return capture(s, 1)
    end
    s.last_page = (s.params.type == 'list' and not s.params.get_all) and max(0, ceil(s.total / PAGE_SIZE) - 1) or 0
    local q = query(s).blizzard_query
    s.last_page = min(s.last_page, q.last_page or s.last_page)
    local page_count = max(1, s.last_page - (q.first_page or 0) + 1)
    do (s.params.on_page_loaded or pass)(s.page and (s.page - (q.first_page or 0) + 1) or 1, page_count, s.total) end
    return scan_page(1)
end

submit = function()
    local s = get_state()
    if not s then return end
    if s.stopped then return finish(s, true) end
    if not safety.is_open() then return finish(s, false, 'Auction closed') end
    local deadline = EasyAH.later(15)
    return EasyAH.when(function()
        if deadline() then return true end
        if safety.busy() then return false end
        if s.params.type ~= 'list' then return true end
        if s.params.get_all then
            return can_get_all()
        end
        return CanSendAuctionQuery()
    end, function()
        if deadline() then return finish(s, false, 'Query throttle timeout') end
        cleanup(s)
        local updated = false
        local event_name = s.params.type == 'list' and 'AUCTION_ITEM_LIST_UPDATE'
            or s.params.type == 'owner' and 'AUCTION_OWNED_LIST_UPDATE' or 'AUCTION_BIDDER_LIST_UPDATE'
        tinsert(s.listeners, EasyAH.event_listener(event_name, function() updated = true end))
        local sent_at = GetTime()
        local q = query(s).blizzard_query
        if s.params.type == 'owner' then GetOwnerAuctionItems(s.page)
        elseif s.params.type == 'bidder' then GetBidderAuctionItems(s.page)
        elseif s.params.get_all then
            -- One native request. Owner updates for an older page may arrive
            -- first; keep listening without resending or switching to pages.
            if SortAuctionClearSort then SortAuctionClearSort('list') end
            EasyAH.character_data.last_getall = time()
            QueryAuctionItems('', nil, nil, nil, nil, nil, 0, nil, nil, true)
            local complete = false
            return EasyAH.when(function()
                if updated then
                    local n, total = GetNumAuctionItems('list')
                    complete = n ~= nil and n == total
                end
                return complete or GetTime() - sent_at >= 30
            end, function()
                cleanup(s)
                if not updated then return finish(s, false, 'No GetAll response in 30s') end
                return accept()
            end)
        else
            -- Blizzard's 3.3.5a BrowseName:GetText() always returns a string.
            -- Category/level-only searches have no name in the filter object.
            QueryAuctionItems(q.name or '', q.min_level, q.max_level, q.slot, q.class, q.subclass, s.page, q.usable, q.quality)
        end
        local ready = false
        return EasyAH.when(function()
            if updated or already_loaded(s) then
                if ignore_owner(s) then
                    ready = true
                else
                    ready = true
                    local n = GetNumAuctionItems(s.params.type)
                    local check_limit = min(n or 0, page_size(s))
                    for i = 1, check_limit do
                        local ar = T.temp-info.auction(i, s.params.type)
                        if not ar or not ar.owner then ready = false; break end
                    end
                end
            end
            return ready or ((updated or already_loaded(s)) and GetTime() - sent_at > 2) or GetTime() - sent_at > 8
        end, function()
            cleanup(s)
            if not updated and not already_loaded(s) and not ready then
                s.retries = (s.retries or 0) + 1
                if s.retries > 2 then return finish(s, false, 'Incomplete auction response/owners') end
                return submit()
            end
            s.retries = 0
            return accept()
        end)
    end)
end

function M.start(params)
    local old = states[params.type]
    if old then finish(old, false, 'replaced') end
    if not safety.is_open() or safety.busy() then
        do (params.on_abort or pass)('Auction closed or operation in progress') end
        return 0
    end
    local s = {params=params, query_index=0, listeners={}}
    if params.market_item_keys and params.type == 'list' then s.snapshot = history.new_snapshot(params.market_item_keys) end
    s.id = EasyAH.thread(scan_next)
    states[params.type] = s
    do (params.on_scan_start or pass)() end
    return s.id
end
