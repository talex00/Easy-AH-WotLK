-- Standalone test runner for Easy-AH-WotLK improvements
local base_dir = (arg[0]:match('^(.*[/\\])') or '') .. '../'
dofile(base_dir .. 'tests/wow.lua')

-- Real WoW sandbox does not expose math.randomseed
math.randomseed = nil

-- Standard FrameXML constants
FONT_COLOR_CODE_CLOSE = '|r'
GRAY_FONT_COLOR_CODE = '|cff808080'
RED_FONT_COLOR_CODE = '|cffff2020'
GREEN_FONT_COLOR_CODE = '|cff20ff20'
YELLOW_FONT_COLOR_CODE = '|cffffff00'
HIGHLIGHT_FONT_COLOR_CODE = '|cffffffff'
NORMAL_FONT_COLOR_CODE = '|cffffd100'
ALL = 'All'
ITEM_QUALITY0_DESC = 'Poor'
ITEM_QUALITY1_DESC = 'Common'
ITEM_QUALITY2_DESC = 'Uncommon'
ITEM_QUALITY3_DESC = 'Rare'
ITEM_QUALITY4_DESC = 'Epic'
ITEM_SPELL_KNOWN = 'Already known'
ERR_AUCTION_STARTED = 'Auction created.'
ERR_AUCTION_REMOVED = 'Auction cancelled.'
ERR_AUCTION_BID_PLACED = 'Bid accepted.'
GetAuctionItemClasses = function() return 'Weapon', 'Armor', 'Container', 'Consumable', 'Glyph', 'Trade Goods', 'Projectile', 'Quiver', 'Recipe', 'Gem', 'Miscellaneous', 'Quest' end
GetAuctionItemSubClasses = function(c) return 'Subclass1', 'Subclass2' end

DURABILITY_TEMPLATE = 'Durability %d / %d'
ITEM_ACCOUNTBOUND = 'Binds to account'
ITEM_BIND_TO_ACCOUNT = 'Binds to account'
ITEM_BIND_ON_PICKUP = 'Binds when picked up'
ITEM_BIND_QUEST = 'Quest Item'
ITEM_CONJURED = 'Conjured Item'
ITEM_SOULBOUND = 'Soulbound'
ITEM_SPELL_CHARGES = '%d Charges'
ITEM_SPELL_CHARGES_P1 = '1 Charge'
ITEM_MIN_LEVEL = 'Requires Level %d'

print('=== 1. Loading EasyAH TOC Files ===')
local toc_files = {}
local toc_file = io.open(base_dir .. 'EasyAH.toc', 'r')
for line in toc_file:lines() do
    local l = strtrim(line)
    if l ~= '' and not l:match('^#') then
        local path = l:gsub('\\', '/')
        tinsert(toc_files, path)
    end
end
toc_file:close()

for _, rel_path in ipairs(toc_files) do
    local full_path = base_dir .. rel_path
    local chunk, err = loadfile(full_path)
    if not chunk then
        error('Failed to load ' .. rel_path .. ': ' .. tostring(err))
    end
    chunk()
    print('  [LOADED] ' .. rel_path)
end

print('\n=== 2. Firing Startup Events ===')
HARNESS.fire('ADDON_LOADED', 'EasyAH')
HARNESS.fire('PLAYER_LOGIN')
print('  ADDON_LOADED & PLAYER_LOGIN fired without error.')

print('\n=== 3. Testing Filters (min-ilvl, max-ilvl) ===')
EasyAH_module 'TestRunner'
local filter_util = require 'EasyAH.util.filter'
local scan = require 'EasyAH.core.scan'
local sales = require 'EasyAH.core.sales'
local tooltip = require 'EasyAH.core.tooltip'
local EasyAH = require 'EasyAH'

assert(filter_util.filters['min-ilvl'], 'min-ilvl filter missing')
assert(filter_util.filters['max-ilvl'], 'max-ilvl filter missing')

print('\n=== 3b. Cyrillic input encoding ===')
assert(EasyAH.fix_text_encoding('Ñëèòîê ñàðîíèòà') == 'Слиток саронита',
    'Windows-1251 text must be repaired to UTF-8')
assert(EasyAH.fix_text_encoding('Слиток саронита') == 'Слиток саронита',
    'valid UTF-8 text must be left untouched')
