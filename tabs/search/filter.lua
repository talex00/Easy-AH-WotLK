EasyAH_module 'EasyAH.tabs.search'

local T = require 'T'
local EasyAH = require 'EasyAH'
local info = require 'EasyAH.util.info'
local money = require 'EasyAH.util.money'
local filter_util = require 'EasyAH.util.filter'

local post_filter = {}
local post_filter_index = 0

function valid_level(str)
	local level = tonumber(str)
	-- 3.3.5a: level cap is 80 (was 60 in 1.12)
	return level and EasyAH.bounded(1, 80, level)
end

function valid_ilvl(str)
	local level = tonumber(str)
	return level and EasyAH.bounded(1, 400, level)
end

blizzard_query = setmetatable(T.acquire(), {
	__index = function(_, key)
		if key == 'name' then
			return name_input:GetText()
		elseif key == 'exact' then
			return exact_checkbox:GetChecked()
		elseif key == 'min_level' then
			return tonumber(min_level_input:GetText())
		elseif key == 'max_level' then
			return tonumber(max_level_input:GetText())
		elseif key == 'min_ilvl' then
			return min_ilvl_input and tonumber(min_ilvl_input:GetText())
		elseif key == 'max_ilvl' then
			return max_ilvl_input and tonumber(max_ilvl_input:GetText())
		elseif key == 'usable' then
			return usable_checkbox:GetChecked()
		elseif key == 'class' then
			local class_index = UIDropDownMenu_GetSelectedValue(class_dropdown)
			return class_index ~= 0 and class_index or nil
		elseif key == 'subclass' then
			local subclass_index = UIDropDownMenu_GetSelectedValue(subclass_dropdown)
			return subclass_index ~= 0 and subclass_index or nil
		elseif key == 'slot' then
			local slot_index = UIDropDownMenu_GetSelectedValue(slot_dropdown)
			return (slot_index or 0) > 0 and slot_index or nil
		elseif key == 'quality' then
			local quality_code = UIDropDownMenu_GetSelectedValue(quality_dropdown)
			return (quality_code or -1) >= 0 and quality_code or nil
		end
	end,
	__newindex = function(_, key, value)
		if key == 'name' then
			name_input:SetText(value)
		elseif key == 'exact' then
			exact_checkbox:SetChecked(value)
		elseif key == 'min_level' then
			min_level_input:SetText(value)
		elseif key == 'max_level' then
			max_level_input:SetText(value)
		elseif key == 'min_ilvl' then
			if min_ilvl_input then min_ilvl_input:SetText(value) end
		elseif key == 'max_ilvl' then
			if max_ilvl_input then max_ilvl_input:SetText(value) end
		elseif key == 'usable' then
			usable_checkbox:SetChecked(value)
		elseif key == 'class' then
			UIDropDownMenu_Initialize(class_dropdown, initialize_class_dropdown)
			UIDropDownMenu_SetSelectedValue(class_dropdown, value)
		elseif key == 'subclass' then
			UIDropDownMenu_Initialize(subclass_dropdown, initialize_subclass_dropdown)
			UIDropDownMenu_SetSelectedValue(subclass_dropdown, value)
		elseif key == 'slot' then
			UIDropDownMenu_Initialize(slot_dropdown, initialize_slot_dropdown)
			UIDropDownMenu_SetSelectedValue(slot_dropdown, value)
		elseif key == 'quality' then
			UIDropDownMenu_Initialize(quality_dropdown, initialize_quality_dropdown)
			UIDropDownMenu_SetSelectedValue(quality_dropdown, value)
		end
	end,
})

