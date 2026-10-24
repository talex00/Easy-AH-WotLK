G = lua.globals()
FAILURES = [load_errors]
def step(name, code):
    ok, err = traceback(lua.eval('function() ' + code + ' end'))
    if not ok:
        FAILURES[0] += 1
        print('STEP ERROR', name, '\n', err)
def ev(code):
    return lua.eval('function() ' + code + ' end')()
def report(label):
    errs = list(H.errors.values()) if H.errors else []
    FAILURES[0] += len(errs)
    print('==', label, 'errors:', len(errs))
    for e in errs[:6]:
        print('  ERR', e[:1800])
    lua.eval('function() for k in pairs(HARNESS.errors) do HARNESS.errors[k] = nil end end')()
def chat(n=5):
    c = list(H.chat.values())
    for m in c[-n:]:
        print('  CHAT', m)
    lua.eval('function() for k in pairs(HARNESS.chat) do HARNESS.chat[k] = nil end end')()
step('addon_loaded', "HARNESS.fire('ADDON_LOADED', 'EasyAH')")
step('login', "HARNESS.fire('PLAYER_LOGIN'); HARNESS.fire('PLAYER_ENTERING_WORLD'); HARNESS.fire('VARIABLES_LOADED')")
step('frames', "HARNESS.run(1)")
report('login'); chat()
# module access through the private registry
step('mods', """
for i = 1, 20 do local n, v = debug.getupvalue(EasyAH_module, i); if n == 'environments' then MOD = v end end
assert(MOD, 'no module registry')
""")
step('ah_show', "HARNESS.ah_show(); HARNESS.run(2)")
report('ah_show'); chat()
print('easyah frame shown:', ev("return easyah_frame:IsVisible()"), 'blizzard frame shown:', ev("return AuctionFrame:IsShown()"), 'tab showing:', ev("return HARNESS.tab_showing"))
# --- search
step('search', """
local s = MOD['EasyAH.tabs.search']
s.set_filter('linen cloth')
s.execute(nil, false)
HARNESS.run(5)
""")
report('search'); chat()
print('queries sent:', ev("return HARNESS.query_count"), 'last query name:', ev("return HARNESS.last_query and HARNESS.last_query.name"))
print('search results:', ev("""
local s = MOD['EasyAH.tabs.search']
local n = 0
local search = s.current_search and s.current_search() or nil
for k, v in pairs(s) do end
return tostring(search)
"""))
# --- filters
step('filters', """
local f = MOD['EasyAH.util.filter']
local tests = {'linen cloth/exact', 'armor/cloth/wrist', 'trade goods/cloth', 'left/24h', 'left/48h', 'left/8h', '70/80', 'disenchant-percent/50', 'isgear', 'item/linen cloth', 'price/1g', 'or/isgear/utilizable', 'uncommon/armor'}
for _, t in ipairs(tests) do
  local q, sugg, err = f.query(t)
  HARNESS.chat[#HARNESS.chat + 1] = 'FILTER ' .. t .. ' -> ' .. (q and ('ok bq=' .. tostring(q.blizzard_query.class) .. '/' .. tostring(q.blizzard_query.subclass) .. '/' .. tostring(q.blizzard_query.slot) .. ' lvl ' .. tostring(q.blizzard_query.min_level) .. '-' .. tostring(q.blizzard_query.max_level) .. ' ' .. tostring(q.prettified)) or ('ERR ' .. tostring(err)))
end
""")
report('filters'); chat(20)
print('search records:', ev("local s = MOD['EasyAH.tabs.search'].current_search(); local n = 0; for _ in pairs(s.records) do n = n + 1 end; return n .. ' status=' .. tostring(s.status_bar.text and s.status_bar.text:GetText())"))
# second search with class/subclass/slot (armor/cloth/wrist)
step('search2', """
local s = MOD['EasyAH.tabs.search']
s.set_filter('armor/cloth/wrist')
s.execute(nil, false)
HARNESS.run(5)
""")
report('search2'); chat()
print('last query:', ev("local q = HARNESS.last_query; return q and (tostring(q.name) .. ' class=' .. tostring(q.class) .. ' sub=' .. tostring(q.subclass) .. ' inv=' .. tostring(q.invType)) "))
# filter form: dropdown click handlers (3.3.5a signature)
step('dropdowns', """
local s = MOD['EasyAH.tabs.search']
s.clear_form()
assert(HARNESS.dropdown_click(s.class_dropdown, 2), 'class click')
assert(s.blizzard_query.class == 2, 'class not selected')
assert(HARNESS.dropdown_click(s.subclass_dropdown, 2), 'subclass click')
assert(s.blizzard_query.subclass == 2, 'subclass not selected')
assert(HARNESS.dropdown_click(s.slot_dropdown, 4), 'slot click')
assert(s.blizzard_query.slot == 4, 'slot not selected')
assert(HARNESS.dropdown_click(s.quality_dropdown, 2), 'quality click')
s.export_filter_string()
HARNESS.chat[#HARNESS.chat + 1] = 'FORM -> ' .. tostring(s.search_box:GetText()) .. ' slot text=' .. tostring(s.slot_dropdown.__ddtext)
""")
report('dropdowns'); chat()
# --- post tab
step('post_tab', """
MOD['EasyAH'].set_tab(2)
HARNESS.run(2)
""")
report('post_tab'); chat()
step('post_select', """
local p = MOD['EasyAH.tabs.post']
p.select_item('2589:0')
HARNESS.run(6)
""")
report('post_select'); chat(8)
print('post state:', ev("local p = MOD['EasyAH.tabs.post']; local s = p.selected_item; return s and (tostring(s.key) .. ' stack=' .. tostring(p.stack_size_slider:GetValue()) .. ' count=' .. tostring(p.stack_count_slider:GetValue())) or 'none'"))
step('post_set_price', """
local p = MOD['EasyAH.tabs.post']
-- typing fires OnChar (SetText alone does not)
p.unit_start_price_input:SetText('9s')
p.unit_start_price_input:GetScript('OnChar')(p.unit_start_price_input, 's')
p.unit_start_price_input:ClearFocus()
p.unit_buyout_price_input:SetText('12s')
p.unit_buyout_price_input:GetScript('OnChar')(p.unit_buyout_price_input, 's')
p.unit_buyout_price_input:ClearFocus()
p.stack_size_slider:SetValue(5)
HARNESS.run(1)
p.stack_count_slider:SetValue(3)
HARNESS.run(1)
HARNESS.chat[#HARNESS.chat + 1] = 'PRICES start=' .. tostring(p.get_unit_start_price()) .. ' buyout=' .. tostring(p.get_unit_buyout_price()) .. ' size=' .. p.stack_size_slider:GetValue() .. ' count=' .. p.stack_count_slider:GetValue() .. ' dur=' .. tostring(UIDropDownMenu_GetSelectedValue(p.duration_dropdown)) .. ' deposit=' .. tostring(p.deposit and p.deposit:GetText())
""")
report('post_set_price'); chat()
step('post_go', """
HARNESS.auto_accept_popup = true
local p = MOD['EasyAH.tabs.post']
p.post_auctions()
HARNESS.run(30)
""")
report('post_go'); chat(10)
print('started auctions:', ev("""local r = {} for _, a in ipairs(HARNESS.started or {}) do tinsert(r, a.id .. 'x' .. a.stack .. ' bid=' .. a.bid .. ' bo=' .. a.buyout .. ' dur=' .. a.duration .. ' n=' .. a.num) end return table.concat(r, '; ')"""))
print('bags after:', ev("""local r = {} for slot = 1, 16 do local s = HARNESS.bags[0][slot]; if s then tinsert(r, slot .. ':' .. s.id .. 'x' .. s.count) end end return table.concat(r, ' ')"""))
# --- automatic pricing: starting price 0
step('post_auto', """
local p = MOD['EasyAH.tabs.post']
p.select_item('2589:0')
HARNESS.run(3)
p.set_unit_start_price(0)
p.set_unit_buyout_price(0)
p.stack_size_slider:SetValue(4)
HARNESS.run(1)
p.stack_count_slider:SetValue(1)
HARNESS.run(1)
local before = #(HARNESS.started or {})
p.post_auctions()
HARNESS.run(30)
local a = HARNESS.started[#HARNESS.started]
HARNESS.chat[#HARNESS.chat + 1] = 'auto price posted: ' .. (#HARNESS.started - before) .. ' -> ' .. a.id .. 'x' .. a.stack .. ' bid=' .. a.bid .. ' bo=' .. a.buyout .. ' dur=' .. a.duration
assert(#HARNESS.started - before == 1 and a.stack == 4 and a.bid >= 1 and a.buyout >= a.bid, 'automatic price post failed')
""")
report('post_auto'); chat(4)
# --- auctions tab: 60 own auctions, one sold
step('owner_setup', """
local l = {}
for i = 1, 60 do tinsert(l, HARNESS.make_auction(2589, 5, 58, 64, 'Tester', 3)) end
l[2].sale = 1; l[2].high_bid = 64; l[2].high_bidder = 'Buyer'
HARNESS.auction_lists.owner = l
MOD['EasyAH'].set_tab(3)
HARNESS.run(5)
""")
report('auctions_tab'); chat()
print('owner records:', ev("local a = MOD['EasyAH.tabs.auctions']; return #a.auction_records .. ' status=' .. tostring(a.status_bar.text and a.status_bar.text:GetText())"))
print('sold time-left text:', ev("local g = MOD['EasyAH.gui.auction_listing']; local a = MOD['EasyAH.tabs.auctions']; for _, r in ipairs(a.auction_records) do if r.sale_status == 1 then return g.time_left_text(r) .. ' dur=' .. tostring(r.duration) .. ' delivery=' .. tostring(r.delivery_time) end end return 'no sold record'"))
step('cancel', """
local a = MOD['EasyAH.tabs.auctions']
local rec
for _, r in ipairs(a.auction_records) do if r.sale_status == 1 then rec = r end end
a.listing:SetSelectedRecord(rec)
HARNESS.run(3)
HARNESS.chat[#HARNESS.chat + 1] = 'cancel enabled for sold: ' .. tostring(a.cancel_button:IsEnabled())
local rec2 = a.auction_records[5]
a.listing:SetSelectedRecord(rec2)
HARNESS.run(3)
HARNESS.chat[#HARNESS.chat + 1] = 'cancel enabled for normal: ' .. tostring(a.cancel_button:IsEnabled())
a.cancel_button:Click()
HARNESS.run(3)
HARNESS.chat[#HARNESS.chat + 1] = 'owner auctions left: ' .. #HARNESS.auction_lists.owner
""")
report('cancel'); chat()
# --- bids tab
step('bids', """
HARNESS.auction_lists.bidder = {HARNESS.make_auction(33470, 20, 20000, 25000, 'Seller1', 4, 21000, nil)}
MOD['EasyAH'].set_tab(4)
HARNESS.run(5)
""")
report('bids'); chat()
print('bid records:', ev("local b = MOD['EasyAH.tabs.bids']; return #b.auction_records"))
# --- tooltip
step('tooltip', """
GameTooltip:SetOwner(UIParent, 'ANCHOR_NONE')
GameTooltip:SetBagItem(0, 3)
local lines = {}
for i = 1, GameTooltip:NumLines() do tinsert(lines, tostring(_G['GameTooltipTextLeft' .. i]:GetText()) .. ' | ' .. tostring(_G['GameTooltipTextRight' .. i]:GetText())) end
HARNESS.chat[#HARNESS.chat + 1] = 'TOOLTIP: ' .. table.concat(lines, ' // ')
GameTooltip:SetOwner(UIParent, 'ANCHOR_NONE')
GameTooltip:SetHyperlink('item:39682:0:0:0:0:0:0:0')
local lines = {}
for i = 1, GameTooltip:NumLines() do tinsert(lines, tostring(_G['GameTooltipTextLeft' .. i]:GetText()) .. ' | ' .. tostring(_G['GameTooltipTextRight' .. i]:GetText())) end
HARNESS.chat[#HARNESS.chat + 1] = 'TOOLTIP2: ' .. table.concat(lines, ' // ')
""")
report('tooltip'); chat()
# --- disenchant
step('disenchant', """
local d = MOD['EasyAH.core.disenchant']
local function show(slot, q, lvl, id)
  local dist = d.distribution(slot, q, lvl, id)
  local parts = {}
  for _, e in ipairs(dist or {}) do tinsert(parts, tostring(e.item_id) .. ':' .. tostring(e.min_quantity) .. '-' .. tostring(e.max_quantity) .. '@' .. tostring(e.probability)) end
  HARNESS.chat[#HARNESS.chat + 1] = 'DE ' .. slot .. ' q' .. q .. ' lvl' .. lvl .. ' -> ' .. table.concat(parts, ', ') .. ' value=' .. tostring((d.value(slot, q, lvl, id)))
end
show('INVTYPE_WRIST', 2, 80, 39682)
show('INVTYPE_HAND', 3, 78, 44323)
show('INVTYPE_WEAPON', 4, 80, nil)
show('INVTYPE_CHEST', 2, 25, nil)
""")
report('disenchant'); chat()
# --- settings panel + icon click forwarding
step('settings', """
local st = MOD['EasyAH.tabs.settings']
st.show()
HARNESS.run(2)
st.hide()
HARNESS.run(1)
""")
report('settings'); chat()
step('icon_click', """
MOD['EasyAH'].set_tab(3)
HARNESS.run(3)
local a = MOD['EasyAH.tabs.auctions']
local rt = a.listing
local clicked
for _, row in ipairs(rt.rows or {}) do
  if row.record and row.cells and row.cells[1] and row.cells[1].iconBtn then
    row.cells[1].iconBtn:GetScript('OnClick')(row.cells[1].iconBtn, 'LeftButton')
    clicked = row.record
    break
  end
end
HARNESS.chat[#HARNESS.chat + 1] = 'icon click selected row: ' .. tostring(clicked ~= nil and rt.selected == clicked)
""")
report('icon_click'); chat()
# --- slash
step('slash', """
SlashCmdList.EAH('')
SlashCmdList.EAH('help')
SlashCmdList.EAH('scale 1')
""")
report('slash'); chat(8)
# --- close
step('close', "HARNESS.ah_close(); HARNESS.run(2)")
report('close'); chat()
print('frame visible after close:', ev("return easyah_frame:IsVisible()"))
print('unknown globals:', sorted(k for k in H.unknown_globals.keys())[:80])
print('unknown methods:', sorted(k for k in H.unknown_methods.keys())[:80])
print('TOTAL FAILURES:', FAILURES[0])
sys.exit(1 if FAILURES[0] else 0)