assert(EasyAH.fix_text_encoding('Saronite Bar') == 'Saronite Bar',
    'ASCII text must be left untouched')
assert(EasyAH.fix_text_encoding('Café') == 'Café',
    'accented Latin words must not be converted')
assert(EasyAH.fix_text_encoding('|c01FFFEFAÑëèòîê|r') == '|c01FFFEFAСлиток|r',
    'a color code ending in a hex letter must not block repair')
assert(EasyAH.fix_text_encoding('ùè') == 'щи', 'short Cyrillic words must be repaired')
local repaired_query = filter_util.query('ñëèòîê ñàðîíèòà')
assert(repaired_query and repaired_query.blizzard_query.name == 'слиток саронита',
    'filter parser must repair encoded item names')
local repaired_search_box = require('EasyAH.gui').editbox(CreateFrame('Frame', nil, UIParent))
repaired_search_box:SetText('Ñëèòîê')
assert(repaired_search_box:GetText() == 'Слиток', 'edit box input must be repaired')
local repaired_char_text
repaired_search_box.char = function(self) repaired_char_text = self:GetText() end
repaired_search_box:SetText('ñëèòîê')
repaired_search_box:GetScript('OnChar')(repaired_search_box, '')
assert(repaired_char_text == 'слиток', 'OnChar must see repaired text')

local test_item_high = {level = 80, item_level = 264, buyout_price = 1000, unit_buyout_price = 1000}
local test_item_low = {level = 80, item_level = 200, buyout_price = 500, unit_buyout_price = 500}

local ilvl_min_val = filter_util.filters['min-ilvl'].validator(232)
local ilvl_max_val = filter_util.filters['max-ilvl'].validator(232)

assert(ilvl_min_val(test_item_high) == true, 'min-ilvl 232 should accept 264')
assert(ilvl_min_val(test_item_low) == false, 'min-ilvl 232 should reject 200')
assert(ilvl_max_val(test_item_high) == false, 'max-ilvl 232 should reject 264')
assert(ilvl_max_val(test_item_low) == true, 'max-ilvl 232 should accept 200')
print('  min-ilvl & max-ilvl validation passed.')

print('\n=== 4. Testing GetAll Scanner API ===')
assert(scan.can_get_all() == true, 'scan.can_get_all should return true in mock')
print('  scan.can_get_all passed.')

print('\n=== 5. Testing Sales Tracking Module ===')
assert(sales, 'core/sales module missing')
sales.record_invoice_sale('Titanium Bar', 'Arthas', 100000, 100000, 5000, 5000)
local stats = sales.stats(nil, nil)
-- Check item name stats
local item_stats = sales.stats(nil, nil)
assert(getn(EasyAH.faction_data.sales_history) >= 1, 'Sale record was not saved to faction_data')
local last = EasyAH.faction_data.sales_history[1]
assert(last.item_name == 'Titanium Bar', 'Item name mismatch in sales record')
assert(last.buyer == 'Arthas', 'Buyer mismatch in sales record')
assert(last.price == 100000, 'Price mismatch in sales record')
assert(last.net == 100000, 'Net profit calculation mismatch')
print('  sales invoice recording and calculations passed.')

print('\n=== 6. Testing Tooltip OnTooltipSetItem ===')
assert(tooltip, 'core/tooltip missing')
GameTooltip:SetOwner(UIParent, 'ANCHOR_RIGHT')
GameTooltip:Show()
GameTooltip.GetItem = function() return 'Titanium Bar', 'item:41163:0:0:0:0:0:0:0:80' end
local script = GameTooltip:GetScript('OnTooltipSetItem')
assert(script ~= nil, 'OnTooltipSetItem script was not hooked on GameTooltip')
script(GameTooltip)
print('  OnTooltipSetItem executed successfully.')

