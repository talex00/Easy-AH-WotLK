EasyAH_module 'EasyAH.tabs.search'

local T = require 'T'
local EasyAH = require 'EasyAH'
local info = require 'EasyAH.util.info'
local completion = require 'EasyAH.util.completion'
local filter_util = require 'EasyAH.util.filter'
local scan = require 'EasyAH.core.scan'
local gui = require 'EasyAH.gui'
local listing = require 'EasyAH.gui.listing'
local auction_listing = require 'EasyAH.gui.auction_listing'

local FILTER_SPACING = 28

local function hint(button, text)
    button:SetScript('OnEnter', function(self)
        GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
        GameTooltip:SetText(text, 1, .82, 0, true)
        GameTooltip:Show()
    end)
    button:SetScript('OnLeave', function() GameTooltip:Hide() end)
end

frame = CreateFrame('Frame', nil, EasyAH.frame)
frame:SetAllPoints()
frame:SetScript('OnUpdate', on_update)
frame:Hide()

frame.filter = gui.panel(frame)
frame.filter:SetAllPoints(EasyAH.frame.content)

frame.results = gui.panel(frame)
frame.results:SetAllPoints(EasyAH.frame.content)

frame.saved = CreateFrame('Frame', nil, frame)
frame.saved:SetAllPoints(EasyAH.frame.content)

frame.saved.favorite = gui.panel(frame.saved)
frame.saved.favorite:SetWidth(393)
frame.saved.favorite:SetPoint('TOPLEFT', 0, 0)
frame.saved.favorite:SetPoint('BOTTOMLEFT', 0, 0)

frame.saved.recent = gui.panel(frame.saved)
frame.saved.recent:SetWidth(364.5)
frame.saved.recent:SetPoint('TOPRIGHT', 0, 0)
frame.saved.recent:SetPoint('BOTTOMRIGHT', 0, 0)
do
    local btn = gui.button(frame, gui.font_size.medium)
    btn:SetPoint('TOPLEFT', 8, -8)
    btn:SetWidth(26)
    btn:SetHeight(25)
    btn:SetText('<')
    btn:SetScript('OnClick', previous_search)
    previous_button = btn
end
do
    local btn = gui.button(frame, gui.font_size.medium)
    btn:SetPoint('LEFT', previous_button, 'RIGHT', 4, 0)
    btn:SetWidth(26)
    btn:SetHeight(25)
    btn:SetText('>')
    btn:SetScript('OnClick', next_search)
    next_button = btn
end
-- Range/Real-Time toggle removed for simplicity: the search box + Search
-- button now always scan. A single filter runs in real-time mode; several
-- ;-separated filters (multi-filter) automatically run a full scan across
-- all pages, since real-time mode can't combine multiple queries.
do
    local btn = gui.button(frame)
    btn:SetHeight(25)
    btn:SetPoint('TOPRIGHT', -8, -8)
    btn:SetText('Search')
    btn:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
    btn:SetScript('OnClick', function(self, button)
        if button == 'RightButton' then
            set_filter(current_search().filter_string)
        end
        execute()
    end)
    start_button = btn
end
do
    local btn = gui.button(frame)
    btn:SetHeight(25)
    btn:SetPoint('TOPRIGHT', -8, -8)
    btn:SetText('Pause')
    btn:SetScript('OnClick', function()
        scan.abort(search_scan_id)
    end)
    stop_button = btn
end
do
    local btn = gui.button(frame)
    btn:SetHeight(24)
    btn:SetWidth(80)
    btn:SetPoint('BOTTOMRIGHT', EasyAH.frame.content, 'TOPRIGHT', -4, 8)
    btn:SetText('GetAll')
    btn:SetScript('OnClick', function()
        start_getall_scan()
    end)
    btn:SetScript('OnEnter', function(self)
        GameTooltip:SetOwner(self, 'ANCHOR_BOTTOMRIGHT')
        GameTooltip:SetText('Full auction scan', 1, .82, 0)
        GameTooltip:AddLine('One request every 15 minutes.', 1, 1, 1)
        local available, reason = scan.can_get_all()
        if available then
            GameTooltip:AddLine('Ready', 0, 1, 0)
        else
            GameTooltip:AddLine(reason, 1, 0, 0)
        end
        GameTooltip:Show()
    end)
    btn:SetScript('OnLeave', function() GameTooltip:Hide() end)
    getall_button = btn
