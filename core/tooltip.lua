EasyAH_module 'EasyAH.core.tooltip'

local T = require 'T'
local EasyAH = require 'EasyAH'
local info = require 'EasyAH.util.info'
local money =  require 'EasyAH.util.money'
local disenchant = require 'EasyAH.core.disenchant'
local history = require 'EasyAH.core.history'
local gui = require 'EasyAH.gui'

local UNKNOWN = GRAY_FONT_COLOR_CODE .. '?' .. FONT_COLOR_CODE_CLOSE

local game_tooltip_hooks = {}
local settings

local function L(en, ru)
    if GetLocale and GetLocale() == 'ruRU' then
        return ru
    end
    return en
end

local function has_easyah_line(tooltip)
    local name = tooltip and tooltip:GetName()
    if not name then return false end
    for i = 1, tooltip:NumLines() do
        local line = _G[name .. 'TextLeft' .. i]
        local text = line and line:GetText()
        if text and (strfind(text, '^Vendor') or strfind(text, '^Цена торговца') or strfind(text, '^Вендор') or strfind(text, '^Value:') or strfind(text, '^Стоимость:') or strfind(text, '^Рыночная цена:') or strfind(text, '^Disenchant') or strfind(text, '^Распыл') or strfind(text, '^Today:') or strfind(text, '^Сегодня:') or strfind(text, '^Sold:') or strfind(text, '^Продано:')) then
            return true
        end
    end
    return false
end

-- 'Vendor: 3s 45c', with '(x5 = 17s 25c)' appended for stacks when enabled.
local function vendor_line(label, unit_price, stack_size)
    local text = label .. ': ' .. money.to_string2(unit_price)
    if settings and settings.merchant_stack and stack_size and stack_size > 1 then
        text = text .. ' |cffa0a0a0(x' .. stack_size .. ' = ' .. FONT_COLOR_CODE_CLOSE .. money.to_string2(unit_price * stack_size) .. '|cffa0a0a0)' .. FONT_COLOR_CODE_CLOSE
    end
    return text
end

local function extend_tooltip(tooltip, link, quantity)
    local item_id, suffix_id = info.parse_link(link)
    if not item_id or item_id == 0 then return end
    if has_easyah_line(tooltip) then return end
    -- Vendor lines always show the unit price plus an optional stack total, so
    -- they need the true stack size rather than the shift-modified quantity.
    local stack_size = quantity or 1
    quantity = IsShiftKeyDown() and quantity or 1
    local item_info = T.temp-info.item(item_id)
    if item_info then
        local distribution = disenchant.distribution(item_info.slot, item_info.quality, item_info.item_level or item_info.level, item_id)
        if getn(distribution) > 0 then
            if settings.disenchant_distribution then
                tooltip:AddLine(L('Disenchants into:', 'Распыляется на:'), EasyAH.color.tooltip.disenchant.distribution())
                sort(distribution, function(a,b) return a.probability > b.probability end)
                for _, event in ipairs(distribution) do
                    tooltip:AddLine(format('  %s%% %s (%s-%s)', event.probability * 100, info.display_name(event.item_id, true) or 'item:' .. event.item_id, event.min_quantity, event.max_quantity), EasyAH.color.tooltip.disenchant.distribution())
                end
            end
            if settings.disenchant_value then
                local disenchant_value = disenchant.value(item_info.slot, item_info.quality, item_info.item_level or item_info.level, item_id)
                tooltip:AddLine(L('Disenchant: ', 'Распыление: ') .. (disenchant_value and money.to_string2(disenchant_value) or UNKNOWN), EasyAH.color.tooltip.disenchant.value())
            end
        end
    end
    if settings.merchant_sell then
        local price = info.vendor_sell_price(item_id)
        local max_charges = info.max_item_charges(item_id)
        if price and price > 0 and max_charges then
            local lines = {}
            for i = 1, tooltip:NumLines() do
                local left, right = _G[tooltip:GetName() .. 'TextLeft' .. i], _G[tooltip:GetName() .. 'TextRight' .. i]
                tinsert(lines, {left_text=left and left:GetText(), right_text=right and right:GetText()})
            end
            price = price * (info.item_charges(lines) or max_charges)
        end
        if price and price > 0 then
            tooltip:AddLine(vendor_line(L('Vendor', 'Цена торговца'), price, stack_size), EasyAH.color.tooltip.merchant())
        end
    end
    if settings.merchant_buy then
        local _, price, limited = info.merchant_info(item_id)
        if price and price > 0 then
            tooltip:AddLine(vendor_line(L('Vendor buy', 'Цена покупки') .. (limited and L(' (limited)', ' (ограничено)') or ''), price, stack_size), EasyAH.color.tooltip.merchant())
        end
    end
    local auctionable = not item_info or info.auctionable(T.temp-info.tooltip('link', item_info.itemstring), item_info.quality)
    local item_key = (item_id or 0) .. ':' .. (suffix_id or 0)
    local value = history.value(item_key)
    if auctionable then
        if settings.value then
            tooltip:AddLine(L('Value: ', 'Рыночная цена: ') .. (value and money.to_string2(value * quantity) or UNKNOWN), EasyAH.color.tooltip.value())
        end
        if settings.daily  then
            local market_value = history.daily_value(item_key)
            tooltip:AddLine(L('Today: ', 'Сегодня: ') .. (market_value and money.to_string2(market_value * quantity) .. ' (' .. (value and value > 0 and gui.percentage_historical(EasyAH.round(market_value / value * 100)) or '?') .. ')' or UNKNOWN), EasyAH.color.tooltip.value())
        end
    end

    local sales = require 'EasyAH.core.sales'
    local stats = sales and sales.stats(item_id, item_key)
    if stats then
        tooltip:AddLine(L('Sold: ', 'Продано: ') .. stats.total_sold .. 'x ' .. L('(avg: ', '(средн: ') .. money.to_string2(stats.avg_price) .. ')', 0.4, 0.9, 0.4)
    end

    tooltip:Show()
