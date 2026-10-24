EasyAH_module 'EasyAH'

local gui = require 'EasyAH.gui'

function handle.LOAD()
	for _, v in ipairs(tab_info) do
		tabs:create_tab(v.name)
	end
end

do
	local frame = CreateFrame('Frame', 'easyah_frame', UIParent)
	tinsert(UISpecialFrames, 'easyah_frame')
	gui.set_window_style(frame)
	gui.set_size(frame, 768, 447)
	frame:SetPoint('LEFT', 100, 0)
	frame:SetToplevel(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:SetClampedToScreen(true)
	frame:CreateTitleRegion():SetAllPoints()
	frame:SetScript('OnShow', function()
		PlaySound('AuctionWindowOpen')
		-- 3.3.5a: lets a right-click on a bag item put it into the auction
		-- sell slot (instead of using/equipping it) while EasyAH is open
		SetAuctionsTabShowing(true)
	end)
	frame:SetScript('OnHide', function()
		PlaySound('AuctionWindowClose')
		SetAuctionsTabShowing(false)
		CloseAuctionHouse()
	end)
	frame.content = CreateFrame('Frame', nil, frame)
	frame.content:SetPoint('TOPLEFT', 4, -80)
	frame.content:SetPoint('BOTTOMRIGHT', -4, 43)
	frame:Hide()
	M.frame = frame
end
do
	tabs = gui.tabs(frame, 'DOWN')
	tabs._on_select = on_tab_click
	function M.set_tab(id) tabs:select(id) end
end
do
	local btn = gui.button(frame)
	btn:SetPoint('BOTTOMRIGHT', -8, 15)
	gui.set_size(btn, 60, 24)
	btn:SetText('Close')
	btn:SetScript('OnClick', function() frame:Hide() end)
	close_button = btn
end
do
	local btn = gui.button(frame, gui.font_size.small)
	btn:SetPoint('RIGHT', close_button, 'LEFT' , -5, 0)
	gui.set_size(btn, 60, 24)
	btn:SetText(color.blizzard'Blizzard UI')
	btn:SetScript('OnClick',function()
		if not AuctionFrame then return end
		if AuctionFrame:IsVisible() then
			HideUIPanel(AuctionFrame)
		else
			-- AuctionFrame_Show is replaced by EasyAH (see auction_ui_loaded),
			-- so the panel is opened directly and its tabs request their data
			ShowUIPanel(AuctionFrame)
		end
	end)
end