EasyAH_module 'EasyAH.gui'

local T = require 'T'
local EasyAH = require 'EasyAH'
local theme = require 'EasyAH.gui.theme'

M.font = theme.face

M.font_size = EasyAH.immutable-{
	small = 11,
	medium = 12,
	large = 14,
}

--function EasyAH.handle.LOAD()
--	do
--		local blizzard_backdrop, aux_background, aux_border
--
--		aux_border = DropDownList1:CreateTexture()
--		aux_border:SetTexture(1, 1, 1, .02)
--		aux_border:SetPoint('TOPLEFT', DropDownList1Backdrop, 'TOPLEFT', -2, 2)
--		aux_border:SetPoint('BOTTOMRIGHT', DropDownList1Backdrop, 'BOTTOMRIGHT', 1.5, -1.5)
--		aux_border:SetBlendMode('ADD')
--		aux_background = DropDownList1:CreateTexture(nil, 'OVERLAY')
--		aux_background:SetTexture(EasyAH.color.content.background())
--		aux_background:SetAllPoints(DropDownList1Backdrop)
--		blizzard_backdrop = DropDownList1Backdrop:GetBackdrop()
--		EasyAH.hook('ToggleDropDownMenu', function(...)
--			T.temp(arg)
--			local ret = T.temp-T.list(EasyAH.orig.ToggleDropDownMenu(unpack(arg)))
--			local dropdown = _G[arg[4] or ''] or this:GetParent()
--			if strfind(dropdown:GetName() or '', '^EasyAH.frame%d+$') then
--				set_aux_dropdown_style(dropdown)
--			else
--				set_blizzard_dropdown_style()
--			end
--			return unpack(ret)
--		end)
--
--		function set_aux_dropdown_style(dropdown)
--			DropDownList1Backdrop:SetBackdrop(T.empty)
--			aux_border:Show()
--			aux_background:Show()
--			DropDownList1:SetWidth(dropdown:GetWidth() * .9)
--			DropDownList1:SetHeight(DropDownList1:GetHeight() - 10)
--			DropDownList1:ClearAllPoints()
--			DropDownList1:SetPoint('TOPLEFT', dropdown, 'BOTTOMLEFT', -2, -2)
--			for i = 1, UIDROPDOWNMENU_MAXBUTTONS do
--				local button = _G['DropDownList1Button' .. i]
--				button:SetPoint('TOPLEFT', 0, -((button:GetID() - 1) * UIDROPDOWNMENU_BUTTON_HEIGHT) - 7)
--				button:SetPoint('TOPRIGHT', 0, -((button:GetID() - 1) * UIDROPDOWNMENU_BUTTON_HEIGHT) - 7)
--				local text = button:GetFontString()
--				text:SetFont(font, 14)
--				text:SetPoint('TOPLEFT', 18, 0)
--				text:SetPoint('BOTTOMRIGHT', -8, 0)
--				local highlight = _G['DropDownList1Button' .. i .. 'Highlight']
--				highlight:ClearAllPoints()
--				highlight:SetDrawLayer('OVERLAY')
--				highlight:SetHeight(14)
--				highlight:SetPoint('LEFT', 5, 0)
--				highlight:SetPoint('RIGHT', -3, 0)
--				local check = _G['DropDownList1Button' .. i .. 'Check']
--				check:SetWidth(16)
--				check:SetHeight(16)
--				check:SetPoint('LEFT', 3, -1)
--			end
--		end
--
--		function set_blizzard_dropdown_style()
--			DropDownList1Backdrop:SetBackdrop(blizzard_backdrop)
--			aux_border:Hide()
--			aux_background:Hide()
--			for i = 1, UIDROPDOWNMENU_MAXBUTTONS do
--				local button = _G['DropDownList1Button' .. i]
--				local text = button:GetFontString()
--				text:SetFont([[Fonts\FRIZQT__.ttf]], 10)
--				text:SetShadowOffset(1, -1)
--				local highlight = _G['DropDownList1Button' .. i .. 'Highlight']
--				highlight:SetAllPoints()
--				highlight:SetDrawLayer('BACKGROUND')
--				local check = _G['DropDownList1Button' .. i .. 'Check']
--				check:SetWidth(24)
--				check:SetHeight(24)
--				check:SetPoint('LEFT', 0, 0)
--			end
--		end
--	end
--end

