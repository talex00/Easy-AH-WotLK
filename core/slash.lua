EasyAH_module 'EasyAH.core.slash'
local EasyAH = require 'EasyAH'
local settings = require 'EasyAH.tabs.settings'
local safety = require 'EasyAH.core.safety'
local post = require 'EasyAH.tabs.post'
local money = require 'EasyAH.util.money'
_G.SLASH_EAH1 = '/eah'
function SlashCmdList.EAH(command)
    command = strlower(EasyAH.trim(command or ''))
    if command == 'stop' then EasyAH.stop_all(); EasyAH.print('Stopped; auto buying disarmed.'); return end
    if command == 'debug on' or command == 'debug off' or command == 'debug' then
        -- Optional sibling addon (Interface/AddOns/!EasyAHDebug, kept out of
        -- this repo): verbose logging is session-only and off after
        -- reload/login; Lua errors are always recorded and never stop it.
        -- Absent addon => hint, not settings.
        local dbg = _G.EasyAHDebug
        if dbg and dbg.SetEnabled then
            if command == 'debug on' then dbg.SetEnabled(true)
            elseif command == 'debug off' then dbg.SetEnabled(false)
            elseif dbg.Status then dbg.Status() end
        else
            local loaded = IsAddOnLoaded and (IsAddOnLoaded('!EasyAHDebug') or IsAddOnLoaded('EasyAHDebug'))
            if loaded then
                EasyAH.print('EasyAHDebug is loaded but its API is missing (likely a Lua load error in !EasyAHDebug).')
            else
                EasyAH.print('!EasyAHDebug addon is not installed or disabled - enable it on the character-select Modifications screen (no effect on EasyAH itself).')
            end
        end
        return
    end
    if command == 'log' then safety.show_log_window(); return end
    if command == 'plan' then post.show_plan(); return end
    if command == 'vendor' then
        local t = EasyAH.character_data.tooltip
        t.merchant_sell = not t.merchant_sell
        EasyAH.print('Vendor tooltip:', t.merchant_sell and 'on' or 'off'); return
    end
    if command == 'auto off' then safety.disarm(); EasyAH.print('Auto Buy/Bid disarmed.'); return end
    if command == 'auto on' then
        local ok, reason = safety.arm()
        EasyAH.print(ok and 'Auto Buy/Bid armed for this AH visit. Saved filters still apply.' or reason); return
    end
    local _, _, key, text = strfind(command, '^auto (%a+) (.+)$')
    local fields = {budget='auto_budget', lot='auto_max_lot', reserve='auto_reserve', quantity='auto_max_quantity'}
    if key and fields[key] then
        local value = key == 'quantity' and tonumber(text) or money.from_string(text)
        if not safety.money(value) or (key ~= 'reserve' and value < 1) then EasyAH.print('Invalid positive limit. Examples: 1g, 10s, quantity 20.'); return end
        safety.disarm()
        EasyAH.account_data[fields[key]] = value
        EasyAH.print('Auto limit updated; re-arm explicitly.'); return
    end
    if command == 'auto' or command == 'help' then
        local a = EasyAH.account_data
        EasyAH.print('/eah auto on | off; /eah auto budget 1g; lot 10s; reserve 1g; quantity 20')
        EasyAH.print('Budget:', money.to_string(a.auto_budget), 'used:', money.to_string(safety.budget_used()), 'lot:', money.to_string(a.auto_max_lot), 'reserve:', money.to_string(a.auto_reserve), 'quantity:', a.auto_max_quantity)
        EasyAH.print('/eah stop | plan | log | vendor. Limits reset usage only on login/reload.')
        EasyAH.print('/eah debug on | off | status (!EasyAHDebug addon; verbose logging is session only, Lua errors are always recorded).'); return
    end
    settings.show()
end