function update_form()
	if GetAuctionItemSubClasses(blizzard_query.class or 0) then
		subclass_dropdown.button:Enable()
	else
		subclass_dropdown.button:Disable()
	end

	if blizzard_query.class == 2 then
		slot_dropdown.button:Enable()
	else
		slot_dropdown.button:Disable()
	end

	if blizzard_query.exact then
		usable_checkbox:Disable()
		for key in pairs(T.temp-T.set('min_level', 'max_level', 'min_ilvl', 'max_ilvl')) do
			if _M[key .. '_input'] then
				_M[key .. '_input']:EnableMouse(false)
				_M[key .. '_input']:ClearFocus()
			end
		end
		for key in pairs(T.temp-T.set('class', 'subclass', 'slot', 'quality')) do
			_M[key .. '_dropdown'].button:Disable()
		end
		CloseDropDownMenus()
	else
		usable_checkbox:Enable()
		for key in pairs(T.temp-T.set('min_level', 'max_level', 'min_ilvl', 'max_ilvl')) do
			if _M[key .. '_input'] then
				_M[key .. '_input']:EnableMouse(true)
			end
		end
		class_dropdown.button:Enable()
		quality_dropdown.button:Enable()
	end

	if EasyAH.any(T.temp-T.list('min_level', 'max_level', 'min_ilvl', 'max_ilvl', 'usable', 'class', 'subclass', 'slot', 'quality'), function(key) return blizzard_query[key] end) then
		exact_checkbox:Disable()
	else
		exact_checkbox:Enable()
	end
end

function get_filter_builder_query()
	local filter_string

	local function add(part)
		if part then
			filter_string = filter_string and filter_string .. '/' .. part or part
		end
	end

	local name = blizzard_query.name
	if not EasyAH.index(filter_util.parse_filter_string(name), 'blizzard', 'name') then
		name = filter_util.quote(name)
	end
	add((name ~= '' or blizzard_query.exact) and name)

	add(blizzard_query.exact and 'exact')
	add(blizzard_query.min_level or blizzard_query.max_level and 1)
	add(blizzard_query.max_level)
	add(blizzard_query.usable and 'usable')

	local classes = T.temp-T.list(GetAuctionItemClasses())
	if blizzard_query.class and blizzard_query.class > 0 then
		add(strlower(classes[blizzard_query.class]))
	end
	local subclasses = T.temp-T.list(GetAuctionItemSubClasses(blizzard_query.class or 0))
	if blizzard_query.subclass and blizzard_query.subclass > 0 then
		add(strlower(subclasses[blizzard_query.subclass]))
	end
	local slot_index = blizzard_query.slot
	if slot_index then
		-- 3.3.5a: GetAuctionInvTypes returns (token, display) pairs, use the helper
		local slots = T.temp-info.item_slots(blizzard_query.class or 0, blizzard_query.subclass or 0)
		if slots[slot_index] then
			add(strlower(slots[slot_index]))
		end
	end

	local quality = blizzard_query.quality
	if quality and quality >= 0 then
		add(strlower(_G['ITEM_QUALITY' .. quality .. '_DESC']))
	end

	if blizzard_query.min_ilvl then
		add('min-ilvl/' .. blizzard_query.min_ilvl)
	end
	if blizzard_query.max_ilvl then
		add('max-ilvl/' .. blizzard_query.max_ilvl)
	end

	local post_filter_string = filter_util.filter_string(post_filter)
	add(post_filter_string ~= '' and post_filter_string)

	return filter_string or ''
end

function set_form(filter)
	clear_form()
	for _, component in ipairs(filter.components) do
		if component[1] == 'blizzard' then
			blizzard_query[component[2]] = component[4]
		elseif component[2] == 'min-ilvl' then
			blizzard_query.min_ilvl = component[4]
		elseif component[2] == 'max-ilvl' then
			blizzard_query.max_ilvl = component[4]
		else
			add_component(component)
		end
	end
end

function clear_form()
	blizzard_query.name = ''
	name_input:ClearFocus()
	blizzard_query.exact = false
	blizzard_query.min_level = ''
	min_level_input:ClearFocus()
	blizzard_query.max_level = ''
	max_level_input:ClearFocus()
	blizzard_query.min_ilvl = ''
	if min_ilvl_input then min_ilvl_input:ClearFocus() end
	blizzard_query.max_ilvl = ''
	if max_ilvl_input then max_ilvl_input:ClearFocus() end
	blizzard_query.usable = false
	UIDropDownMenu_ClearAll(class_dropdown)
	UIDropDownMenu_ClearAll(subclass_dropdown)
	UIDropDownMenu_ClearAll(slot_dropdown)
	UIDropDownMenu_ClearAll(quality_dropdown)
	T.wipe(post_filter)
	post_filter_index = 0
end

