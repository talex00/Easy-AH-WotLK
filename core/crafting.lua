EasyAH_module 'EasyAH.core.crafting'

local T = require 'T'
local EasyAH = require 'EasyAH'
local info = require 'EasyAH.util.info'
local money = require 'EasyAH.util.money'
local history = require 'EasyAH.core.history'
local search_tab = require 'EasyAH.tabs.search'

-- 3.3.5a port: the Craft UI (Blizzard_CraftUI / CraftFrame_*) no longer exists,
-- enchanting uses the trade skill window. Hooks are secure post-hooks now.

function EasyAH.handle.LOAD()
    if not EasyAH.account_data.crafting_cost then
        return
    end
    if IsAddOnLoaded('Blizzard_TradeSkillUI') then
        trade_skill_ui_loaded()
    else
        EasyAH.event_listener('ADDON_LOADED', function(kill, name)
            if name == 'Blizzard_TradeSkillUI' then
                kill()
                trade_skill_ui_loaded()
            end
        end)
    end
end

do
    local function cost_label(cost)
        local label = LIGHTYELLOW_FONT_COLOR_CODE .. '(Total Cost: ' .. FONT_COLOR_CODE_CLOSE
        label = label .. (cost and money.to_string2(cost, nil, LIGHTYELLOW_FONT_COLOR_CODE) or GRAY_FONT_COLOR_CODE .. '?' .. FONT_COLOR_CODE_CLOSE)
        label = label .. LIGHTYELLOW_FONT_COLOR_CODE .. ')' .. FONT_COLOR_CODE_CLOSE
        return label
    end
    -- right-click on a reagent searches it in the auction house
    local function hook_reagent_button(f)
        if not f then return end
        f:HookScript('OnMouseUp', function(self, button)
            if button == 'RightButton' and EasyAH.get_tab() then
                local name_text = _G[self:GetName() .. 'Name']
                local name = name_text and name_text:GetText()
                if name and name ~= '' then
                    EasyAH.set_tab(1)
                    search_tab.set_filter(strlower(name) .. '/exact')
                    search_tab.execute(nil, false)
                end
            end
        end)
    end
    local hooked
    function trade_skill_ui_loaded()
        if hooked then return end
        hooked = true
        hooksecurefunc('TradeSkillFrame_SetSelection', function(id)
            if not id or not TradeSkillReagentLabel then return end
            local num_reagents = GetTradeSkillNumReagents(id) or 0
            if num_reagents == 0 then return end
            local total_cost = 0
            for i = 1, num_reagents do
                local link = GetTradeSkillReagentItemLink(id, i)
                if not link then
                    total_cost = nil
                    break
                end
                local item_id, suffix_id = info.parse_link(link)
                local count = EasyAH.select(3, GetTradeSkillReagentInfo(id, i)) or 0
                local _, price, limited = info.merchant_info(item_id)
                local value = price and not limited and price or history.value(item_id .. ':' .. suffix_id)
                if not value then
                    total_cost = nil
                    break
                else
                    total_cost = total_cost + value * count
                end
            end
            TradeSkillReagentLabel:SetText(SPELL_REAGENTS .. ' ' .. cost_label(total_cost))
            if ATSWReagentLabel then
                ATSWReagentLabel:SetText(SPELL_REAGENTS .. ' ' .. cost_label(total_cost))
            end
        end)
        for i = 1, MAX_TRADE_SKILL_REAGENTS or 8 do
            hook_reagent_button(_G['TradeSkillReagent' .. i])
        end
    end
end