do
	local id = 1
	function M.unique_name()
		id = id + 1
		return 'EasyAH.frame' .. id
	end
end

do
	local menu = CreateFrame('Frame', unique_name(), UIParent, 'UIDropDownMenuTemplate')
	-- gui.menu(text1, func1, text2, func2, ...)
	function M.menu(...)
		local n, entries = select('#', ...), {...}
		HideDropDownMenu(1)
		UIDropDownMenu_Initialize(menu, function()
			for i = 1, n, 2 do
				UIDropDownMenu_AddButton({text=entries[i], notCheckable=true, func=entries[i + 1]})
			end
		end, 'MENU')
		ToggleDropDownMenu(1, nil, menu, 'cursor')
	end
end

function M.set_size(frame, width, height)
	frame:SetWidth(width)
	frame:SetHeight(height or width)
end

function M.set_frame_style(frame, backdrop_color, border_color, left, right, top, bottom)
	frame:SetBackdrop{bgFile=[[Interface\Buttons\WHITE8X8]], edgeFile=[[Interface\Buttons\WHITE8X8]], edgeSize=1.5, tile=true, insets={left=left, right=right, top=top, bottom=bottom}}
	frame:SetBackdropColor(backdrop_color())
	frame:SetBackdropBorderColor(border_color())
end

function M.set_window_style(frame, left, right, top, bottom)
    theme.style(frame, 'window')
end

function M.set_panel_style(frame, left, right, top, bottom)
    theme.style(frame, 'panel')
end

function M.set_content_style(frame, left, right, top, bottom)
    theme.style(frame, 'content')
end

function M.panel(parent)
    local panel = CreateFrame('Frame', nil, parent)
    set_panel_style(panel)
    return panel
end

-- Blizzard_AuctionUI is load-on-demand. Use the same art as its sort
-- buttons without depending on AuctionSortButtonTemplate at addon load.
function M.column_header(cell)
    local function strip(u1, u2)
        local tex = cell:CreateTexture(nil, 'BACKGROUND')
        tex:SetTexture([[Interface\FriendsFrame\WhoFrame-ColumnTabs]])
        tex:SetTexCoord(u1, u2, 0, .59375)
        return tex
    end
    local left = strip(0, .078125)
    left:SetPoint('TOPLEFT')
    left:SetPoint('BOTTOMLEFT')
    left:SetWidth(5)
    local right = strip(.90625, .96875)
    right:SetPoint('TOPRIGHT')
    right:SetPoint('BOTTOMRIGHT')
    right:SetWidth(4)
    local middle = strip(.078125, .90625)
    middle:SetPoint('TOPLEFT', 5, 0)
    middle:SetPoint('BOTTOMRIGHT', -4, 0)
    local text = cell:CreateFontString(nil, 'OVERLAY')
    theme.font(text, font_size.small)
    text:SetJustifyH('CENTER')
    text:SetAllPoints()
    return text
end

function M.row_highlight(row, index)
    -- A single flat tint for every row: no alternating stripes and no
    -- two-tone textured highlight.
    local highlight = row:CreateTexture(nil, 'BORDER')
    highlight:SetAllPoints()
    highlight:SetTexture(1, .9, 0, .4)
    highlight:Hide()
    return highlight
end