end
do
    local btn = gui.button(frame)
    btn:SetHeight(25)
    btn:SetPoint('RIGHT', start_button, 'LEFT', -4, 0)
    btn:SetText('Resume')
    btn:SetScript('OnClick', function()
        execute(true)
    end)
    resume_button = btn
end
do
	local editbox = gui.editbox(frame)
	editbox:EnableMouse(1)
	editbox:SetPoint('LEFT', next_button, 'RIGHT', 4, 0)
	editbox:SetPoint('RIGHT', resume_button, 'LEFT', -4, 0)
	editbox.formatter = function(str)
		local queries = filter_util.queries(str)
		return queries and EasyAH.join(EasyAH.map(EasyAH.copy(queries), function(query) return query.prettified end), ';') or EasyAH.color.red(str)
	end
	editbox.complete = completion.complete_filter
    editbox.escape = function(self) self:SetText(current_search().filter_string or '') end
	editbox:SetHeight(25)
	editbox.char = function(self)
		self:complete()
	end
	editbox:SetScript('OnTabPressed', function(self)
        self:HighlightText(0, 0)
	end)
	-- callbacks now receive the editbox; execute(resume, real_time) must not get it
	editbox.enter = function() execute() end
	search_box = editbox
end
do
    gui.horizontal_line(frame, -40)
end
do
    local btn = gui.button(frame)
    btn:SetPoint('BOTTOMLEFT', EasyAH.frame.content, 'TOPLEFT', 4, 8)
    btn:SetWidth(94)
    btn:SetText('Results')
    btn:SetScript('OnClick', function() set_subtab(RESULTS) end)
    search_results_button = btn
end
do
    local btn = gui.button(frame)
    btn:SetPoint('TOPLEFT', search_results_button, 'TOPRIGHT', 5, 0)
    btn:SetWidth(94)
    btn:SetText('Saved')
    btn:SetScript('OnClick', function() set_subtab(SAVED) end)
    saved_searches_button = btn
end
do
    local btn = gui.button(frame)
    btn:SetPoint('TOPLEFT', saved_searches_button, 'TOPRIGHT', 5, 0)
    btn:SetWidth(94)
    btn:SetText('Filters')
    btn:SetScript('OnClick', function() set_subtab(FILTER) end)
    new_filter_button = btn
end
do
    local frame = CreateFrame('Frame', nil, frame)
    frame:SetWidth(390)
    frame:SetHeight(25)
    frame:SetPoint('TOPLEFT', EasyAH.frame.content, 'BOTTOMLEFT', 8, -6)
    status_bar_frame = frame
end
do
    local btn = gui.button(frame.results)
    btn:SetPoint('TOPRIGHT', EasyAH.frame.content, 'BOTTOMRIGHT', -178, -6)
    btn:SetText('Bid')
    btn:Disable()
    bid_button = btn
end
do
    local btn = gui.button(frame.results)
    btn:SetPoint('TOPLEFT', bid_button, 'TOPRIGHT', 5, 0)
    btn:SetText('Buyout')
    btn:Disable()
    buyout_button = btn
end
do
    local btn = gui.button(frame.results)
    btn:SetPoint('TOPLEFT', buyout_button, 'TOPRIGHT', 5, 0)
    btn:SetText('Clear')
    btn:SetScript('OnClick', function()
        while tremove(current_search().records) do end
        current_search().table:SetDatabase()
    end)
