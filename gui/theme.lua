EasyAH_module 'EasyAH.gui.theme'
local EasyAH = require 'EasyAH'

-- Keep the old public entry points for callers, but never repaint native
-- controls (or overwrite item-quality colours) from a saved theme on login.
function M.current() return 'classic' end
function M.set() return 'classic' end
function M.toggle() return 'classic' end

local dialog = {
    bgFile = [[Interface\DialogFrame\UI-DialogBox-Background]],
    edgeFile = [[Interface\DialogFrame\UI-DialogBox-Border]],
    tile = true, tileSize = 32, edgeSize = 24,
    insets = {left=7, right=7, top=7, bottom=7},
}
local inset = {
    bgFile = [[Interface\Tooltips\UI-Tooltip-Background]],
    edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
    tile = true, tileSize = 16, edgeSize = 9,
    insets = {left=2, right=2, top=2, bottom=2},
}
function M.style(frame, role)
    if role == 'window' then
        frame:SetBackdrop(dialog)
    else
        local palette = role == 'panel' and EasyAH.color.panel or EasyAH.color.content
        frame:SetBackdrop(inset)
        frame:SetBackdropColor(palette.background())
        frame:SetBackdropBorderColor(palette.border())
    end
end

M.face = STANDARD_TEXT_FONT or [[Fonts\FRIZQT__.TTF]]
function M.font(fs, size, label)
    fs:SetFont(face, size)
    fs:SetShadowColor(0, 0, 0, 1)
    fs:SetShadowOffset(1, -1)
    if label then fs:SetTextColor(EasyAH.color.label.enabled()) end
end

function M.button(button, size)
    -- UIPanelButtonTemplate manages the highlight, pressed and disabled states.
    button.highlight = button:GetHighlightTexture()
    button:GetFontString():SetFont(face, size or 12)
end