-- Keep the template's native knob and arrow buttons inside the reserved
-- 15-pixel gutter. In 3.3.5a the arrows are anchored outside the slider.
function M.list_scrollbar(scroll, parent, top)
    local bar = _G[scroll:GetName() .. 'ScrollBar']
    bar:ClearAllPoints()
    bar:SetPoint('TOPRIGHT', parent, -1, -top - 16)
    bar:SetPoint('BOTTOMRIGHT', parent, -1, 16)
    bar:SetWidth(13)
    bar:GetThumbTexture():SetWidth(15)
    set_size(_G[bar:GetName() .. 'ScrollUpButton'], 15)
    set_size(_G[bar:GetName() .. 'ScrollDownButton'], 15)
    return bar
end

function M.checkbutton(parent, text_height)
    local button = button(parent, text_height)
    button.state = false
    function button:SetChecked(state)
        self.state = not not state
        if state then self:LockHighlight() else self:UnlockHighlight() end
    end
    function button:GetChecked()
        return self.state
    end
    return button
end

function M.button(parent, text_height)
    local button = CreateFrame('Button', unique_name(), parent, 'UIPanelButtonTemplate')
    set_size(button, 80, 24)
    theme.button(button, text_height or font_size.medium)
    return button
end

do
	local mt = {__index=T.acquire()}
	function mt.__index:create_tab(text)
		local id = getn(self._tabs) + 1

		local tab = CreateFrame('Button', unique_name(), self._frame)
		tab.id = id
		tab.group = self
		tab:SetHeight(24)
		set_panel_style(tab)
		local dock = tab:CreateTexture(nil, 'OVERLAY')
		dock:SetHeight(3)
		if self._orientation == 'UP' then
			dock:SetPoint('BOTTOMLEFT', 1, -1)
			dock:SetPoint('BOTTOMRIGHT', -1, -1)
		elseif self._orientation == 'DOWN' then
			dock:SetPoint('TOPLEFT', 1, 1)
			dock:SetPoint('TOPRIGHT', -1, 1)
		end
		dock:SetTexture(EasyAH.color.panel.background())
		tab.dock = dock
		local highlight = tab:CreateTexture(nil, 'HIGHLIGHT')
		highlight:SetAllPoints()
		highlight:SetTexture(1, 1, 1, .2)
		tab.highlight = highlight

		tab.text = tab:CreateFontString()
		tab.text:SetAllPoints()
		tab.text:SetJustifyH('CENTER')
		tab.text:SetJustifyV('MIDDLE')
		theme.font(tab.text, font_size.large, true)
		tab:SetFontString(tab.text)

		tab:SetText(text)

		tab:SetScript('OnClick', function(self)
			if self.id ~= self.group.selected then
				PlaySound('igCharacterInfoTab')
				self.group:select(self.id)
			end
		end)

		if getn(self._tabs) == 0 then
			if self._orientation == 'UP' then
				tab:SetPoint('BOTTOMLEFT', self._frame, 'TOPLEFT', 4, -1)
			elseif self._orientation == 'DOWN' then
				tab:SetPoint('TOPLEFT', self._frame, 'BOTTOMLEFT', 4, 1)
			end
		else
			if self._orientation == 'UP' then
				tab:SetPoint('BOTTOMLEFT', self._tabs[getn(self._tabs)], 'BOTTOMRIGHT', 4, 0)
			elseif self._orientation == 'DOWN' then
				tab:SetPoint('TOPLEFT', self._tabs[getn(self._tabs)], 'TOPRIGHT', 4, 0)
			end
		end

		tab:SetWidth(tab:GetFontString():GetStringWidth() + 14)

		tinsert(self._tabs, tab)
	end
	function mt.__index:select(id)
		self._selected = id
		self:update()
		do (self._on_select or pass)(id) end
	end
	function mt.__index:update()
		for _, tab in pairs(self._tabs) do
			if tab.group._selected == tab.id then
				tab.text:SetTextColor(EasyAH.color.label.enabled())
				tab:Disable()
				tab:SetBackdropColor(EasyAH.color.panel.background())
				tab.dock:Show()
				tab:SetHeight(29)
			else
				tab.text:SetTextColor(EasyAH.color.text.enabled())
				tab:Enable()
				tab:SetBackdropColor(EasyAH.color.content.background())
				tab.dock:Hide()
				tab:SetHeight(24)
			end
		end
	end
	function M.tabs(parent, orientation)
		local self = {
			_frame = parent,
			_orientation = orientation,
			_tabs = T.acquire(),
		}
	    return setmetatable(self, mt)
	end