print('\n=== 7. Testing Zero-Vendor Items (e.g. Inscription / Enchanting Materials) ===')
local post = require 'EasyAH.core.post'
local info = require 'EasyAH.util.info'
local vprice = info.vendor_sell_price(36926)
assert(vprice == 0, 'Shadow Crystal (vendor price 0) should return 0, got ' .. tostring(vprice))
local q, reason = post.quote('36926:0', {item_id = 36926, slot = '', quality = 2, level = 80}, 1, 2, 5000, 10000)
assert(q ~= nil, 'post.quote failed on zero-vendor item: ' .. tostring(reason))
assert(q.bid == 5000 and q.buyout == 10000, 'quote prices mismatch')
assert(q.low_profit == false, 'zero vendor price should never trigger low_profit')
print('  Zero-vendor pricing and quoting passed.')

print('\n=== 7b. Auto-price with disenchant recommendation ===')
local hist = require 'EasyAH.core.history'
HARNESS.items[55555] = {name='Disenchant Test Shoulders', quality=2, ilvl=150, req=72,
    class='Armor', subclass='Cloth', stack=1, equip='INVTYPE_SHOULDER', tex='x', price=29300}
for _, material_id in ipairs({34054, 34056, 34053}) do
    hist.process_auction({item_key=material_id .. ':0', aux_quantity=1, buyout_price=1000000})
end
-- The Post scan completed with no competing auctions, so the market
-- snapshot exists but has no value.
hist.commit(hist.new_snapshot({'55555:0'}))
local de_item = {item_id=55555, slot='INVTYPE_SHOULDER', quality=2, level=72, item_level=150}
local de_quote, de_reason = post.quote('55555:0', de_item, 1, 2, 0, 0)
assert(de_quote, 'auto-pricing must succeed when disenchanting is better: ' .. tostring(de_reason))
assert(de_quote.disenchant, 'disenchant recommendation was not reported')
assert(de_quote.automatic, 'vendor-estimate quote must be marked automatic')
assert(de_quote.unit_bid > 0 and de_quote.unit_buyout > 0, 'auto-priced values are missing')
assert(de_quote.tentative, 'vendor-estimate fallback must be marked as a trial price')
assert(de_quote.risk_adjusted, 'vendor-estimate trial price must cover the deposit risk')
assert(de_quote.bid == 40096 and de_quote.buyout == 44061,
    'unexpected deposit-risk-adjusted prices: ' .. tostring(de_quote.bid) .. '/' .. tostring(de_quote.buyout))
assert(de_quote.deposit == 8790 and de_quote.bid_net >= de_quote.vendor + de_quote.deposit,
    'risk-adjusted bid must cover the deposit')
assert(not de_quote.high_risk and math.abs(de_quote.breakeven_bid - 0.5) < 0.001,
    'risk-adjusted bid should sit at the 50% break-even mark')
assert(post.skip_reason(de_quote) == 'tentative', 'Post All must skip trial prices')
local manual_de = post.quote('55555:0', de_item, 1, 2, de_quote.unit_bid, de_quote.unit_buyout)
assert(manual_de and manual_de.disenchant, 'disenchant warning must persist for the filled price')
assert(manual_de.automatic == false, 'filled prices must be treated as manual values')
assert(manual_de.automatic == false and manual_de.risk_adjusted == false,
    'manual prices must not be silently adjusted')
assert(post.skip_reason(manual_de) == 'disenchant', 'Post All must skip low disenchant prices')

local risky = post.quote('55555:0', de_item, 1, 2, 0, 37000)
assert(risky and risky.source == 'manual_buyout' and risky.high_risk,
    'a manual buyout below the deposit-risk floor must be flagged')
assert(post.skip_reason(risky) == 'high_risk', 'Post All must skip high-risk prices')

local live_item = {item_id=55556, slot='INVTYPE_SHOULDER', quality=2, level=72, item_level=150}
HARNESS.items[55556] = {name='Live Market Test Shoulders', quality=2, ilvl=150, req=72,
    class='Armor', subclass='Cloth', stack=1, equip='INVTYPE_SHOULDER', tex='x', price=29300}
local live_snap = hist.new_snapshot({'55556:0'})
hist.observe(live_snap, {item_key='55556:0', buyout_price=41000, unit_buyout_price=41000, aux_quantity=1, owner='SellerA'})
hist.commit(live_snap)
local live_q = post.quote('55556:0', live_item, 1, 2, 0, 0)
assert(live_q and live_q.source == 'market', 'live market quote was not used')
assert(live_q.buyout == 40999, 'an existing market buyout must not be raised silently')
assert(live_q.bid == 40095 and live_q.risk_adjusted,
    'market bid discount must be compressed to cover the deposit')
