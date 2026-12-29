EasyAH_module 'EasyAH.tabs.bids'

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

listing = auction_listing.new(frame.listing, 16, auction_listing.bids_columns)
listing:SetSort(1, 2, 3, 4, 5, 6, 7, 8)
listing:Reset()
listing:SetHandler('OnClick', function(row, button)
	if IsAltKeyDown() then
		local selection = listing:GetSelection()
		if selection and selection.record == row.record then
			if button == 'LeftButton' then
				buyout_button:Click()
			elseif button == 'RightButton' then
				bid_button:Click()
			end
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
    status_bar:SetWidth(390)
    status_bar:SetHeight(25)
    status_bar:SetPoint('TOPLEFT', EasyAH.frame.content, 'BOTTOMLEFT', 8, -6)
    status_bar:update_status(1, 0)
    status_bar:set_text('')
end
do
    local btn = gui.button(frame)
    btn:SetPoint('TOPRIGHT', EasyAH.frame.content, 'BOTTOMRIGHT', -178, -6)
    btn:SetText('Bid')
    btn:Disable()
    bid_button = btn
end
do
    local btn = gui.button(frame)
    btn:SetPoint('TOPLEFT', bid_button, 'TOPRIGHT', 5, 0)
    btn:SetText('Buyout')
    btn:Disable()
    buyout_button = btn
end
do
    local btn = gui.button(frame)
    btn:SetPoint('TOPLEFT', buyout_button, 'TOPRIGHT', 5, 0)
    btn:SetText('Refresh')
    btn:SetScript('OnClick', function()
        scan_bids()
    end)
end