end

function M.editbox(parent)
    local editbox = CreateFrame('EditBox', nil, parent)
    editbox:SetAutoFocus(false)
    editbox:SetTextInsets(4, 4, 2, 2)
    editbox:SetMaxLetters(0) -- 0 = unlimited (nil is rejected by 3.3.5a)
    editbox:SetHeight(24)
    editbox:SetTextColor(0, 0, 0, 0)
    set_content_style(editbox)
    -- 3.3.5a: handlers get the widget as `self`; the callbacks receive it too
    -- (editbox.change(self, user_input), editbox.char(self, char), ...).
    editbox:SetScript('OnEscapePressed', function(self)
        self:ClearFocus()
	    do (self.escape or pass)(self) end
    end)
    editbox:SetScript('OnEnterPressed', function(self) (self.enter or pass)(self) end)
    editbox:SetScript('OnEditFocusGained', function(self)
	    if self.block_focus then
		    self.block_focus = false
		    self:ClearFocus()
		    return
	    end
	    self.overlay:Hide()
	    self:SetTextColor(EasyAH.color.text.enabled())
	    self.focused = true
	    self:HighlightText()
	    do (self.focus_gain or pass)(self) end
    end)
    editbox:SetScript('OnEditFocusLost', function(self)
	    self.overlay:Show()
	    self:SetTextColor(0, 0, 0, 0)
	    self.focused = false
	    self:HighlightText(0, 0)
	    self:SetScript('OnUpdate', nil)
	    do (self.focus_loss or pass)(self) end
    end)
    local function repair_text(self)
        if self.repairing_encoding then return false end
        local text = self:GetText()
        local fixed = EasyAH.fix_text_encoding(text)
        if fixed == text then return false end
        local cursor = self.GetCursorPosition and self:GetCursorPosition()
        self.repairing_encoding = true
        self:SetText(fixed)
        self.repairing_encoding = false
        if cursor and self.SetCursorPosition then self:SetCursorPosition(cursor) end
        return true
    end
    editbox:SetScript('OnTextChanged', function(self, user_input)
        if repair_text(self) then return end
	    self.overlay:SetText(self.formatter and self.formatter(self:GetText()) or self:GetText())
	    do (self.change or pass)(self, user_input) end
    end)
    editbox:SetScript('OnChar', function(self, char)
        repair_text(self)
        do (self.char or pass)(self, char) end
    end)
    do
        local last_click = T.map('t', 0)
        editbox:SetScript('OnMouseDown', function(self, button)
	        if button == 'RightButton' then
		        self:SetText('')
		        self:ClearFocus()
		        self.block_focus = true
	        else
	            local x, y = GetCursorPosition()
	            -- local offset = x - editbox:GetLeft()*editbox:GetEffectiveScale() TODO use a fontstring to measure getstringwidth for structural highlighting
	            -- or use an overlay with itemlinks
	            if GetTime() - last_click.t < .5 and x == last_click.x and y == last_click.y then
	                EasyAH.thread(function() editbox:HighlightText() end)
	            end
	            T.wipe(last_click)
	            last_click.t = GetTime()
	            last_click.x = x
	            last_click.y = y
	        end
        end)
    end
    function editbox:SetAlignment(alignment)
	    self:SetJustifyH(alignment)
	    self.overlay:SetJustifyH(alignment)
    end
    function editbox:SetFontSize(size)
	    self:SetFont(font, size)
	    self.overlay:SetFont(font, size)
    end
    local overlay = label(editbox)
    overlay:SetPoint('LEFT', 4, 0)
    overlay:SetPoint('RIGHT', -4, 0)
    overlay:SetTextColor(EasyAH.color.text.enabled())
    editbox.overlay = overlay
    editbox:SetAlignment('LEFT')
    editbox:SetFontSize(font_size.medium)
    return editbox