assert(not live_q.high_risk, 'compressed market bid should cover the deposit')

assert(post.deposit_estimate(29300, 1, 1) == 4395 and post.deposit_estimate(29300, 1, 2) == 8790
    and post.deposit_estimate(29300, 1, 3) == 17580, 'deposit estimates by duration changed')
local twelve_h = post.quote('55555:0', de_item, 1, 1, 0, 0)
assert(twelve_h and not twelve_h.risk_adjusted and not twelve_h.high_risk,
    '12h deposit is already covered by the original vendor-based trial price')

EasyAH.account_data.autoprice.risk_cover = 0
local risk_off = post.quote('55555:0', de_item, 1, 2, 0, 0)
assert(risk_off and not risk_off.risk_adjusted and risk_off.bid == 36059 and risk_off.buyout == 39625,
    'risk_cover=0 must disable the deposit-risk price floor')
EasyAH.account_data.autoprice.risk_cover = nil

local bid_only = post.quote('55555:0', de_item, 1, 2, 2000000, 0)
assert(bid_only and not bid_only.disenchant, 'bid-only quote must compare the bid with disenchant value')
print('  Auto-pricing fills prices and keeps the disenchant warning.')

print('\n=== 8. Testing Check Undercuts in Auctions Tab ===')
local auctions = require 'EasyAH.tabs.auctions'
assert(auctions.check_undercuts, 'check_undercuts function missing')
auctions.check_undercuts()
local mock_ar = {item_id = 2589, item_key = '2589:0', name = 'Linen Cloth', buyout_price = 10000, unit_buyout_price = 500, sale_status = 0}
tinsert(auctions.auction_records, mock_ar)
auctions.check_undercuts()
print('  check_undercuts executed successfully.')

print('\n=== 9. Testing Market Undercut on Thin Market (count < 3) ===')
local history = require 'EasyAH.core.history'
local snap = history.new_snapshot({'2700:0'})
history.observe(snap, {item_key = '2700:0', buyout_price = 6800, unit_buyout_price = 6800, aux_quantity = 1, owner = 'SellerA'})
history.observe(snap, {item_key = '2700:0', buyout_price = 6900, unit_buyout_price = 6900, aux_quantity = 1, owner = 'SellerB'})
history.commit(snap)
local status = history.market_status('2700:0')
assert(status and status.count == 2, 'Snapshot count should be 2')
assert(status.value == 6800, 'Snapshot lowest buyout should be 6800')
local q_thin, reason_thin = post.quote('2700:0', {item_id = 2700, slot = '', quality = 1, level = 30}, 1, 2, 0, 0)
assert(q_thin ~= nil, 'post.quote should not fail on thin market: ' .. tostring(reason_thin))
assert(q_thin.source == 'market', 'q_thin source should be market, got ' .. tostring(q_thin.source))
assert(q_thin.buyout == 6799, 'q_thin buyout should undercut 6800 to 6799, got ' .. tostring(q_thin.buyout))
print('  Thin market (count = 2) successfully undercut market to 6799 with source = market.')