function M.select_category_by_name(pattern)
	local classes = T.temp-T.list(GetAuctionItemClasses())
	for i, class_name in ipairs(classes) do
		if strfind(strlower(class_name), strlower(pattern)) then
			UIDropDownMenu_SetSelectedValue(class_dropdown, i)
			UIDropDownMenu_ClearAll(subclass_dropdown)
			UIDropDownMenu_Initialize(subclass_dropdown, initialize_subclass_dropdown)
			UIDropDownMenu_ClearAll(slot_dropdown)
			UIDropDownMenu_Initialize(slot_dropdown, initialize_slot_dropdown)
			update_form()
			return true
		end
	end
	return false
end

function M.select_glyphs()
	if not select_category_by_name('glyph') then
		select_category_by_name('символ')
	end
end

function M.select_gems()
	if not select_category_by_name('gem') and not select_category_by_name('самоцвет') then
		select_category_by_name('камн')
	end
end

function import_filter_string()
	local filter, error = filter_util.parse_filter_string(EasyAH.select(3, strfind(search_box:GetText(), '^([^;]*)')))
	if filter or EasyAH.print(error) then
		set_form(filter)
	end
	update_form()
end

function export_filter_string()
	set_filter(get_filter_builder_query())
end

-- add_component keeps working so importing an existing saved/favorite search
-- that happens to contain an advanced predicate (from before this panel was
-- removed) still preserves it in the exported filter string, even though
-- there's no UI left to add new ones by hand.
function add_component(component)
	post_filter_index = post_filter_index + 1
	tinsert(post_filter, post_filter_index, component)
end

function initialize_class_dropdown()
	-- 3.3.5a: UIDropDownMenu calls func(button, arg1, arg2, checked), no 'this'
	local function on_click(button)
		if button.value ~= blizzard_query.class then
			UIDropDownMenu_SetSelectedValue(class_dropdown, button.value)
			UIDropDownMenu_ClearAll(subclass_dropdown)
			UIDropDownMenu_Initialize(subclass_dropdown, initialize_subclass_dropdown)
			UIDropDownMenu_ClearAll(slot_dropdown)
			UIDropDownMenu_Initialize(slot_dropdown, initialize_slot_dropdown)
			update_form()
		end
	end
	UIDropDownMenu_AddButton(T.map('text', ALL, 'value', 0, 'func', on_click))
	for i, class in ipairs(T.temp-T.list(GetAuctionItemClasses())) do
		UIDropDownMenu_AddButton(T.map('text', class, 'value', i, 'func', on_click))
	end
end

function initialize_subclass_dropdown()
	local function on_click(button)
		if button.value ~= blizzard_query.subclass then
			UIDropDownMenu_SetSelectedValue(subclass_dropdown, button.value)
			update_form()
		end
	end
	UIDropDownMenu_AddButton(T.map('text', ALL, 'value', 0, 'func', on_click))
	for i, subclass in ipairs(T.temp-T.list(GetAuctionItemSubClasses(blizzard_query.class or 0))) do
		UIDropDownMenu_AddButton(T.map('text', subclass, 'value', i, 'func', on_click))
	end
end

function initialize_slot_dropdown()
	local function on_click(button)
		UIDropDownMenu_SetSelectedValue(slot_dropdown, button.value)
		update_form()
	end
	UIDropDownMenu_AddButton(T.map('text', ALL, 'value', 0, 'func', on_click))
	-- 3.3.5a: the query index of a slot is its position in the (token, display) pair list
	for i, slot in ipairs(T.temp-info.item_slots(blizzard_query.class == 2 and 2 or 0, blizzard_query.subclass or 0)) do
		UIDropDownMenu_AddButton(T.map('text', slot, 'value', i, 'func', on_click))
	end
end

function initialize_quality_dropdown()
	local function on_click(button)
		UIDropDownMenu_SetSelectedValue(quality_dropdown, button.value)
		update_form()
	end
	UIDropDownMenu_AddButton(T.map('text', ALL, 'value', -1, 'func', on_click))
	for i = 0, 4 do
		UIDropDownMenu_AddButton(T.map('text', _G['ITEM_QUALITY' .. i .. '_DESC'], 'value', i, 'func', on_click))
	end
end
