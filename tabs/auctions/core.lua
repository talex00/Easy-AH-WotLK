EasyAH_module 'EasyAH.tabs.auctions'

local T = require 'T'
local EasyAH = require 'EasyAH'
local info = require 'EasyAH.util.info'
local scan_util = require 'EasyAH.util.scan'
local scan = require 'EasyAH.core.scan'

local tab = EasyAH.tab 'Auctions'

auction_records = T.acquire()
M.auction_records = auction_records

function tab.OPEN()
    frame:Show()
    scan_auctions()
end

function tab.CLOSE()
    frame:Hide()
end

function update_listing()
    listing:SetDatabase(auction_records)
end

function M.scan_auctions()

    status_bar:update_status(0, 0)
    status_bar:set_text('Scanning auctions...')

    T.wipe(auction_records)
    update_listing()
    scan.start{
        type = 'owner',
        queries = {{blizzard_query = T.acquire()}},
        on_page_loaded = function(page, total_pages)
            status_bar:update_status(page / total_pages, 0)
            status_bar:set_text(format('Scanning (Page %d / %d)', page, total_pages))
        end,
        on_auction = function(auction_record)
            tinsert(auction_records, auction_record)
        end,
        on_complete = function()
            status_bar:update_status(1, 1)
            status_bar:set_text('Scan complete')
            update_listing()
            if cancel_undercut_button then cancel_undercut_button:Disable() end
        end,
        on_abort = function()
            status_bar:update_status(1, 1)
            status_bar:set_text('Scan aborted')
        end,
    }
end

local checking_undercuts = false
local undercut_scan_id = 0

function M.check_undercuts()
    if checking_undercuts then return end
    local targets = {}
    local seen_keys = {}
    for _, record in ipairs(auction_records) do
        if not record.high_bidder and record.sale_status ~= 1 and record.buyout_price > 0 then
            if not seen_keys[record.item_key] then
                seen_keys[record.item_key] = true
                local item_info = info.item(record.item_id)
                local name = item_info and item_info.name or record.name
                if name then
                    tinsert(targets, {item_key = record.item_key, name = name, min_buyout = record.unit_buyout_price})
                end
            end
        end
    end

    if getn(targets) == 0 then
        status_bar:set_text('No active buyouts to check')
        return
    end

    checking_undercuts = true
    status_bar:update_status(0, 0)
    status_bar:set_text(format('Checking undercuts (0 / %d)...', getn(targets)))

    local queries = {}
    for _, t in ipairs(targets) do
        local q = T.acquire()
        q.name = t.name
        q.exact = true
        tinsert(queries, {blizzard_query = q})
    end

    local competitor_mins = {}
    local current_q = 0

    undercut_scan_id = scan.start{
        type = 'list',
        queries = queries,
        server_sort = { column = 'buyout', reverse = false },
        on_start_query = function()
            current_q = current_q + 1
            status_bar:update_status(current_q / getn(targets), 0)
            status_bar:set_text(format('Checking undercuts (%d / %d)...', current_q, getn(targets)))
        end,
        on_auction = function(ar)
            if not info.is_player(ar.owner) and ar.unit_buyout_price > 0 then
                local cur = competitor_mins[ar.item_key]
                if not cur or ar.unit_buyout_price < cur then
                    competitor_mins[ar.item_key] = ar.unit_buyout_price
                end
            end
        end,
        on_complete = function()
            checking_undercuts = false
            local undercut_count = 0
            for _, record in ipairs(auction_records) do
                record.checked_undercut = true
                local comp_min = competitor_mins[record.item_key]
                if comp_min and comp_min < record.unit_buyout_price then
                    record.undercut = true
                    record.lowest_competitor = comp_min
                    undercut_count = undercut_count + 1
                else
                    record.undercut = false
                end
            end
            status_bar:update_status(1, 1)
            status_bar:set_text(format('Undercut check done: %d undercut', undercut_count))
            update_listing()
            if cancel_undercut_button then
                if undercut_count > 0 then cancel_undercut_button:Enable() else cancel_undercut_button:Disable() end
            end
        end,
        on_abort = function()
            checking_undercuts = false
            status_bar:update_status(1, 1)
            status_bar:set_text('Undercut check stopped')
        end,
    }
end

local cancelling_undercuts = false

function M.cancel_undercuts()
    if cancelling_undercuts or checking_undercuts then return end
    local to_cancel = {}
    for _, record in ipairs(auction_records) do
        if record.undercut and record.sale_status ~= 1 and not record.high_bidder then
            tinsert(to_cancel, record)
        end
    end

    if getn(to_cancel) == 0 then
        status_bar:set_text('No undercut auctions to cancel')
        return
    end

    cancelling_undercuts = true
    local idx = 1
    local total = getn(to_cancel)

    local function cancel_next()
        if not cancelling_undercuts then return end
        if idx > total then
            cancelling_undercuts = false
            status_bar:update_status(1, 1)
            status_bar:set_text(format('Cancelled %d undercut auctions', total))
            scan_auctions()
            return
        end
        local record = to_cancel[idx]
        status_bar:update_status((idx - 1) / total, 0)
        status_bar:set_text(format('Cancelling %d / %d (%s)...', idx, total, record.name or 'Item'))
        scan_util.find(record, status_bar,
            function()
                idx = idx + 1
                cancel_next()
            end,
            function()
                idx = idx + 1
                cancel_next()
            end,
            function(found_idx)
                if CanCancelAuction(found_idx) then
                    EasyAH.cancel_auction(found_idx, function()
                        listing:RemoveAuctionRecord(record)
                        idx = idx + 1
                        cancel_next()
                    end)
                else
                    idx = idx + 1
                    cancel_next()
                end
            end
        )
    end
    cancel_next()
end

do
    local scan_id = 0
    local IDLE, SEARCHING, FOUND = EasyAH.enum(3)
    local state = IDLE
    local found_index

    function find_auction(record)
        if not listing:ContainsRecord(record) then return end

        scan.abort(scan_id)
        state = SEARCHING
        scan_id = scan_util.find(
            record,
            status_bar,
            function() state = IDLE end,
            function() state = IDLE; listing:RemoveAuctionRecord(record) end,
            function(index)
                state = FOUND
                found_index = index

                -- 3.3.5a: sold auctions wait for mail delivery and can't be cancelled
                -- (state stays FOUND so on_update doesn't start a new search every frame)
                if record.sale_status == 1 or not CanCancelAuction(index) then
                    cancel_button:Disable()
                    return
                end
                cancel_button:SetScript('OnClick', function()
                    if scan_util.test(record, index) and listing:ContainsRecord(record) and CanCancelAuction(index) then
                        EasyAH.cancel_auction(index, function() listing:RemoveAuctionRecord(record) end)
                    end
                end)
                cancel_button:Enable()
            end
        )
    end

    function on_update()
        if state == IDLE or state == SEARCHING then
            cancel_button:Disable()
        end

        if state == SEARCHING then return end

        local selection = listing:GetSelection()
        if not selection then
            state = IDLE
        elseif selection and state == IDLE then
            find_auction(selection.record)
        elseif state == FOUND and not scan_util.test(selection.record, found_index) then
            cancel_button:Disable()
            if not EasyAH.cancel_in_progress() then state = IDLE end
        end
    end
end