end

do
	function M.status_bar(parent)
	    local self = CreateFrame('Frame', nil, parent)
	    local level = parent:GetFrameLevel()
	    self:SetFrameLevel(level + 1)
	    do
	        local status_bar = CreateFrame('StatusBar', nil, self, 'TextStatusBar')
	        status_bar:SetOrientation('HORIZONTAL')
	        status_bar:SetMinMaxValues(0, 1)
	        status_bar:SetAllPoints()
	        status_bar:SetStatusBarTexture([[Interface\TargetingFrame\UI-StatusBar]])
	        status_bar:SetStatusBarColor(.5, .35, .15, .75)
	        status_bar:SetFrameLevel(level + 2)
	        self.secondary_status_bar = status_bar
	    end
	    do
	        local status_bar = CreateFrame('StatusBar', nil, self, 'TextStatusBar')
	        status_bar:SetOrientation('HORIZONTAL')
	        status_bar:SetMinMaxValues(0, 1)
	        status_bar:SetAllPoints()
	        status_bar:SetStatusBarTexture([[Interface\TargetingFrame\UI-StatusBar]])
	        status_bar:SetStatusBarColor(.15, .32, .48, .85)
	        status_bar:SetFrameLevel(level + 3)
	        self.primary_status_bar = status_bar
	    end
	    do
	        local text_frame = CreateFrame('Frame', nil, self)
	        text_frame:SetFrameLevel(level + 4)
	        text_frame:SetAllPoints(self)
	        local text = label(text_frame, font_size.medium)
	        text:SetTextColor(EasyAH.color.text.enabled())
	        text:SetPoint('CENTER', 0, 0)
	        self.text = text
	    end
	    function self:update_status(primary_status, secondary_status)
	        if primary_status then
	            self.primary_status_bar:SetValue(primary_status)
	        end
	        if secondary_status then
	            self.secondary_status_bar:SetValue(secondary_status)
	        end
	    end
	    function self:set_text(text)
	        self.text:SetText(text)
	    end
	    return self
	end
end

function M.item(parent)
    local item = CreateFrame('Frame', nil, parent)
    set_size(item, 260, 40)
    local btn = CreateFrame('CheckButton', unique_name(), item, 'ActionButtonTemplate')
    item.button = btn
    btn:SetPoint('LEFT', 2, .5)
    do local highlight = btn:GetHighlightTexture(); if highlight then highlight:SetTexture(nil) end end
    btn:RegisterForClicks()
    item.texture = _G[btn:GetName() .. 'Icon']
    item.texture:SetTexCoord(.06, .94, .06, .94)
    item.name = label(btn, font_size.medium)
    item.name:SetJustifyH('LEFT')
    item.name:SetPoint('LEFT', btn, 'RIGHT', 10, 0)
    item.name:SetPoint('RIGHT', item, 'RIGHT', -10, .5)
    item.count = _G[btn:GetName() .. 'Count']
    item.count:SetTextHeight(14)
    return item
end

function M.label(parent, size)
    local label = parent:CreateFontString()
    theme.font(label, size or font_size.small, true)
    return label
end

function M.horizontal_line(parent, y_offset, inverted_color)
    local texture = parent:CreateTexture()
    texture:SetPoint('TOPLEFT', parent, 'TOPLEFT', 2, y_offset)
    texture:SetPoint('TOPRIGHT', parent, 'TOPRIGHT', -2, y_offset)
    texture:SetHeight(1)
    texture:SetTexture(EasyAH.color.panel.border())
    return texture
end

