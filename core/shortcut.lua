EasyAH_module 'EasyAH.core.shortcut'

local T = require 'T'
local EasyAH = require 'EasyAH'
local info = require 'EasyAH.util.info'

-- 3.3.5a port: secure post-hooks instead of replacing SetItemRef and
-- UseContainerItem. Replacing UseContainerItem taints the bag buttons, which
-- breaks using items from the bags in combat ("action blocked").

-- Right-click on an item link in the chat: open the item in the active tab.
hooksecurefunc('SetItemRef', function(link, text, button)
    if button ~= 'RightButton' or IsModifiedClick() or not link or not strfind(link, '^item:%d+') then return end
    local tab = EasyAH.get_tab()
    if not tab or not tab.CLICK_LINK then return end
    local item_info = info.item(tonumber(strmatch(link, '^item:(%d+)')))
    if item_info then
        -- the default handler has just opened the item tooltip
        if ItemRefTooltip:IsShown() then HideUIPanel(ItemRefTooltip) end
        tab.CLICK_LINK(item_info)
    end
end)

-- Right-click on a bag item while EasyAH is open. EasyAH calls
-- SetAuctionsTabShowing(true) while its window is shown, so the client puts
-- the item into the auction sell slot instead of using or equipping it.
hooksecurefunc('UseContainerItem', function(bag, slot)
    if not bag or not slot or EasyAH.modified() or not EasyAH.frame:IsShown() then return end
    local tab = EasyAH.get_tab()
    if not tab or not tab.USE_ITEM then return end
    local item_info = info.container_item(bag, slot)
    if item_info then
        tab.USE_ITEM(item_info)
    end
end)