end
do
    local btn = gui.button(frame.saved)
    btn:SetPoint('TOPRIGHT', EasyAH.frame.content, 'BOTTOMRIGHT', -8, -6)
    btn:SetText('Favorite')
    btn:SetScript('OnClick', function()
        add_favorite(search_box:GetText())
    end)
end
do
    local btn2 = gui.button(frame.filter)
    btn2:SetPoint('TOPRIGHT', EasyAH.frame.content, 'BOTTOMRIGHT', -178, -6)
    btn2:SetText('Replace')
    hint(btn2, 'Replace the search text with this filter.')
    btn2:SetScript('OnClick', export_filter_string)

    local btn2b = gui.button(frame.filter)
    btn2b:SetPoint('LEFT', btn2, 'RIGHT', 5, 0)
    btn2b:SetText('Append')
    hint(btn2b, 'Add this filter to the current search.')
    btn2b:SetScript('OnClick', function()
        add_filter(get_filter_builder_query())
        clear_form()
    end)

    local btn3 = gui.button(frame.filter)
    btn3:SetPoint('LEFT', btn2b, 'RIGHT', 5, 0)
    btn3:SetText('Load')
    hint(btn3, 'Edit the first filter from the search box.')
    btn3:SetScript('OnClick', import_filter_string)
end
do
    local editbox = gui.editbox(frame.filter)
    editbox.complete_item = completion.complete(function() return EasyAH.account_data.auctionable_items end)
    editbox:SetPoint('TOPLEFT', 14, -FILTER_SPACING)
    editbox:SetWidth(260)
    editbox.char = function(self)
        if blizzard_query.exact then
            self:complete_item()
        end
    end
    editbox:SetScript('OnTabPressed', function()
	    if blizzard_query.exact then
		    return
	    end
        if IsShiftKeyDown() then
            max_level_input:SetFocus()
        else
            min_level_input:SetFocus()
        end
    end)
    editbox.change = update_form
    editbox.enter = function() editbox:ClearFocus() end
    local label = gui.label(editbox, gui.font_size.small)
    label:SetPoint('BOTTOMLEFT', editbox, 'TOPLEFT', -2, 1)
    label:SetText('Name')
    name_input = editbox
end
do
    local checkbox = gui.checkbox(frame.filter)
    checkbox:SetPoint('TOPLEFT', name_input, 'TOPRIGHT', 16, 0)
    checkbox:SetScript('OnClick', update_form)
    local label = gui.label(checkbox, gui.font_size.small)
    label:SetPoint('BOTTOMLEFT', checkbox, 'TOPLEFT', -2, 1)
    label:SetText('Exact')
    exact_checkbox = checkbox
end
do
    local editbox = gui.editbox(frame.filter)
    editbox:SetPoint('TOPLEFT', name_input, 'BOTTOMLEFT', 0, -FILTER_SPACING)
    editbox:SetWidth(125)
    editbox:SetAlignment('CENTER')
    editbox:SetNumeric(true)
    editbox:SetScript('OnTabPressed', function()
        if IsShiftKeyDown() then
            name_input:SetFocus()
        else
            max_level_input:SetFocus()
        end
    end)
    editbox.enter = function() editbox:ClearFocus() end
    editbox.change = function(self)
	    local valid_level = valid_level(self:GetText())
	    if tostring(valid_level) ~= self:GetText() then
		    self:SetText(valid_level or '')
	    end
	    update_form()
    end
    local label = gui.label(editbox, gui.font_size.small)
    label:SetPoint('BOTTOMLEFT', editbox, 'TOPLEFT', -2, 1)
    label:SetText('Level')
    min_level_input = editbox