function M.vertical_line(parent, x_offset, top_offset, bottom_offset, inverted_color)
    local texture = parent:CreateTexture()
    texture:SetPoint('TOPLEFT', parent, 'TOPLEFT', x_offset, top_offset or -2)
    texture:SetPoint('BOTTOMLEFT', parent, 'BOTTOMLEFT', x_offset, bottom_offset or 2)
    texture:SetWidth(1)
    texture:SetTexture(EasyAH.color.panel.border())
    return texture
end

function M.dropdown(parent)
    local dropdown = CreateFrame('Frame', unique_name(), parent, 'UIDropDownMenuTemplate')
	set_content_style(dropdown, 0, 0, 4, 4)

    _G[dropdown:GetName() .. 'Left']:Hide()
    _G[dropdown:GetName() .. 'Middle']:Hide()
    _G[dropdown:GetName() .. 'Right']:Hide()

    local button = _G[dropdown:GetName() .. 'Button']
    button:ClearAllPoints()
    button:SetScale(.9)
    button:SetPoint('RIGHT', dropdown, 0, 0)
    dropdown.button = button

    local text = _G[dropdown:GetName() .. 'Text']
    text:ClearAllPoints()
    text:SetPoint('RIGHT', button, 'LEFT', -2, 0)
    text:SetPoint('LEFT', 8, 0)
    theme.font(text, font_size.medium)

    return dropdown
end

function M.slider(parent)

    local slider = CreateFrame('Slider', nil, parent)
    slider:SetOrientation('HORIZONTAL')
    slider:SetHeight(6)
    slider:SetHitRectInsets(0, 0, -12, -12)
    slider:SetValue(0)

    slider:SetBackdrop({bgFile=[[Interface\Buttons\WHITE8X8]]})
    slider:SetBackdropColor(EasyAH.color.panel.border())
    local thumb_texture = slider:CreateTexture(nil, 'ARTWORK')
    thumb_texture:SetPoint('CENTER', 0, 0)
    thumb_texture:SetTexture([[Interface\Buttons\UI-SliderBar-Button-Horizontal]])
    set_size(thumb_texture, 22, 22)
    slider:SetThumbTexture(thumb_texture)

    local label = slider:CreateFontString(nil, 'OVERLAY')
    -- Single anchor only (no right-side point): the label sizes to its own
    -- text and never word-wraps/clips, regardless of how long the caption is.
    label:SetPoint('BOTTOMLEFT', slider, 'TOPLEFT', -3, 8)
    label:SetJustifyH('LEFT')
    label:SetHeight(13)
    label:SetFont(font, font_size.small)
    label:SetTextColor(EasyAH.color.label.enabled())

    local editbox = editbox(slider)
    editbox:SetPoint('LEFT', slider, 'RIGHT', 5, 0)
    -- Wide/small enough to fit decimal coefficients (e.g. 0.94) and large
    -- whole numbers (e.g. 10000) without the client clipping the text.
    set_size(editbox, 60, 18)
    editbox:SetAlignment('CENTER')
    editbox:SetFontSize(font_size.medium)

    slider.label = label
    slider.editbox = editbox
    return slider
end

function M.checkbox(parent)
    local checkbox = CreateFrame('CheckButton', nil, parent, 'UICheckButtonTemplate')
    set_size(checkbox, 20)
    return checkbox
end

do
	local editbox = CreateFrame'EditBox'
	editbox:SetAutoFocus(false)
	function M.clear_focus()
		editbox:SetFocus()
		editbox:ClearFocus()
	end
end

function M.percentage_historical(pct, bid)
	local text = (pct > 10000 and '>10000' or pct) .. '%'
	if bid then
		return EasyAH.color.gray(text)
	elseif pct < 50 then
		return EasyAH.color.blue(text)
	elseif pct < 80 then
		return EasyAH.color.green(text)
	elseif pct < 110 then
		return EasyAH.color.yellow(text)
	elseif pct < 135 then
		return EasyAH.color.orange(text)
	else
		return EasyAH.color.red(text)
	end
end
