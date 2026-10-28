-- Standalone test runner for Easy-AH-WotLK improvements
local base_dir = '/home/alex/Documents/Easy-AH-WotLK/'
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

print('\n=== ALL TESTS PASSED SUCCESSFULLY! ===\n')