end
do
    local editbox = gui.editbox(frame.filter)
    editbox:SetPoint('TOPLEFT', min_level_input, 'TOPRIGHT', 10, 0)
    editbox:SetWidth(125)
    editbox:SetAlignment('CENTER')
    editbox:SetNumeric(true)
    editbox:SetScript('OnTabPressed', function()
        if IsShiftKeyDown() then
            min_level_input:SetFocus()
        else
            name_input:SetFocus()
        end
    end)
    editbox.enter = function() editbox:ClearFocus() end
    editbox.change = function(self)
	    local valid_level = valid_level(self:GetText())
	    if tostring(valid_level) ~= self:GetText() then
		    self:SetText(valid_level or '')
	    end
	    update_form()
    end
    local label = gui.label(editbox, gui.font_size.medium)
    label:SetPoint('RIGHT', editbox, 'LEFT', -3, 0)
    label:SetText('-')
    max_level_input = editbox
end
do
    local checkbox = gui.checkbox(frame.filter)
    checkbox:SetPoint('TOPLEFT', max_level_input, 'TOPRIGHT', 16, 0)
    checkbox:SetScript('OnClick', update_form)
    local label = gui.label(checkbox, gui.font_size.small)
    label:SetPoint('BOTTOMLEFT', checkbox, 'TOPLEFT', -2, 1)
    label:SetText('Usable')
    usable_checkbox = checkbox
end
do
    local btn = gui.button(frame.filter, gui.font_size.small)
    btn:SetPoint('TOPLEFT', 410, -FILTER_SPACING)
    btn:SetWidth(145)
    btn:SetHeight(24)
    btn:SetText('Glyphs')
    btn:SetScript('OnClick', function()
        select_glyphs()
    end)
    glyph_button = btn
end
do
    local btn = gui.button(frame.filter, gui.font_size.small)
    btn:SetPoint('TOPLEFT', glyph_button, 'TOPRIGHT', 10, 0)
    btn:SetWidth(145)
    btn:SetHeight(24)
    btn:SetText('Gems')
    btn:SetScript('OnClick', function()
        select_gems()
    end)
    gem_button = btn
end
do
    local editbox = gui.editbox(frame.filter)
    editbox:SetPoint('TOPLEFT', glyph_button, 'BOTTOMLEFT', 0, -FILTER_SPACING)
    editbox:SetWidth(145)
    editbox:SetAlignment('CENTER')
    editbox:SetNumeric(true)
    editbox.enter = function() editbox:ClearFocus() end
    editbox.change = function(self)
	    local valid = valid_ilvl(self:GetText())
	    if tostring(valid) ~= self:GetText() then
		    self:SetText(valid or '')
	    end
	    update_form()
    end
    local label = gui.label(editbox, gui.font_size.small)
    label:SetPoint('BOTTOMLEFT', editbox, 'TOPLEFT', -2, 1)
    label:SetText('Item level')
    min_ilvl_input = editbox
end
do
    local editbox = gui.editbox(frame.filter)
    editbox:SetPoint('TOPLEFT', min_ilvl_input, 'TOPRIGHT', 10, 0)
    editbox:SetWidth(145)
    editbox:SetAlignment('CENTER')
    editbox:SetNumeric(true)
    editbox.enter = function() editbox:ClearFocus() end
    editbox.change = function(self)
	    local valid = valid_ilvl(self:GetText())
	    if tostring(valid) ~= self:GetText() then
		    self:SetText(valid or '')
	    end
	    update_form()
    end
    local label = gui.label(editbox, gui.font_size.medium)
    label:SetPoint('RIGHT', editbox, 'LEFT', -3, 0)
    label:SetText('-')
    max_ilvl_input = editbox
end
do
    local dropdown = gui.dropdown(frame.filter)
    class_dropdown = dropdown
    dropdown:SetPoint('TOPLEFT', min_level_input, 'BOTTOMLEFT', 0, 5 - FILTER_SPACING)
    dropdown:SetWidth(300)
    local label = gui.label(dropdown, gui.font_size.small)
    label:SetPoint('BOTTOMLEFT', dropdown, 'TOPLEFT', -2, -3)
    label:SetText('Class')
    UIDropDownMenu_Initialize(dropdown, initialize_class_dropdown)
    dropdown:SetScript('OnShow', function(self)
        UIDropDownMenu_Initialize(self, initialize_class_dropdown)
    end)