end

function game_tooltip_hooks:SetHyperlink(itemstring)
    if not itemstring then return end
    if strfind(itemstring, '|Hitem:') then
        extend_tooltip(GameTooltip, itemstring, 1)
        return
    end
    local name, _, quality = GetItemInfo(itemstring)
    if name then
        local hex = EasyAH.select(4, GetItemQualityColor(quality))
        local link = hex ..  '|H' .. itemstring .. '|h[' .. name .. ']|h' .. FONT_COLOR_CODE_CLOSE
        extend_tooltip(GameTooltip, link, 1)
    else
        extend_tooltip(GameTooltip, itemstring, 1)
    end
end

function game_tooltip_hooks:SetAuctionItem(type, index)
	local link = GetAuctionItemLink(type, index)
    if link then
        extend_tooltip(GameTooltip, link, EasyAH.select(3, GetAuctionItemInfo(type, index)))
    end
end

function game_tooltip_hooks:SetLootItem(slot)
	local link = GetLootSlotLink(slot)
    if link then
        extend_tooltip(GameTooltip, link, EasyAH.select(3, GetLootSlotInfo(slot)))
    end
end

function game_tooltip_hooks:SetQuestItem(qtype, slot)
	local link = GetQuestItemLink(qtype, slot)
    if link then
        extend_tooltip(GameTooltip, link, EasyAH.select(3, GetQuestItemInfo(qtype, slot)))
    end
end

function game_tooltip_hooks:SetQuestLogItem(qtype, slot)
	local link = GetQuestLogItemLink(qtype, slot)
    if link then
        -- the 1.12 version always read the reward info, also for choice items
        local quantity = EasyAH.select(3, (qtype == 'choice' and GetQuestLogChoiceInfo or GetQuestLogRewardInfo)(slot))
        extend_tooltip(GameTooltip, link, quantity)
    end
end

function game_tooltip_hooks:SetBagItem(bag, slot)
	local link = GetContainerItemLink(bag, slot)
    if link then
        extend_tooltip(GameTooltip, link, EasyAH.select(2, GetContainerItemInfo(bag, slot)))
    end
end

-- 3.3.5a: mails can carry up to 12 attachments
function game_tooltip_hooks:SetInboxItem(index, attachment)
    local name, _, quantity = GetInboxItem(index, attachment)
    local link = GetInboxItemLink and GetInboxItemLink(index, attachment or 1)
    if not link then
        local id = name and info.item_id(name)
        link = id and EasyAH.select(2, GetItemInfo(id))
    end
    if link then
        extend_tooltip(GameTooltip, link, quantity)
    end
end

function game_tooltip_hooks:SetSendMailItem(attachment)
    local name, _, quantity = GetSendMailItem(attachment)
    local link = GetSendMailItemLink and GetSendMailItemLink(attachment)
    if not link then
        local id = name and info.item_id(name)
        link = id and EasyAH.select(2, GetItemInfo(id))
    end
    if link then
        extend_tooltip(GameTooltip, link, quantity)
    end
end

function game_tooltip_hooks:SetGuildBankItem(tab, slot)
    local link = GetGuildBankItemLink(tab, slot)
    if link then
        extend_tooltip(GameTooltip, link, EasyAH.select(2, GetGuildBankItemInfo(tab, slot)))
    end
