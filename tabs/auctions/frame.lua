EasyAH_module 'EasyAH.tabs.auctions'

local EasyAH = require 'EasyAH'
local info = require 'EasyAH.util.info'
local gui = require 'EasyAH.gui'
local auction_listing = require 'EasyAH.gui.auction_listing'
local search_tab = require 'EasyAH.tabs.search'

frame = CreateFrame('Frame', nil, EasyAH.frame)
frame:SetAllPoints()
frame:SetScript('OnUpdate', on_update)
frame:Hide()

frame.listing = gui.panel(frame)
frame.listing:SetPoint('TOP', frame, 'TOP', 0, -8)
frame.listing:SetPoint('BOTTOMLEFT', EasyAH.frame.content, 'BOTTOMLEFT', 0, 0)
frame.listing:SetPoint('BOTTOMRIGHT', EasyAH.frame.content, 'BOTTOMRIGHT', 0, 0)

listing = auction_listing.new(frame.listing, 16, auction_listing.auctions_columns)
listing:SetSort(1, 2, 3, 4, 5, 6, 7, 8)
listing:Reset()
listing:SetHandler('OnClick', function(row, button)
	if IsAltKeyDown() then
		local selection = listing:GetSelection()
		if selection and selection.record == row.record then
			cancel_button:Click()
		end
	elseif button == 'RightButton' then
		EasyAH.set_tab(1)
		local item_info = row.record and info.item(row.record.item_id)
		local name = item_info and item_info.name or row.record and row.record.name
		if not name then return end
		search_tab.set_filter(strlower(name) .. '/exact')
		search_tab.execute(nil, false)
	end
end)
listing:SetHandler('OnSelectionChanged', function(rt, datum)
    if not datum then return end
    find_auction(datum.record)
end)

do
	status_bar = gui.status_bar(frame)
    status_bar:SetWidth(238)
    status_bar:SetHeight(25)
    status_bar:SetPoint('TOPLEFT', EasyAH.frame.content, 'BOTTOMLEFT', 8, -6)
    status_bar:update_status(1, 1)
    status_bar:set_text('')
end
do
    local btn = gui.button(frame)
    btn:SetPoint('TOPRIGHT', EasyAH.frame.content, 'BOTTOMRIGHT', -420, -6)
    btn:SetWidth(80)
    btn:SetText('Cancel')
    btn:Disable()
    cancel_button = btn
end
do
    local btn = gui.button(frame)
    btn:SetPoint('TOPLEFT', cancel_button, 'TOPRIGHT', 5, 0)
    btn:SetWidth(80)
    btn:SetText('Refresh')
    btn:SetScript('OnClick', function()
        scan_auctions()
    end)
end
do
    local btn = gui.button(frame, gui.font_size.medium)
    btn:SetPoint('TOPLEFT', cancel_button, 'TOPRIGHT', 95, 0)
    btn:SetWidth(105)
    btn:SetText('Check prices')
    btn:SetScript('OnClick', function()
        check_undercuts()
    end)
    check_undercut_button = btn
end
do
    local btn = gui.button(frame, gui.font_size.medium)
    btn:SetPoint('TOPLEFT', check_undercut_button, 'TOPRIGHT', 5, 0)
    btn:SetWidth(132)
    btn:SetText('Cancel undercuts')
    btn:Disable()
    btn:SetScript('OnClick', function()
        cancel_undercuts()
    end)
    cancel_undercut_button = btn
end
do
    local btn = gui.button(frame)
    btn:SetPoint('TOPLEFT', cancel_undercut_button, 'TOPRIGHT', 5, 0)
    btn:SetWidth(70)
    btn:SetText('Sales')
    btn:SetScript('OnClick', function()
        require('EasyAH.core.sales').show_sales_window()
    end)
end