end
do
    local dropdown = gui.dropdown(frame.filter)
    subclass_dropdown = dropdown
    dropdown:SetPoint('TOPLEFT', class_dropdown, 'BOTTOMLEFT', 0, 10 - FILTER_SPACING)
    dropdown:SetWidth(300)
    local label = gui.label(dropdown, gui.font_size.small)
    label:SetPoint('BOTTOMLEFT', dropdown, 'TOPLEFT', -2, -3)
    label:SetText('Subclass')
    UIDropDownMenu_Initialize(dropdown, initialize_subclass_dropdown)
    dropdown:SetScript('OnShow', function(self)
        UIDropDownMenu_Initialize(self, initialize_subclass_dropdown)
    end)
end
do
    local dropdown = gui.dropdown(frame.filter)
    slot_dropdown = dropdown
    dropdown:SetPoint('TOPLEFT', min_ilvl_input, 'BOTTOMLEFT', 0, 5 - FILTER_SPACING)
    dropdown:SetWidth(300)
    local label = gui.label(dropdown, gui.font_size.small)
    label:SetPoint('BOTTOMLEFT', dropdown, 'TOPLEFT', -2, -3)
    label:SetText('Slot')
    UIDropDownMenu_Initialize(dropdown, initialize_slot_dropdown)
    dropdown:SetScript('OnShow', function(self)
        UIDropDownMenu_Initialize(self, initialize_slot_dropdown)
    end)
end
do
    local dropdown = gui.dropdown(frame.filter)
    quality_dropdown = dropdown
    dropdown:SetPoint('TOPLEFT', slot_dropdown, 'BOTTOMLEFT', 0, 10 - FILTER_SPACING)
    dropdown:SetWidth(300)
    local label = gui.label(dropdown, gui.font_size.small)
    label:SetPoint('BOTTOMLEFT', dropdown, 'TOPLEFT', -2, -3)
    label:SetText('Min Quality')
    UIDropDownMenu_Initialize(dropdown, initialize_quality_dropdown)
    dropdown:SetScript('OnShow', function(self)
        UIDropDownMenu_Initialize(self, initialize_quality_dropdown)
    end)
end
-- The advanced "post filter" builder (Component dropdown + live preview) was
-- removed: the left-side fields already fully build the filter and show it
-- in the search box via Export/Add, so the extra panel was redundant.

status_bars = {}
tables = {}
for _ = 1, 5 do
    local status_bar = gui.status_bar(frame)
    status_bar:SetAllPoints(status_bar_frame)
    status_bar:Hide()
    tinsert(status_bars, status_bar)

    local table = auction_listing.new(frame.results, 12, auction_listing.search_columns)
    table:SetHandler('OnClick', function(row, button)
	    if IsAltKeyDown() then
		    if current_search().table:GetSelection().record == row.record then
			    if button == 'LeftButton' then
	                buyout_button:Click()
	            elseif button == 'RightButton' then
	                bid_button:Click()
			    end
		    end
	    elseif button == 'RightButton' then
	        EasyAH.set_tab(1)
		    local item_info = info.item(row.record.item_id)
		    if item_info then set_filter(strlower(item_info.name) .. '/exact') end
		    execute(nil, false)
	    end
    end)
    table:SetHandler('OnSelectionChanged', function(rt, datum)
	    bid_button:Disable()
        buyout_button:Disable()
        if not datum then return end
        find_auction(datum.record)
    end)
    table:Hide()
    tinsert(tables, table)
end

favorite_searches_listing = listing.new(frame.saved.favorite)
favorite_searches_listing:SetColInfo{{name='Auto', width=.13, align='CENTER'}, {name='Favorites', width=.87}}

recent_searches_listing = listing.new(frame.saved.recent)
recent_searches_listing:SetColInfo{{name='Recent', width=1}}

for listing in pairs(T.temp-T.set(favorite_searches_listing, recent_searches_listing)) do
	for k, v in pairs(handlers) do
		listing:SetHandler(k, v)
	end
end
