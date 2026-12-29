EasyAH_module 'EasyAH'

local gui = require 'EasyAH.gui'
local safety = require 'EasyAH.core.safety'
local settings = require 'EasyAH.tabs.settings'

-- Tabs build their children before the load-on-demand Blizzard_AuctionUI exists.
-- Keep this canvas hidden until it has a real AuctionFrame parent.
local canvas = CreateFrame('Frame', 'easyah_frame', UIParent)
canvas:SetPoint('CENTER', UIParent, 'CENTER', 0, 0)
gui.set_size(canvas, 768, 375)
canvas:Hide()
canvas.content = CreateFrame('Frame', nil, canvas)
canvas.content:SetPoint('TOPLEFT', 4, -80)
canvas.content:SetPoint('BOTTOMRIGHT', -4, 43)
M.frame = canvas

local hostTab, sections, last = nil, {}, 1
function M.set_tab(id)
    if id and not tab_info[id] then return end
    if id then last = id end
    for i, button in ipairs(sections) do
        if i == id then button:Disable(); button:LockHighlight()
        else button:Enable(); button:UnlockHighlight() end
    end
    on_tab_click(id)
end

local function leave()
    if not canvas:IsShown() then return end
    -- Hide the overlay before running tab cleanup: a bug in a tab callback
    -- must never leave the EasyAH layer covering Blizzard's auction pages.
    canvas:Hide()
    AuctionFrameMoneyFrame:Show()
    -- Stop any queued activity before stock controls can change the live list.
    if safety.is_open() then stop_all() end
    set_tab(nil)
end

local function enter(id)
    if not hostTab or not AuctionFrame:IsShown() or not safety.is_open() then return end
    PanelTemplates_SetTab(AuctionFrame, hostTab:GetID())
    AuctionFrameBrowse:Hide()
    AuctionFrameBid:Hide()
    AuctionFrameAuctions:Hide()
    AuctionFrameMoneyFrame:Hide()
    for _, popup in ipairs({'BUYOUT_AUCTION', 'BID_AUCTION', 'CANCEL_AUCTION'}) do
        StaticPopup_Hide(popup)
    end
    SetAuctionsTabShowing(true)
    canvas:Show()
    set_tab(id)
end

function auction_ui_loaded()
    if hostTab or not AuctionFrame then return end
    local index = (AuctionFrame.numTabs or 3) + 1
    while rawget(_G, 'AuctionFrameTab' .. index) do index = index + 1 end
    hostTab = CreateFrame('Button', 'AuctionFrameTab' .. index, AuctionFrame, 'AuctionTabTemplate')
    hostTab:SetID(index)
    hostTab:SetText('EasyAH')
    hostTab:SetPoint('TOPLEFT', _G['AuctionFrameTab' .. (index - 1)], 'TOPRIGHT', -8, 0)
    PanelTemplates_TabResize(hostTab, 10)
    PanelTemplates_SetNumTabs(AuctionFrame, index)
    hostTab:SetScript('OnClick', function()
        PlaySound('igCharacterInfoTab')
        enter(last)
    end)

    canvas:ClearAllPoints()
    canvas:SetParent(AuctionFrame)
    canvas:SetPoint('TOP', AuctionFrame, 'TOP', 0, -65)
    -- Stock tab textures include their own separators and input wells.
    -- Cover only the inset, leaving the portrait, title and rim untouched.
    local inset = canvas:CreateTexture(nil, 'BACKGROUND')
    inset:SetPoint('TOPLEFT', AuctionFrame, 'TOPLEFT', 14, -68)
    inset:SetPoint('BOTTOMRIGHT', AuctionFrame, 'BOTTOMRIGHT', -4, 13)
    inset:SetTexture(.065, .049, .035, 1)
    local strip = canvas:CreateTexture(nil, 'BACKGROUND')
    strip:SetPoint('TOPLEFT', AuctionFrame, 'TOPLEFT', 78, -38)
    strip:SetPoint('BOTTOMRIGHT', inset, 'TOPRIGHT')
    strip:SetTexture(.065, .049, .035, 1)
    local title = canvas:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
    title:SetPoint('TOP', AuctionFrame, 'TOP', 0, -18)
    title:SetText('EasyAH')
    local money = CreateFrame('Frame', 'EasyAHMoneyFrame', canvas, 'SmallMoneyFrameTemplate')
    money:SetPoint('RIGHT', AuctionFrame, 'TOPRIGHT', -134, -52)
    local options = gui.button(canvas)
    options:SetPoint('TOPRIGHT', AuctionFrame, 'TOPRIGHT', -34, -40)
    gui.set_size(options, 88, 23)
    options:SetText('Settings')
    options:SetScript('OnClick', settings.show)
    for i, tab in ipairs(tab_info) do
        local button = gui.button(canvas)
        gui.set_size(button, 94, 23)
        button:SetPoint('TOPLEFT', AuctionFrame, 'TOPLEFT', 83 + (i-1)*96, -40)
        button:SetText(tab.name)
        button:SetID(i)
        button:SetScript('OnClick', function(self)
            PlaySound('igCharacterInfoTab')
            set_tab(self:GetID())
        end)
        sections[i] = button
    end
    -- Do not replace Blizzard's Show/Hide or any auction event handlers.
    hooksecurefunc('AuctionFrameTab_OnClick', function(button)
        if button ~= hostTab then leave() end
    end)
    AuctionFrame:HookScript('OnHide', leave)
end

function open_auction_page()
    auction_ui_loaded()
    if AuctionFrame and AuctionFrame:IsShown() then enter(1)
    else thread(function() if safety.is_open() then auction_ui_loaded(); enter(1) end end) end
end

function close_auction_page() leave() end