print('\n=== 10. Native GetAll ===')
local H = HARNESS
H.ah_show()
local send = _G.QueryAuctionItems
local rows = {}
for i = 1, 43222 do rows[i] = H.ah_data[1] end
H.ah_data = rows
local function run(mode)
    EasyAH.character_data.last_getall = nil
    local sent, loaded, done, reason = 0, 0, false
    _G.QueryAuctionItems = function(...)
        sent = sent + 1
        assert(select(10, ...) == true and select(7, ...) == 0)
        if mode == 'timeout' then return end
        send(...)
        if mode ~= 'full' then H.auction_lists.list = {unpack(rows, 1, 50)} end
    end
    local id = scan.start{type='list', get_all=true, queries={{blizzard_query={}}},
        on_auction=function() loaded = loaded + 1 end,
        on_complete=function() done = true end,
        on_abort=function(r) reason = r end}
    H.run(.4)
    assert(sent == 1 and not done and not reason and not scan.can_get_all())
    if mode == 'late' then
        assert(loaded == 0)
        H.auction_lists.list = rows
        H.fire('AUCTION_ITEM_LIST_UPDATE')
    elseif mode == 'stop' then scan.abort(id) end
    H.run(120, .1)
    assert(sent == 1, 'GetAll sent another query')
    if mode == 'full' or mode == 'late' then
        assert(done and loaded == #rows, tostring(reason) .. ': ' .. loaded)
    else
        assert(not done and reason and loaded == 0, mode)
    end
    print(mode, loaded, reason or 'complete')
end
for _, mode in ipairs({'full','late','partial','timeout','stop'}) do run(mode) end
_G.QueryAuctionItems = send
-- A removal before the cursor shifts every following index. Unique prices
-- expose both skipped and duplicate lots even for identical item links.
local function removal(size, during_copy)
    EasyAH.character_data.last_getall = nil
    H.ah_data = {}
    for i = 1, size do H.ah_data[i] = H.make_auction(2589, 1, 100, 100+i, 'Seller') end
    local sent, loaded, expected, done = H.query_count, 0
    local function remove_first()
        table.remove(H.auction_lists.list, 1)
        H.ah.total = size - 1
        H.fire('AUCTION_ITEM_LIST_UPDATE')
    end
    scan.start{type='list', get_all=true, queries={{blizzard_query={}}},
        on_page_loaded=function(_, _, n) expected = n end,
        on_chunk=function(i) if not during_copy and i == 21480 then remove_first() end end,
        on_auction=function(ar)
            loaded = loaded + 1
            assert(ar.buyout_price == 100 + loaded + (during_copy and 1 or 0) and ar.owner == 'Seller')
        end,
        on_complete=function() done = true end}
    if during_copy then
        H.run(.5)
        assert(not expected and H.ah.total == size)
        remove_first()
    end
    H.run(130, .1)
    assert(done and loaded == expected and expected == size - (during_copy and 1 or 0))
    assert(H.ah.total == size - 1 and H.query_count == sent + 1)
    print(during_copy and 'capture removal' or 'mid-scan removal', loaded, 'complete')
end
removal(5000, true)
removal(42955, false)
H.ah_close()
print('\n=== 11. Post inventory viewport ===')
local listing = require 'EasyAH.gui.item_listing'
local viewport = CreateFrame('Frame', nil, UIParent)
viewport:SetHeight(7*39)
local inventory = listing.new(viewport, function() end, function() return false end)
local records = {}
for i=1,20 do records[i] = {name=tostring(i), texture='icon', quality=1, aux_quantity=1} end
listing.populate(inventory, records)
assert(#inventory.rows == 7)
local scroll = inventory.scroll_frame
scroll:GetScript('OnVerticalScroll')(scroll, 13*39)
assert(inventory.rows[7].item_record == records[20])
viewport:SetHeight(12*39+5)
viewport:GetScript('OnSizeChanged')(viewport)
assert(#inventory.rows == 12 and inventory.rows[12].item_record == records[20])
viewport:SetHeight(11*39)
viewport:GetScript('OnShow')(viewport)
assert(not inventory.rows[12]:IsShown() and inventory.rows[11].item_record == records[19])
listing.populate(inventory, {records[1]})
assert(inventory.rows[1].item_record == records[1] and not inventory.rows[2]:IsShown())
print('\n=== 11b. Auction table geometry with unresolved parents ===')
local auction_listing = require 'EasyAH.gui.auction_listing'
local parent = CreateFrame('Frame', nil, UIParent)
parent:SetHeight(29) -- header only: no room for rows at load
local table_columns = {
    {title='Item', width=1, fill=function(cell, record) cell.text:SetText(record.name or '') end},
}
local tbl = auction_listing.new(parent, 4, table_columns)
assert(tbl.ROW_HEIGHT > 0, 'row height must be positive when parent height is unresolved')
assert(tbl.rows[4]:GetHeight() > 0, 'rows must have a positive height at creation')
for _, row in ipairs(tbl.rows) do
    for _, cell in ipairs(row.cells) do
        local _, size = cell.text:GetFont()
        assert(size > 0, 'cell font height must be positive')
    end
end
parent:SetHeight(29 + 4 * 20)
tbl:UpdateLayout()
assert(abs(tbl.ROW_HEIGHT - 20) < .01, 'table must reflow to the real parent height')
assert(abs(tbl.rows[4]:GetHeight() - 20) < .01, 'row height must follow the reflow')
local _, reflow_font = tbl.rows[4].cells[1].text:GetFont()
assert(reflow_font > 0 and reflow_font <= 12, 'cell font must stay readable after reflow')
parent:SetHeight(0)
tbl:UpdateLayout()
assert(tbl.ROW_HEIGHT > 0, 'an unresolved parent must not corrupt the row height')
print('\n=== 11c. Listing geometry and item row background ===')
local listing_ui = require 'EasyAH.gui.listing'
local list_parent = CreateFrame('Frame', nil, UIParent)
list_parent.GetHeight = function() return nil end
local list = listing_ui.new(list_parent)
list.contentFrame.GetWidth = function() return nil end
list.contentFrame.GetRight = function() return nil end
list.contentFrame.GetLeft = function() return nil end
list:SetColInfo{{name='Name', width=1}}
list:Update()
assert(list.numRows == 0, 'listing must tolerate unresolved parent geometry')

local item_listing_ui = require 'EasyAH.gui.item_listing'
local item_parent = CreateFrame('Frame', nil, UIParent)
item_parent:SetHeight(2 * 39)
local inventory = item_listing_ui.new(item_parent, function() end, function() return false end)
item_listing_ui.populate(inventory, {
    {name='A', texture='tex', quality=1, aux_quantity=1, item_id=1, itemstring='item:1'},
    {name='B', texture='tex', quality=2, aux_quantity=1, item_id=2, itemstring='item:2'},
})
local function direct_textures(row)
    local n = 0
    for _, child in ipairs(row.__children) do
        if child.__otype == 'Texture' then n = n + 1 end
    end
    return n
end
assert(getn(inventory.rows) == 2, 'item listing did not create two visible rows')
assert(direct_textures(inventory.rows[1]) == 1, 'item row has an extra background band')
assert(direct_textures(inventory.rows[2]) == 1, 'even item row has a zebra stripe')
assert(inventory.rows[1].highlight.__texture ~= [[Interface\HelpFrame\HelpFrameButton-Highlight]],
    'item highlight still uses the two-tone textured highlight')
print('\n=== 11d. Post selection cleanup ===')
local post_core_test = require 'EasyAH.tabs.post'
local post_test_env = getfenv(post_core_test.stop_all)
local old_selected_item = post_test_env.selected_item
post_test_env.selected_item = nil
assert(post_test_env.get_bid_selection() == nil and post_test_env.get_buyout_selection() == nil,
    'cleared item must not break lot selection lookups')
post_test_env.set_bid_selection({})
post_test_env.set_buyout_selection({})
post_test_env.selected_item = {key='__test__'}
local bid_record = {historical_value=true}
post_test_env.set_bid_selection(bid_record)
assert(post_test_env.get_bid_selection() == bid_record, 'bid selection was not stored')
post_test_env.set_bid_selection()
post_test_env.set_buyout_selection({})
post_test_env.selected_item = nil
local old_bid_height = post_test_env.frame.bid_listing:GetHeight()
local old_buyout_height = post_test_env.frame.buyout_listing:GetHeight()
post_test_env.frame.bid_listing:SetHeight(120)
post_test_env.frame.buyout_listing:SetHeight(120)
local function lot_rows()
    return {{cols={{value='1'},{value='a'},{value='1'},{value='1g'},{value='100%'}}, record={}}}
end
post_test_env.bid_listing:SetData(lot_rows())
post_test_env.bid_listing:Update()
post_test_env.buyout_listing:SetData(lot_rows())
post_test_env.buyout_listing:Update()
post_test_env.bid_listing:SetData({})
post_test_env.buyout_listing:SetData({})
post_test_env.frame.bid_listing:SetHeight(old_bid_height)
post_test_env.frame.buyout_listing:SetHeight(old_buyout_height)
post_test_env.selected_item = old_selected_item
print('\n=== 12. Embedded AuctionFrame ===')
H.ah_closed = false
H.ah_show()
assert(EasyAH.frame:GetParent() == AuctionFrame and EasyAH.frame:IsVisible(), H.errors[1])
assert(AuctionFrame.numTabs == 4 and AuctionFrame.selectedTab == 4 and not AuctionFrameBrowse:IsShown())
assert(EasyAH.get_tab().name == 'Search' and H.tab_showing)
local search_env = getfenv(require('EasyAH.tabs.search').set_filter)
assert(search_env.frame and search_env.frame:IsShown(), 'search tab frame missing')
assert(#search_env.tables == 5, 'search tables were not fully created')
assert(search_env.favorite_searches_listing and search_env.recent_searches_listing,
    'saved search lists were not created')
assert(search_env.current_search() and search_env.current_search().table, 'current search table missing')
assert(search_env.start_button:IsShown() and not search_env.stop_button:IsShown()
    and not search_env.resume_button:IsShown(), 'search action buttons overlap or Resume is visible')
local auctions_env = getfenv(require('EasyAH.tabs.auctions').scan_auctions)
local bids_env = getfenv(require('EasyAH.tabs.bids').scan_bids)
assert(auctions_env.frame and auctions_env.listing.ROW_HEIGHT > 0, 'auctions table was not created safely')
assert(bids_env.frame and bids_env.listing.ROW_HEIGHT > 0, 'bids table was not created safely')
local stopped = false
scan.start{type='list', queries={{blizzard_query={}}}, on_abort=function() stopped = true end}
H.run_script(AuctionFrameTab1, 'OnClick')
assert(stopped and not H.ah_closed and not H.tab_showing)
H.run_script(AuctionFrameTab4, 'OnClick')
EasyAH.set_tab(2)
assert(EasyAH.get_tab().name == 'Post' and EasyAH.frame:GetHeight() == 375)
local post_env = getfenv(require('EasyAH.tabs.post').stop_all)
assert(post_env.frame and post_env.frame:IsShown(), 'post frame not shown')
assert(post_env.bid_listing and post_env.buyout_listing, 'post listings were not created')
assert(not search_env.frame:IsShown(), 'search frame stayed visible after switching to Post')
EasyAH.set_tab(1)
assert(search_env.frame:IsShown() and not post_env.frame:IsShown(),
    'switching back to Search left Post visible')
EasyAH.set_tab(2)
for i, page in ipairs({AuctionFrameBrowse, AuctionFrameBid, AuctionFrameAuctions}) do
    H.run_script(_G['AuctionFrameTab' .. i], 'OnClick')
    assert(page:IsVisible() and AuctionFrameMoneyFrame:IsVisible() and not EasyAH.frame:IsShown())
    assert(not EasyAH.get_tab() and H.tab_showing == (i == 3) and not H.ah_closed)
    H.run_script(AuctionFrameTab4, 'OnClick')
    assert(not page:IsVisible() and EasyAH.frame:IsVisible() and EasyAH.get_tab().name == 'Post')
end

print('\n=== 12b. Post auto-price risk/trial origin ===')
post_env.data = post_env.data or {}
post_env.data['55555:0'] = nil
local auto_record = {
    key='55555:0', item_id=55555, suffix_id=0, max_charges=nil, max_stack=20,
    availability={[0]=20}, aux_quantity=20, quality=2, texture='x',
    name='Disenchant Test Shoulders', unit_vendor_price=29300,
    itemstring='item:55555:0:0:0:0:0:0:0:0'
}
for i = 1, 20 do auto_record.availability[i] = 0 end
post_env.selected_item = auto_record
post_env.set_bid_selection()
post_env.set_buyout_selection()
hist.commit(hist.new_snapshot({'55555:0'}))
post_env.stack_size_slider:SetMinMaxValues(1, 20)
post_env.stack_size_slider:SetValue(1)
post_env.stack_count_slider:SetValue(1)
post_env.duration_dropdown.selectedValue = 2
post_env.auto_select_price()
assert(post_env.get_unit_start_price() == 40096 and post_env.get_unit_buyout_price() == 44061,
    'Post auto-price did not apply the deposit-risk floor')
assert(not post_env.get_bid_selection() and not post_env.get_buyout_selection(),
    'automatic pricing must not select a competitor row')
post_env.update_item_configuration()
local auto_label = post_env.profit:GetText() or ''
assert(auto_label:find('risk-adjusted', 1, true) and auto_label:find('Disenchanting may be better', 1, true),
    'Post panel lost the auto-price risk/origin warning: ' .. auto_label)
post_env.post_auctions()
assert(H.popup and H.popup.which == 'EASYAH_POST_RISK',
    'a trial auto price must require confirmation before posting')
StaticPopupDialogs.EASYAH_POST_RISK.OnCancel()
H.popup = nil
local one_stack_buyout = post_env.get_unit_buyout_price()
post_env.stack_size_slider:SetValue(20)
assert(abs(post_env.get_unit_buyout_price() - one_stack_buyout) > 0.0001,
    'changing stack size must recalculate the automatic risk-adjusted price')
post_env.stack_size_slider:SetValue(1)
assert(post_env.get_unit_buyout_price() == 44061,
    'returning to a one-item stack must restore the risk-adjusted price')
post_env.selected_item = nil

H.ah_close()
assert(H.ah_closed and not EasyAH.get_tab() and not EasyAH.frame:IsShown() and not H.tab_showing)
H.ah_show()
assert(AuctionFrame.numTabs == 4 and EasyAH.get_tab().name == 'Search')
for _, msg in ipairs(H.chat) do
    assert(not msg:find('Tab open error', 1, true) and not msg:find('Tab close error', 1, true), msg)
end

print('\n=== 13. Cyrillic auction search ===')
H.items[36913] = {name='Слиток саронита', quality=1, ilvl=80, req=0,
    class='Trade Goods', subclass='Metal & Stone', stack=20, equip='', tex='x', price=12500}
H.ah_data = {H.make_auction(36913, 20, 3691300, 3691300, 'Seller', 4)}
H.ah.total = 1
EasyAH.set_tab(1)
search_env.set_filter('Ñëèòîê ñàðîíèòà')
assert(search_env.search_box:GetText() == 'Слиток саронита', 'search box did not repair the encoded input')
search_env.execute()
assert(search_env.current_search().active, 'auction search did not start')
H.run(5)
local cyrillic_search = search_env.current_search()
assert(cyrillic_search.records and #cyrillic_search.records == 1,
    'Cyrillic search returned ' .. tostring(cyrillic_search.records and #cyrillic_search.records))
assert(cyrillic_search.records[1].name == 'Слиток саронита', 'Cyrillic search returned the wrong item')

print('\n=== 14. Localized filter-only auction search ===')
-- Match the real 3.3.5a query reported by the debug log. The native
-- Blizzard browse API receives an empty string, not nil, for no name.
H.classes[1] = 'оружие'
H.subclasses[1] = {}
for i = 1, 14 do H.subclasses[1][i] = 'Subclass' .. i end
H.subclasses[1][15] = 'арбалеты'
_G.GetAuctionItemClasses = function() return unpack(H.classes) end
_G.GetAuctionItemSubClasses = function(i) return unpack(H.subclasses[i] or {}) end
_G.ITEM_QUALITY3_DESC = 'редкое'
H.items[99001] = {name='Тестовый арбалет', quality=3, ilvl=187, req=78,
    class='оружие', subclass='арбалеты', stack=1, equip='INVTYPE_RANGEDRIGHT', tex='x', price=100}
H.ah_data = {H.make_auction(99001, 1, 1000, 2000, 'Seller', 4)}
search_env.set_filter('78/80/оружие/арбалеты/редкое')
search_env.execute()
H.run(5)
assert(H.last_query.name == '', 'filter-only searches must send an empty name string, not nil')
assert(H.last_query.minLevel == 78 and H.last_query.maxLevel == 80
    and H.last_query.class == 1 and H.last_query.subclass == 15
    and H.last_query.quality == 3 and H.last_query.page == 0, 'filter-only query changed the requested filters')
assert(#search_env.current_search().records == 1, 'matching auction was not displayed')
-- A legitimate empty server response should be visible, not look like
-- the search was ignored because the panel switched back to Saved.
H.ah_data = {}
search_env.execute()
H.run(5)
local empty = search_env.current_search()
assert(not empty.active and #empty.records == 0, 'empty search did not complete')
assert(search_env.frame.results:IsShown() and empty.status_bar.text:GetText() == 'Results: 0',
    'zero-result search must remain on the Results panel')

H.ah_close()
assert(#H.errors == 0, H.errors[1])
print('\n=== ALL TESTS PASSED SUCCESSFULLY! ===\n')
