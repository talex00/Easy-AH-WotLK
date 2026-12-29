EasyAH_module 'EasyAH.tabs.post'
local EasyAH = require 'EasyAH'
local gui = require 'EasyAH.gui'
local safety = require 'EasyAH.core.safety'
local core_post = require 'EasyAH.core.post'
local owner, mode, syncing
local buttons = {}

local function cap() return owner and max(1, floor(owner.max_stack or 1)) or 1 end
local function busy() return batch_busy() or core_post.busy() or safety.busy() end
local function feedback(text, invalid)
    packaging_feedback:SetText(text)
    packaging_feedback:SetTextColor(invalid and 1 or .6, invalid and .3 or .82, invalid and .25 or .55)
end
function commit_packaging()
    if not owner or syncing or owner.max_charges then return true end
    if not selected_item or owner.key ~= selected_item.key then return true end
    if busy() then return true end
    local size = mode == 'max' and 0 or mode == 'single' and 1 or tonumber(post_all_stack_input:GetText())
    if not safety.finite(size) or size < 0 or size ~= floor(size) or size > cap() or (mode == 'custom' and size < 1) then
        feedback('Enter 1 - ' .. cap(), true)
        return false
    end
    local settings = read_settings(owner.key)
    settings.post_all_stack_size = size
    write_settings(settings, owner.key)
    feedback(mode == 'custom' and ('Saved: ' .. size) or '')
    return true
end
local function choose(value)
    if not owner or busy() or owner.max_charges then return end
    mode = value
    syncing = true
    if value == 'max' then post_all_stack_input:SetText('0')
    elseif value == 'single' then post_all_stack_input:SetText('1')
    else
        local old = read_settings(owner.key).post_all_stack_size
        post_all_stack_input:SetText(tostring(min(cap(), old > 1 and old or 5)))
    end
    syncing = false
    commit_packaging()
    packaging_update_enabled()
    if value == 'custom' then post_all_stack_input:SetFocus() end
end
function load_packaging(record)
    owner = record
    local size = read_settings(record.key).post_all_stack_size
    size = min(size, cap())
    mode = size == 0 and 'max' or size == 1 and 'single' or 'custom'
    syncing = true
    post_all_stack_input:SetText(tostring(size))
    syncing = false
    if record.max_charges then feedback('Whole items only')
    else commit_packaging() end
    packaging_update_enabled()
end
function packaging_update_enabled()
    local enabled = selected_item and owner and owner.key == selected_item.key and not owner.max_charges and not busy()
    for name, button in pairs(buttons) do
        if enabled and name ~= mode then button:Enable() else button:Disable() end
        button:SetText((name == mode and '* ' or '') .. (name == 'max' and 'Max' or name == 'single' and 'Single' or 'Custom'))
    end
    if enabled and mode == 'custom' then post_all_stack_input:Show(); packaging_save:Show()
    else post_all_stack_input:Hide(); packaging_save:Hide() end
end

packaging_panel = CreateFrame('Frame', nil, frame.parameters)
packaging_panel:SetPoint('TOPLEFT', 10, -180)
packaging_panel:SetPoint('BOTTOMRIGHT', -10, 4)
gui.horizontal_line(packaging_panel, 0)
local hint = CreateFrame('Frame', nil, packaging_panel)
hint:SetPoint('LEFT', 2, -1); gui.set_size(hint, 90, 24)
hint:EnableMouse(true)
local title = gui.label(hint, 12)
title:SetPoint('LEFT'); title:SetText('Post All stacks')
hint:SetScript('OnEnter', function(self)
    GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
    GameTooltip:SetText('Post All stacks')
    GameTooltip:AddLine('Applies to this item only. Leftovers are posted separately.', 1, 1, 1, true)
    GameTooltip:AddLine('Custom: 1 - ' .. cap(), 1, .82, 0)
    GameTooltip:Show()
end)
hint:SetScript('OnLeave', function() GameTooltip:Hide() end)
local function mode_button(name, text, x, width)
    local btn = gui.button(packaging_panel, 12)
    btn:SetPoint('LEFT', x, -1); gui.set_size(btn, width, 24)
    btn:SetText(text); btn:SetScript('OnClick', function() choose(name) end)
    buttons[name] = btn
end
mode_button('max', 'Max', 94, 52)
mode_button('single', 'Single', 150, 62)
mode_button('custom', 'Custom', 216, 72)
post_all_stack_input = gui.editbox(packaging_panel)
post_all_stack_input:SetPoint('LEFT', 294, -1)
gui.set_size(post_all_stack_input, 44, 24)
post_all_stack_input:SetNumeric(true); post_all_stack_input:SetMaxLetters(4)
post_all_stack_input:SetAlignment('CENTER')
post_all_stack_input.char = function() commit_packaging() end
post_all_stack_input.enter = function() if commit_packaging() then post_all_stack_input:ClearFocus() end end
post_all_stack_input.focus_loss = function() commit_packaging() end
post_all_stack_input.escape = function() if owner then load_packaging(owner) end end
packaging_save = gui.button(packaging_panel, 13)
packaging_save:SetPoint('LEFT', 342, -1); gui.set_size(packaging_save, 56, 24)
packaging_save:SetText('Save'); packaging_save:SetScript('OnClick', function() if commit_packaging() then post_all_stack_input:ClearFocus() end end)
packaging_feedback = gui.label(packaging_panel, 12)
packaging_feedback:SetPoint('LEFT', 405, -1); gui.set_size(packaging_feedback, 110, 30)
packaging_feedback:SetJustifyH('LEFT')
packaging_panel:Hide()

local function tool_button(text, x, width, callback)
    local btn = gui.button(frame.parameters, 13)
    btn:SetPoint('TOPRIGHT', x, -14); gui.set_size(btn, width, 24)
    btn:SetText(text); btn:SetScript('OnClick', callback)
    return btn
end
plan_button = tool_button('Plan', -72, 60, show_plan)
log_button = tool_button('Log', -10, 56, function() safety.show_log_window() end)