end

function game_tooltip_hooks:SetInventoryItem(unit, slot)
	local link = GetInventoryItemLink(unit, slot)
    if link then
        -- bank slots and the ammo slot hold stacks
        extend_tooltip(GameTooltip, link, max(1, GetInventoryItemCount(unit, slot) or 1))
    end
end

function game_tooltip_hooks:SetMerchantItem(slot)
	local link = GetMerchantItemLink(slot)
    if link then
        local quantity = EasyAH.select(4, GetMerchantItemInfo(slot))
        extend_tooltip(GameTooltip, link, quantity)
    end
end

-- 3.3.5a: the Craft API (SetCraftItem/SetCraftSpell) no longer exists.

function game_tooltip_hooks:SetTradeSkillItem(skill, slot)
    local link, quantity
    if slot then
        link, quantity = GetTradeSkillReagentItemLink(skill, slot), EasyAH.select(3, GetTradeSkillReagentInfo(skill, slot))
    else
        link, quantity = GetTradeSkillItemLink(skill), 1
    end
    if link then
        extend_tooltip(GameTooltip, link, quantity)
    end
end

function game_tooltip_hooks:SetAuctionSellItem()
    local name, _, quantity = GetAuctionSellItemInfo()
    if name then
        for slot in info.inventory() do
	        T.temp(slot)
            local link = GetContainerItemLink(unpack(slot))
            -- the item in the sell slot is locked in the bags
            if link and EasyAH.select(5, info.parse_link(link)) == name and EasyAH.select(3, GetContainerItemInfo(unpack(slot))) then
                extend_tooltip(GameTooltip, link, quantity)
                return
            end
        end
    end
end

-- Extra tooltip surfaces, so vendor prices also show up outside the auction
-- house: the trade window, group loot rolls and the merchant buyback tab.
function game_tooltip_hooks:SetTradePlayerItem(index)
    local link = GetTradePlayerItemLink and GetTradePlayerItemLink(index)
    if link then
        extend_tooltip(GameTooltip, link, EasyAH.select(3, GetTradePlayerItemInfo(index)))
    end
end

function game_tooltip_hooks:SetTradeTargetItem(index)
    local link = GetTradeTargetItemLink and GetTradeTargetItemLink(index)
    if link then
        extend_tooltip(GameTooltip, link, EasyAH.select(3, GetTradeTargetItemInfo(index)))
    end
end

function game_tooltip_hooks:SetLootRollItem(id)
    local link = GetLootRollItemLink and GetLootRollItemLink(id)
    if link then
        extend_tooltip(GameTooltip, link, EasyAH.select(3, GetLootRollItemInfo(id)))
    end
end

function game_tooltip_hooks:SetBuybackItem(slot)
    local link = GetBuybackItemLink and GetBuybackItemLink(slot)
    if link then
        extend_tooltip(GameTooltip, link, EasyAH.select(4, GetBuybackItemInfo(slot)))
    end
end

M.extend_tooltip = extend_tooltip

-- 3.3.5a port: all tooltip hooks are secure post-hooks (hooksecurefunc). The
-- 1.12 version replaced the GameTooltip methods, the global SetTooltipMoney
-- and SetItemRef, which taints the default UI in 3.3.5a.
function EasyAH.handle.LOAD()
	settings = EasyAH.character_data.tooltip
    for name, f in pairs(game_tooltip_hooks) do
        -- Only hook setters this client actually has.
        if GameTooltip[name] then
            hooksecurefunc(GameTooltip, name, f)
        end
    end

    local function on_tooltip_set_item(self)
        if not self or not self:IsShown() then return end
        local name, link = self:GetItem()
        if link and strfind(link, 'item:') and not has_easyah_line(self) then
            extend_tooltip(self, link, 1)
        end
    end

    if GameTooltip.HookScript then
        GameTooltip:HookScript('OnTooltipSetItem', on_tooltip_set_item)
    end
    if ItemRefTooltip.HookScript then
        ItemRefTooltip:HookScript('OnTooltipSetItem', on_tooltip_set_item)
    end

    -- Chat links fallback. ItemRefTooltip:SetHyperlink toggles the tooltip when the
    -- same link is clicked twice; the 1.12 version re-showed it in that case.
    hooksecurefunc(ItemRefTooltip, 'SetHyperlink', function(self, link)
        if self:IsShown() and not IsModifiedClick() and link and strfind(link, 'item:') and not has_easyah_line(self) then
            extend_tooltip(self, link, 1)
        end
    end)
end
