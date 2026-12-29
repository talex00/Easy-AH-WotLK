-- Minimal WoW 3.3.5a environment mock for load/smoke testing EasyAH (Lua 5.1)
local G = _G
HARNESS = {errors = {}, unknown_globals = {}, unknown_methods = {}, chat = {}, events = {}, frames = {}, now = 1000, calls = {}}
local H = HARNESS

-- Lua aliases provided by WoW
strlower, strupper, strfind, strsub, strlen, strrep, strmatch, strbyte, strchar, strrev = string.lower, string.upper, string.find, string.sub, string.len, string.rep, string.match, string.byte, string.char, string.reverse
format, gsub, gmatch = string.format, string.gsub, string.gmatch
tinsert, tremove, sort, getn = table.insert, table.remove, table.sort, table.getn
floor, ceil, abs, max, min, mod, sqrt, random, exp, log, log10, pow, deg, rad, sin, cos, tan, frexp, ldexp = math.floor, math.ceil, math.abs, math.max, math.min, math.fmod, math.sqrt, math.random, math.exp, math.log, math.log10, math.pow, math.deg, math.rad, math.sin, math.cos, math.tan, math.frexp, math.ldexp
date, time = os.date, os.time
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
table.wipe = wipe
function tContains(t, v) for _, x in pairs(t) do if x == v then return 1 end end end
function strtrim(s, chars) chars = chars or ' \t\r\n'; local p = '[' .. chars:gsub('%p', '%%%0') .. ']'; return (s:gsub('^' .. p .. '+', ''):gsub(p .. '+$', '')) end
function strsplit(sep, s, limit)
  local res, n = {}, 0
  local pos = 1
  while true do
    if limit and n == limit - 1 then n = n + 1; res[n] = s:sub(pos); break end
    local a, b = string.find(s, sep, pos, true)
    if not a then n = n + 1; res[n] = s:sub(pos); break end
    n = n + 1; res[n] = s:sub(pos, a - 1); pos = b + 1
  end
  return unpack(res, 1, n)
end
function strjoin(sep, ...) return table.concat({...}, sep) end
function debugstack() return debug.traceback() end
function debugprofilestop() return H.now * 1000 end
local error_handler = function(e) tinsert(H.errors, tostring(e)) end
function geterrorhandler() return error_handler end
function seterrorhandler(f) error_handler = f end
function securecall(f, ...) if type(f) == 'string' then f = G[f] end return f(...) end
function issecurevariable() return true end
function issecure() return true end
function hooksecurefunc(tbl, name, hook)
  if type(tbl) == 'string' then tbl, name, hook = G, tbl, name end
  local orig = tbl[name]
  assert(type(orig) == 'function', 'hooksecurefunc: ' .. tostring(name) .. ' is not a function')
  tbl[name] = function(...)
    local r = {n = 0}
    local function pack(...) r.n = select('#', ...); for i = 1, r.n do r[i] = select(i, ...) end end
    pack(orig(...))
    hook(...)
    return unpack(r, 1, r.n)
  end
end

-- ===== widgets =====
local Widget = {}
local WidgetMT = {}
local all_frames = H.frames
local named = {}
local event_registry = {}

local function new_widget(otype, name, parent, template)
  local w = setmetatable({__otype = otype, __parent = parent, __scripts = {}, __shown = true, __w = 0, __h = 0, __children = {}, __attrs = {}, __points = 0, __enabled = true}, WidgetMT)
  if name then
    if parent and parent.GetName and parent:GetName() then name = name:gsub('%$parent', parent:GetName()) else name = name:gsub('%$parent', '') end
    w.__name = name
    rawset(G, name, w)
    named[name] = w
  end
  if parent then tinsert(parent.__children, w) end
  tinsert(all_frames, w)
  if template then
    for t in string.gmatch(template, '[^,%s]+') do
      if t == 'GameTooltipTemplate' then w.__tooltip = true; w.__lines = {} end
      if t == 'UIDropDownMenuTemplate' then w.__h = 32 end
    end
  end
  return w
end
H.new_widget = new_widget

function WidgetMT.__index(w, k)
  local m = Widget[k]
  if m then return m end
  if type(k) == 'string' and k:match('^[A-Z]') then
    H.unknown_methods[w.__otype .. ':' .. k] = (H.unknown_methods[w.__otype .. ':' .. k] or 0) + 1
    return function() end
  end
  return nil
end

local function child(w, suffix, otype)
  local nm = w.__name and (w.__name .. suffix)
  if nm and named[nm] then return named[nm] end
  local c = new_widget(otype or 'Texture', nm, w)
  w['__child' .. suffix] = c
  return c
end

function Widget:GetName() return self.__name end
function Widget:GetParent() return self.__parent end
function Widget:SetParent(p) self.__parent = p end
function Widget:GetObjectType() return self.__otype end
function Widget:IsObjectType(t) return self.__otype == t or t == 'Frame' or t == 'Region' end
function Widget:SetScript(name, f)
  self.__scripts[name] = f
  if name == 'OnLoad' and f then f(self) end
end
function Widget:GetScript(name) return self.__scripts[name] end
function Widget:HookScript(name, f)
  local orig = self.__scripts[name]
  self.__scripts[name] = function(...) if orig then orig(...) end return f(...) end
end
function Widget:HasScript(name) return true end
local function run_script(self, name, ...)
  local f = self.__scripts[name]
  if f then
    local ok, err = xpcall(function(...) return f(...) end, debug.traceback, self, ...)
    if not ok then tinsert(H.errors, 'script ' .. name .. ' of ' .. tostring(self.__name or self.__otype) .. ': ' .. tostring(err)) end
  end
end
H.run_script = run_script
-- xpcall in 5.1 does not pass args; wrap
run_script = function(self, name, ...)
  local f = self.__scripts[name]
  if f then
    local args, n = {...}, select('#', ...)
    local ok, err = xpcall(function() return f(self, unpack(args, 1, n)) end, debug.traceback)
    if not ok then tinsert(H.errors, 'script ' .. name .. ' of ' .. tostring(self.__name or self.__otype) .. ': ' .. tostring(err)) end
  end
end
H.run_script = run_script
function Widget:IsShown() return self.__shown and 1 or nil end
function Widget:IsVisible()
  local w = self
  while w do
    if not w.__shown then return nil end
    w = w.__parent
  end
  return 1
end
function Widget:Show()
  if self.__shown then return end
  self.__shown = true
  if self:IsVisible() then run_script(self, 'OnShow') end
end
function Widget:Hide()
  if not self.__shown then return end
  local was = self:IsVisible()
  self.__shown = false
  if was then run_script(self, 'OnHide') end
end
function Widget:SetShown(v) error('SetShown does not exist in 3.3.5a') end
function Widget:SetSize(w, h) self.__w, self.__h = w, h end -- exists in 3.3.5a
function Widget:SetWidth(v) self.__w = v end
function Widget:SetHeight(v) self.__h = v end
function Widget:GetWidth() return self.__w or 0 end
function Widget:GetHeight() return self.__h or 0 end
function Widget:GetSize() return self.__w, self.__h end
function Widget:SetPoint(...) self.__points = self.__points + 1; local a = select(2, ...); if a ~= nil and type(a) ~= 'table' and type(a) ~= 'string' and type(a) ~= 'number' then error('SetPoint bad relative') end end
function Widget:ClearAllPoints() self.__points = 0 end
function Widget:GetNumPoints() return self.__points end
function Widget:GetPoint() return 'CENTER', nil, 'CENTER', 0, 0 end
function Widget:SetAllPoints() self.__points = 2 end
function Widget:GetLeft() return 0 end
function Widget:GetRight() return self.__w end
function Widget:GetTop() return 768 end
function Widget:GetBottom() return 0 end
function Widget:GetCenter() return 512, 384 end
function Widget:GetScale() return 1 end
function Widget:GetEffectiveScale() return 1 end
function Widget:GetAlpha() return 1 end
function Widget:GetFrameLevel() return 1 end
function Widget:GetFrameStrata() return 'MEDIUM' end
function Widget:GetID() return self.__id or 0 end
function Widget:SetID(id) self.__id = id end
function Widget:Enable() self.__enabled = true end
function Widget:Disable() self.__enabled = false end
function Widget:IsEnabled() return self.__enabled and 1 or nil end
function Widget:SetText(t)
  if t ~= nil and type(t) ~= 'string' and type(t) ~= 'number' then error('SetText: bad argument ' .. type(t), 2) end
  local old = self.__text
  self.__text = t and tostring(t)
  if self.__otype == 'EditBox' and (old or '') ~= (self.__text or '') then run_script(self, 'OnTextChanged', false) end
end
function Widget:SetFormattedText(fmt, ...) self.__text = format(fmt, ...) end
function Widget:GetText() return self.__text end
function Widget:GetNumber() return tonumber(self.__text or '') or 0 end
function Widget:SetNumber(n) self:SetText(tostring(n)) end
function Widget:SetChecked(v) self.__checked = v and 1 or nil end
function Widget:GetChecked() return self.__checked end
function Widget:SetValue(v)
  if type(v) ~= 'number' then error('SetValue: number expected', 2) end
  local lo, hi = self.__min or 0, self.__max or 1
  v = math.max(lo, math.min(hi, v))
  local old = self.__value
  self.__value = v
  if old ~= v then run_script(self, 'OnValueChanged', v) end
end
function Widget:GetValue() return self.__value or 0 end
function Widget:SetMinMaxValues(a, b) self.__min, self.__max = a, b end
function Widget:GetMinMaxValues() return self.__min or 0, self.__max or 1 end
function Widget:GetValueStep() return 1 end
function Widget:GetStringWidth() return #(self.__text or '') * 6 end
function Widget:GetStringHeight() return 12 end
function Widget:GetTextWidth() return #(self.__text or '') * 6 end
function Widget:GetFont() return self.__font or 'Fonts\\FRIZQT__.TTF', self.__fontsize or 12, '' end
function Widget:SetFont(f, size, flags)
  if type(f) ~= 'string' then error('SetFont: font path expected', 2) end
  if type(size) ~= 'number' then error('SetFont: size expected', 2) end
  if size ~= size or size <= 0 then
    error('SetFont(): invalid fontHeight: ' .. tostring(size) .. ', height must be > 0', 2)
  end
  self.__font, self.__fontsize = f, size
  return 1
end
function Widget:GetTextColor() return 1, 1, 1, 1 end
function Widget:SetTexture(t, ...) self.__texture = t; return 1 end
function Widget:GetTexture() return self.__texture end
function Widget:GetVertexColor() return 1, 1, 1, 1 end
function Widget:CreateTexture(name, layer) local t = new_widget('Texture', name, self); return t end
function Widget:CreateFontString(name, layer, inherits) local t = new_widget('FontString', name, self); return t end
function Widget:CreateTitleRegion() return new_widget('Region', nil, self) end
function Widget:GetRegions() return end
function Widget:GetChildren() return unpack(self.__children) end
function Widget:GetNumChildren() return #self.__children end
function Widget:RegisterEvent(e)
  if type(e) ~= 'string' then error('RegisterEvent: string expected', 2) end
  event_registry[e] = event_registry[e] or {}
  event_registry[e][self] = true
end
function Widget:UnregisterEvent(e) if event_registry[e] then event_registry[e][self] = nil end end
function Widget:UnregisterAllEvents() for _, r in pairs(event_registry) do r[self] = nil end end
function Widget:IsEventRegistered(e) return event_registry[e] and event_registry[e][self] end
function Widget:SetAttribute(k, v) self.__attrs[k] = v end
function Widget:GetAttribute(k) return self.__attrs[k] end
function Widget:Click(button) if self.__enabled then run_script(self, 'OnClick', button or 'LeftButton', false) end end
function Widget:GetNormalTexture() return child(self, 'NormalTexture') end
function Widget:GetHighlightTexture() return child(self, 'HighlightTexture') end
function Widget:GetPushedTexture() return child(self, 'PushedTexture') end
function Widget:GetDisabledTexture() return child(self, 'DisabledTexture') end
function Widget:GetCheckedTexture() return child(self, 'CheckedTexture') end
function Widget:GetThumbTexture() return self.__thumb or child(self, 'ThumbTexture') end
function Widget:SetThumbTexture(t) self.__thumb = type(t) == 'table' and t or nil end
function Widget:GetStatusBarTexture() return child(self, 'StatusBarTexture') end
function Widget:GetFontString() return self.__fs or child(self, 'Text', 'FontString') end
function Widget:SetFontString(fs) self.__fs = fs end
function Widget:SetNormalTexture(t)
  if t == nil then H.calls['SetNormalTexture(nil)'] = (H.calls['SetNormalTexture(nil)'] or 0) + 1 end
end
function Widget:HasFocus() return self.__focus end
function Widget:SetFocus() self.__focus = true; run_script(self, 'OnEditFocusGained') end
function Widget:ClearFocus() if self.__focus then self.__focus = nil; run_script(self, 'OnEditFocusLost') end end
function Widget:GetVerticalScroll() return 0 end
function Widget:GetVerticalScrollRange() return 0 end
function Widget:GetHorizontalScroll() return 0 end
function Widget:GetBackdrop() return self.__backdrop end
function Widget:SetBackdrop(b) self.__backdrop = b end
function Widget:GetBackdropColor() return 0, 0, 0, 1 end
function Widget:GetBackdropBorderColor() return 0, 0, 0, 1 end
function Widget:IsMouseOver() return nil end
function Widget:IsMouseEnabled() return 1 end
function Widget:GetHitRectInsets() return 0, 0, 0, 0 end
function Widget:GetMaxLetters() return self.__maxletters or 0 end
function Widget:SetMaxLetters(n) self.__maxletters = n end
function Widget:GetNumLetters() return #(self.__text or '') end
function Widget:GetCursorPosition() return 0 end
function Widget:IsProtected() return nil end
function Widget:GetButtonState() return 'NORMAL' end
function Widget:IsMultiLine() return nil end
function Widget:IsNumeric() return nil end
function Widget:IsAutoFocus() return nil end
function Widget:GetJustifyH() return 'LEFT' end
function Widget:GetJustifyV() return 'MIDDLE' end
function Widget:SetJustifyV(v) if v ~= 'TOP' and v ~= 'MIDDLE' and v ~= 'BOTTOM' then error('SetJustifyV: invalid value ' .. tostring(v), 2) end end
function Widget:SetJustifyH(v) if v ~= 'LEFT' and v ~= 'CENTER' and v ~= 'RIGHT' then error('SetJustifyH: invalid value ' .. tostring(v), 2) end end
-- tooltip
function Widget:SetOwner(owner, anchor) self.__owner = owner; self.__lines = {}; self:__sync() end
function Widget:GetOwner() return self.__owner end
function Widget:IsOwned(f) return self.__owner == f end
function Widget:ClearLines() self.__lines = {}; self:__sync() end
function Widget:NumLines() return #(self.__lines or {}) end
function Widget:AddLine(text, r, g, b, wrap) self.__lines = self.__lines or {}; tinsert(self.__lines, {text or '', nil}); self:__sync() end
function Widget:AddDoubleLine(l, r) self.__lines = self.__lines or {}; tinsert(self.__lines, {l or '', r or ''}); self:__sync() end
function Widget:__sync()
  if not self.__tooltip or not self.__name then return end
  for i = 1, 30 do
    local l = self.__lines[i]
    local left = G[self.__name .. 'TextLeft' .. i]
    local right = G[self.__name .. 'TextRight' .. i]
    left.__text = l and l[1] or nil
    right.__text = l and l[2] or nil
  end
end
local function tooltip_item(self, item_id, count)
  local it = H.items[item_id]
  self.__lines = {}
  self.__item = item_id
  if it then
    tinsert(self.__lines, {it.name})
    if it.bop then tinsert(self.__lines, {'Binds when picked up'}) end
    if it.charges then tinsert(self.__lines, {it.charges .. ' Charges'}) end
    if it.req and it.req > 1 then tinsert(self.__lines, {'Requires Level ' .. it.req}) end
  end
  self:__sync()
end
H.tooltip_item = tooltip_item
function Widget:SetHyperlink(link) local id = tonumber(tostring(link):match('item:(%d+)')); tooltip_item(self, id) end
function Widget:SetBagItem(bag, slot) local s = H.bags[bag] and H.bags[bag][slot]; if s then tooltip_item(self, s.id) else self.__lines = {}; self:__sync() end; return nil, nil end
function Widget:SetAuctionItem(t, i) local a = H.auction_lists[t] and H.auction_lists[t][i]; if a then tooltip_item(self, a.id) else self.__lines = {}; self:__sync() end end
function Widget:SetInventoryItem(unit, slot) self.__lines = {}; self:__sync(); return nil end
function Widget:SetAuctionSellItem() if H.sell then tooltip_item(self, H.sell.id) end end
function Widget:GetItem() local it = self.__item and H.items[self.__item]; if it then return it.name, H.link(self.__item) end end

-- template children via _G fallback (e.g. NameTextLeft1, NameButton, NameScrollBar)
setmetatable(G, {__index = function(t, k)
  if type(k) ~= 'string' then return nil end
  -- auto child of a named frame
  local best
  for name, w in pairs(named) do
    if #name < #k and k:sub(1, #name) == name and (not best or #name > #best) then best = name end
  end
  if best then
    local suffix = k:sub(#best + 1)
    local otype = (suffix:match('Text') or suffix:match('Label')) and 'FontString' or (suffix:match('Texture') or suffix:match('Left$') or suffix:match('Right$') or suffix:match('Middle$') or suffix:match('Icon$')) and 'Texture' or (suffix:match('ScrollBar$') and 'Slider') or 'Button'
    local c = new_widget(otype, k, named[best])
    return c
  end
  H.unknown_globals[k] = (H.unknown_globals[k] or 0) + 1
  return nil
end})

function CreateFrame(otype, name, parent, template)
  if type(otype) ~= 'string' then error('CreateFrame: type expected', 2) end
  local w = new_widget(otype, name, parent, template)
  if otype == 'GameTooltip' then w.__tooltip = true; w.__lines = {} end
  return w
end

function H.fire(event, ...)
  tinsert(H.events, event)
  local regs = event_registry[event]
  if not regs then return end
  local list = {}
  for f in pairs(regs) do tinsert(list, f) end
  for _, f in ipairs(list) do run_script(f, 'OnEvent', event, ...) end
end
function H.run(seconds, step)
  step = step or 0.1
  local t = 0
  while t < seconds do
    H.now = H.now + step
    t = t + step
    for _, f in ipairs(all_frames) do
      if f.__scripts.OnUpdate and f:IsVisible() then run_script(f, 'OnUpdate', step) end
    end
    -- deliver pending server events
    local pending = H.pending
    H.pending = {}
    for _, p in ipairs(pending) do H.fire(unpack(p)) end
  end
end
H.pending = {}
function H.later(...) tinsert(H.pending, {...}) end

UIParent = new_widget('Frame', 'UIParent', nil); UIParent.__w, UIParent.__h = 1024, 768
WorldFrame = new_widget('Frame', 'WorldFrame', nil)
GameTooltip = CreateFrame('GameTooltip', 'GameTooltip', UIParent, 'GameTooltipTemplate'); GameTooltip.__shown = false
ItemRefTooltip = CreateFrame('GameTooltip', 'ItemRefTooltip', UIParent, 'GameTooltipTemplate'); ItemRefTooltip.__shown = false
ShoppingTooltip1 = CreateFrame('GameTooltip', 'ShoppingTooltip1', UIParent, 'GameTooltipTemplate')
ShoppingTooltip2 = CreateFrame('GameTooltip', 'ShoppingTooltip2', UIParent, 'GameTooltipTemplate')
DEFAULT_CHAT_FRAME = new_widget('ScrollingMessageFrame', 'ChatFrame1', UIParent)
function DEFAULT_CHAT_FRAME:AddMessage(msg) tinsert(H.chat, tostring(msg)) end
ChatFrame1 = DEFAULT_CHAT_FRAME
UIErrorsFrame = new_widget('MessageFrame', 'UIErrorsFrame', UIParent)
DropDownList1 = new_widget('Button', 'DropDownList1', UIParent); DropDownList1.__shown = false
UISpecialFrames = {}
UIPanelWindows = {}
StaticPopupDialogs = {}
SlashCmdList = {}
hash_SlashCmdList = {}
STANDARD_TEXT_FONT = 'Fonts\\FRIZQT__.TTF'
UNIT_NAME_FONT = 'Fonts\\FRIZQT__.TTF'
DAMAGE_TEXT_FONT = 'Fonts\\FRIZQT__.TTF'
NUM_BAG_SLOTS = 4
UIDROPDOWNMENU_MAXBUTTONS = 32
UIDROPDOWNMENU_BUTTON_HEIGHT = 16
UIDROPDOWNMENU_MENU_LEVEL = 1
NUM_AUCTION_ITEMS_PER_PAGE = 50
COPPER_PER_SILVER, SILVER_PER_GOLD, COPPER_PER_GOLD = 100, 100, 10000
MAX_PLAYER_LEVEL = 80
ITEM_QUALITY_COLORS = {}
for i = -1, 7 do ITEM_QUALITY_COLORS[i] = {r = 1, g = 1, b = 1, hex = '|cffffffff'} end
RAID_CLASS_COLORS = {}
GameFontNormal, GameFontHighlight, GameFontNormalSmall, GameFontHighlightSmall, NumberFontNormal, ChatFontNormal = {}, {}, {}, {}, {}, {}

function StaticPopup_Show(which, a1, a2, data)
  local d = StaticPopupDialogs[which]
  if not d then error('StaticPopup_Show: unknown dialog ' .. tostring(which)) end
  H.popup = {which = which, data = data}
  local dialog = new_widget('Frame', 'StaticPopup1', UIParent)
  dialog.data = data
  if H.auto_accept_popup and d.OnAccept then d.OnAccept(dialog, data) end
  return dialog
end
function StaticPopup_Hide(which) H.popup = nil end
function StaticPopup_Visible(which) return H.popup and H.popup.which == which and 'StaticPopup1' or nil end
function ShowUIPanel(f) if f then f:Show() end end
function HideUIPanel(f) if f then f:Hide() end end
function CloseDropDownMenus() end
function HideDropDownMenu() end
function ToggleDropDownMenu(level, value, frame) if frame and frame.initialize then UIDropDownMenu_Initialize(frame, frame.initialize) end end
local dd_buttons = {}
function UIDropDownMenu_CreateInfo() return {} end
function UIDropDownMenu_Initialize(frame, init, displayMode, level, menuList)
  if not frame:GetName() then error('dropdown without name') end
  frame.initialize = init
  dd_buttons = {}
  frame.__h = 32
  if init then init(frame, level, menuList) end
end
function UIDropDownMenu_AddButton(info, level)
  local b = {}
  for k, v in pairs(info) do b[k] = v end
  if b.func and type(b.func) ~= 'function' then error('dropdown func must be a function') end
  tinsert(dd_buttons, b)
end
function UIDropDownMenu_SetSelectedValue(frame, value)
  frame.selectedValue = value
  for _, b in ipairs(dd_buttons) do if b.value == value then frame.__ddtext = b.text end end
end
function UIDropDownMenu_GetSelectedValue(frame) return frame.selectedValue end
function UIDropDownMenu_SetSelectedID(frame, id) frame.selectedID = id end
function UIDropDownMenu_GetSelectedID(frame) return frame.selectedID end
function UIDropDownMenu_ClearAll(frame) frame.selectedValue = nil; frame.selectedID = nil; frame.selectedName = nil end
function UIDropDownMenu_SetWidth(frame, width, padding) if type(frame) ~= 'table' then error('UIDropDownMenu_SetWidth(frame, width) in 3.3.5a', 2) end end
function UIDropDownMenu_SetText(frame, text) if type(frame) ~= 'table' then error('UIDropDownMenu_SetText(frame, text) in 3.3.5a', 2) end frame.__ddtext = text end
function UIDropDownMenu_GetText(frame) return frame.__ddtext end
function UIDropDownMenu_JustifyText(frame, j) if type(frame) ~= 'table' then error('UIDropDownMenu_JustifyText(frame, justify) in 3.3.5a', 2) end end
function UIDropDownMenu_EnableDropDown(frame) end
function UIDropDownMenu_DisableDropDown(frame) end
function UIDropDownMenu_Refresh(frame) end
-- simulate clicking a dropdown entry (3.3.5a calls func(button, arg1, arg2, checked))
function H.dropdown_click(frame, value)
  UIDropDownMenu_Initialize(frame, frame.initialize)
  for i, b in ipairs(dd_buttons) do
    if b.value == value then
      local button = {value = b.value, arg1 = b.arg1, arg2 = b.arg2, checked = b.checked, GetText = function() return b.text end, GetID = function() return i end}
      if b.func then b.func(button, b.arg1, b.arg2, b.checked) end
      return true
    end
  end
  return false
end
function FauxScrollFrame_Update(frame, numItems, numToDisplay, valueStep) return numItems > numToDisplay end
function FauxScrollFrame_GetOffset(frame) return frame.offset or 0 end
function FauxScrollFrame_SetOffset(frame, offset) frame.offset = offset end
function FauxScrollFrame_OnVerticalScroll(self, value, itemHeight, updateFunction)
  if type(self) ~= 'table' then error('FauxScrollFrame_OnVerticalScroll(self, value, itemHeight, updateFunction)', 2) end
  self.offset = floor(value / itemHeight + 0.5)
  if updateFunction then updateFunction(self) end
end
function GameTooltip_SetDefaultAnchor(tooltip, parent) tooltip:SetOwner(parent, 'ANCHOR_NONE') end
function ChatEdit_InsertLink(text) H.inserted_link = text; return true end
function ChatEdit_GetActiveWindow() return nil end
function DressUpItemLink(link) end
function SetItemRef(link, text, button, chatFrame) H.last_itemref = link end
function UseContainerItem(bag, slot) H.used = {bag, slot} end
function PlaySound() end
function PlaySoundFile() end
function GetTime() return H.now end
function GetLocale() return 'enUS' end
function GetRealmName() return 'TestRealm' end
function UnitName(u) if u == 'player' then return 'Tester' end end
function UnitFactionGroup(u) if u == 'player' then return 'Horde', 'Horde' end if u == 'npc' then return H.npc_faction end end
H.npc_faction = 'Horde'
function UnitLevel() return 80 end
function UnitClass() return 'Warrior', 'WARRIOR' end
function UnitRace() return 'Orc', 'Orc' end
function GetMoney() return H.money end
H.money = 5000000
function IsShiftKeyDown() return H.shift end
function IsControlKeyDown() return H.ctrl end
function IsAltKeyDown() return H.alt end
function IsModifiedClick() return nil end
function GetCursorPosition() return 500, 400 end
function GetMouseFocus() return nil end
function GetCVar() return nil end
function SetCVar() end
function IsAddOnLoaded(name) return H.loaded_addons[name] end
H.loaded_addons = {}
function GetAddOnMetadata(name, field) if field == 'Version' then return '3.3.5a-port1' end end
function GetItemQualityColor(q) return 1, 1, 1, '|cffffffff' end
function GetBuildInfo() return '3.3.5', '12340', 'Jun 24 2010', 30300 end
function InCombatLockdown() return nil end
function RegisterAddonMessagePrefix() end

-- ===== items =====
H.items = {
  [2589] = {name = 'Linen Cloth', quality = 1, ilvl = 5, req = 0, class = 'Trade Goods', subclass = 'Cloth', stack = 20, equip = '', tex = 'Interface\\Icons\\INV_Fabric_Linen_01', price = 13},
  [33470] = {name = 'Frostweave Cloth', quality = 1, ilvl = 80, req = 0, class = 'Trade Goods', subclass = 'Cloth', stack = 20, equip = '', tex = 'Interface\\Icons\\INV_Fabric_Frostweave', price = 120},
  [36926] = {name = 'Shadow Crystal', quality = 2, ilvl = 80, req = 0, class = 'Gem', subclass = 'Simple', stack = 20, equip = '', tex = 'x', price = 0},
  [39682] = {name = 'Healthy Bracers', quality = 2, ilvl = 200, req = 80, class = 'Armor', subclass = 'Cloth', stack = 1, equip = 'INVTYPE_WRIST', tex = 'x', price = 30000},
  [44323] = {name = 'Dusky Leather Gloves', quality = 3, ilvl = 187, req = 78, class = 'Armor', subclass = 'Leather', stack = 1, equip = 'INVTYPE_HAND', tex = 'x', price = 40000},
  [34052] = {name = 'Dream Shard', quality = 3, ilvl = 80, req = 0, class = 'Trade Goods', subclass = 'Enchanting', stack = 20, equip = '', tex = 'x', price = 0},
  [34054] = {name = 'Infinite Dust', quality = 1, ilvl = 80, req = 0, class = 'Trade Goods', subclass = 'Enchanting', stack = 20, equip = '', tex = 'x', price = 0},
  [34055] = {name = 'Greater Cosmic Essence', quality = 2, ilvl = 80, req = 0, class = 'Trade Goods', subclass = 'Enchanting', stack = 20, equip = '', tex = 'x', price = 0},
  [34056] = {name = 'Lesser Cosmic Essence', quality = 2, ilvl = 80, req = 0, class = 'Trade Goods', subclass = 'Enchanting', stack = 20, equip = '', tex = 'x', price = 0},
  [34057] = {name = 'Abyss Crystal', quality = 4, ilvl = 80, req = 0, class = 'Trade Goods', subclass = 'Enchanting', stack = 20, equip = '', tex = 'x', price = 0},
  [34053] = {name = 'Small Dream Shard', quality = 3, ilvl = 80, req = 0, class = 'Trade Goods', subclass = 'Enchanting', stack = 20, equip = '', tex = 'x', price = 0},
}
function H.link(id) local it = H.items[id]; return it and format('|cffffffff|Hitem:%d:0:0:0:0:0:0:0:80|h[%s]|h|r', id, it.name) end
function GetItemInfo(x)
  local id
  if type(x) == 'number' then id = x
  elseif type(x) == 'string' then
    id = tonumber(x:match('item:(%-?%d+)'))
    if not id then for k, it in pairs(H.items) do if it.name == x then id = k end end end
  end
  local it = id and H.items[id]
  if not it then return end
  return it.name, H.link(id), it.quality, it.ilvl, it.req, it.class, it.subclass, it.stack, it.equip, it.tex, it.price
end
function GetItemIcon(id) local it = H.items[id]; return it and it.tex end
function GetItemCount(id) return 0 end
function GetItemFamily() return 0 end

-- ===== bags =====
H.bags = {[0] = {}}
H.bags[0][1] = {id = 2589, count = 20}
H.bags[0][2] = {id = 2589, count = 7}
H.bags[0][3] = {id = 33470, count = 20}
H.bags[0][4] = {id = 39682, count = 1}
H.cursor = nil
function GetContainerNumSlots(bag) if bag == 0 then return 16 end return 0 end
function GetBagName(bag) if bag == 0 then return 'Backpack' end end
function GetContainerNumFreeSlots(bag) if bag == 0 then local n = 16; for _ in pairs(H.bags[0]) do n = n - 1 end; return n, 0 end return 0, 0 end
function GetContainerItemLink(bag, slot) local s = H.bags[bag] and H.bags[bag][slot]; return s and H.link(s.id) end
function GetContainerItemInfo(bag, slot) local s = H.bags[bag] and H.bags[bag][slot]; if s then return H.items[s.id].tex, s.count, s.locked, H.items[s.id].quality, nil, nil, H.link(s.id) end end
function GetContainerItemID(bag, slot) local s = H.bags[bag] and H.bags[bag][slot]; return s and s.id end
function CursorHasItem() return H.cursor ~= nil end
function ClearCursor() H.cursor = nil end
function PickupContainerItem(bag, slot)
  local s = H.bags[bag][slot]
  if H.cursor then
    local c = H.cursor; H.cursor = nil
    if not s then H.bags[bag][slot] = {id = c.id, count = c.count}
    elseif s.id == c.id then s.count = s.count + c.count end
    if c.from and c.from.count == 0 then H.bags[c.from.bag][c.from.slot] = nil end
  elseif s then
    H.cursor = {id = s.id, count = s.count, from = nil}
    H.bags[bag][slot] = nil
  end
end
function PickupContainerItem(bag, slot)
  local s = H.bags[bag][slot]
  if H.cursor then
    local c = H.cursor
    H.cursor = nil
    if not s then H.bags[bag][slot] = {id = c.id, count = c.count}
    elseif s.id == c.id then
      local room = H.items[s.id].stack - s.count
      local moved = math.min(room, c.count)
      s.count = s.count + moved
      if c.count > moved then H.cursor = {id = c.id, count = c.count - moved, from = c.from} end
    else H.bags[bag][slot] = {id = c.id, count = c.count}; H.cursor = {id = s.id, count = s.count} end
  elseif s then
    H.cursor = {id = s.id, count = s.count}
    H.bags[bag][slot] = nil
  end
end
function SplitContainerItem(bag, slot, amount)
  local s = H.bags[bag][slot]
  if s and amount <= s.count then s.count = s.count - amount; H.cursor = {id = s.id, count = amount, from = s} ; if s.count == 0 then H.bags[bag][slot] = nil end end
end
function ContainerIDToInventoryID(bag) return 19 + bag end
function GetInventoryItemLink() return nil end
function GetInventoryItemCount() return 0 end
function GetInventorySlotInfo(name) return 1 end

-- ===== auction house =====
H.classes = {'Weapon', 'Armor', 'Container', 'Consumable', 'Glyph', 'Trade Goods', 'Projectile', 'Quiver', 'Recipe', 'Gem', 'Miscellaneous', 'Quest'}
H.subclasses = {
  [2] = {'Miscellaneous', 'Cloth', 'Leather', 'Mail', 'Plate', 'Shields', 'Librams', 'Idols', 'Totems', 'Sigils'},
  [3] = {'Bag', 'Soul Bag', 'Herb Bag', 'Enchanting Bag', 'Engineering Bag', 'Gem Bag', 'Mining Bag', 'Leatherworking Bag', 'Inscription Bag'},
  [6] = {'Elemental', 'Cloth', 'Leather', 'Metal & Stone', 'Meat', 'Herb', 'Enchanting', 'Jewelcrafting', 'Parts', 'Devices', 'Explosives', 'Materials', 'Other', 'Armor Enchantment', 'Weapon Enchantment'},
  [10] = {'Red', 'Blue', 'Yellow', 'Purple', 'Green', 'Orange', 'Meta', 'Simple', 'Prismatic'},
}
function GetAuctionItemClasses() return unpack(H.classes) end
function GetAuctionItemSubClasses(i) return unpack(H.subclasses[i] or {}) end
function GetAuctionInvTypes(class, subclass)
  if class == 2 and subclass == 2 then return 'INVTYPE_HEAD', 1, 'INVTYPE_SHOULDER', 1, 'INVTYPE_CHEST', 1, 'INVTYPE_WRIST', 1, 'INVTYPE_HAND', 1 end
end
H.auction_lists = {list = {}, owner = {}, bidder = {}}
H.ah = {}
function H.make_auction(id, count, bid, buyout, owner, time_left, high_bid, high_bidder, sale)
  return {id = id, count = count, bid = bid, buyout = buyout, owner = owner, time_left = time_left or 4, high_bid = high_bid or 0, high_bidder = high_bidder, sale = sale or 0, inc = math.max(1, floor(bid * 0.05))}
end
H.ah_data = {
  H.make_auction(2589, 20, 200, 300, 'Seller1', 4),
  H.make_auction(2589, 20, 220, 260, 'Seller2', 3),
  H.make_auction(2589, 5, 50, 70, 'Seller3', 2),
  H.make_auction(33470, 20, 20000, 25000, 'Seller1', 4),
  H.make_auction(39682, 1, 50000, 90000, 'Seller4', 1),
}
H.query_count = 0
function CanSendAuctionQuery() return true, true end
function QueryAuctionItems(name, minLevel, maxLevel, invType, class, subclass, page, usable, quality, getAll)
  H.query_count = H.query_count + 1
  H.last_query = {name = name, minLevel = minLevel, maxLevel = maxLevel, invType = invType, class = class, subclass = subclass, page = page, usable = usable, quality = quality}
  local res = {}
  for _, a in ipairs(H.ah_data) do
    local it = H.items[a.id]
    local ok = true
    if name and name ~= '' and not strfind(strlower(it.name), strlower(name), 1, true) then ok = false end
    if class and class > 0 and H.classes[class] ~= it.class then ok = false end
    if ok then tinsert(res, a) end
  end
  H.ah.total = #res
  local page_items = {}
  for i = (page or 0) * 50 + 1, math.min(#res, ((page or 0) + 1) * 50) do tinsert(page_items, res[i]) end
  H.auction_lists.list = getAll and res or page_items
  H.later('AUCTION_ITEM_LIST_UPDATE')
end
function GetOwnerAuctionItems(page) H.later('AUCTION_OWNED_LIST_UPDATE') end
function GetBidderAuctionItems(page) H.later('AUCTION_BIDDER_LIST_UPDATE') end
function GetNumAuctionItems(t) local l = H.auction_lists[t] or {}; if t == 'list' then return #l, H.ah.total or #l end return #l, #l end
function GetAuctionItemInfo(t, i)
  local a = H.auction_lists[t] and H.auction_lists[t][i]
  if not a then return end
  local it = H.items[a.id]
  return it.name, it.tex, a.count, it.quality, 1, it.req, a.bid, a.inc, a.buyout, a.high_bid, a.high_bidder, a.owner, a.sale
end
function GetAuctionItemLink(t, i) local a = H.auction_lists[t] and H.auction_lists[t][i]; return a and H.link(a.id) end
function GetAuctionItemTimeLeft(t, i) local a = H.auction_lists[t] and H.auction_lists[t][i]; if a then return a.sale == 1 and 1800 or a.time_left end end
function GetSelectedAuctionItem() return 0 end
function SetSelectedAuctionItem() end
function SortAuctionItems() end
function SortAuctionClearSort() end
function SortAuctionSetSort() end
function SortAuctionApplySort() end
function CanCancelAuction(i) local a = H.auction_lists.owner[i]; return a and a.sale == 0 end
function CancelAuction(i)
  local a = H.auction_lists.owner[i]
  if a then tremove(H.auction_lists.owner, i); H.later('CHAT_MSG_SYSTEM', ERR_AUCTION_REMOVED); H.later('AUCTION_OWNED_LIST_UPDATE') end
end
function PlaceAuctionBid(t, i, amount)
  local a = H.auction_lists[t][i]
  H.bids = (H.bids or 0) + 1
  if a then
    H.money = H.money - amount
    if a.buyout > 0 and amount >= a.buyout then tremove(H.auction_lists[t], i); H.later('CHAT_MSG_SYSTEM', format(ERR_AUCTION_WON_S, H.items[a.id].name)) 
    else a.high_bid = amount; a.high_bidder = 1; H.later('CHAT_MSG_SYSTEM', ERR_AUCTION_BID_PLACED) end
    H.later('AUCTION_ITEM_LIST_UPDATE')
  end
end
H.sell = nil
function ClickAuctionSellItemButton()
  if H.cursor then
    if H.sell then local old = H.sell; H.sell = {id = H.cursor.id, count = H.cursor.count, from = H.cursor.from_slot}; H.cursor = {id = old.id, count = old.count}
    else H.sell = {id = H.cursor.id, count = H.cursor.count}; H.cursor = nil end
    H.later('NEW_AUCTION_UPDATE')
  elseif H.sell then
    H.cursor = {id = H.sell.id, count = H.sell.count}; H.sell = nil
    H.later('NEW_AUCTION_UPDATE')
  end
end
-- returning an item from the cursor to the bag (ClearCursor) puts it into the first free slot
function ClearCursor()
  if H.cursor then
    local c = H.cursor
    H.cursor = nil
    if c.from then c.from.count = c.from.count + c.count; return end
    for slot = 1, 16 do if not H.bags[0][slot] then H.bags[0][slot] = {id = c.id, count = c.count}; return end end
  end
end
function GetAuctionSellItemInfo()
  if not H.sell then return end
  local it = H.items[H.sell.id]
  return it.name, it.tex, H.sell.count, it.quality, 1, it.price * H.sell.count, it.price, it.stack, H.sell.count
end
function CalculateAuctionDeposit(duration, count)
  if not H.sell then return end
  local it = H.items[H.sell.id]
  return math.max(100, floor(it.price * (count or H.sell.count) * 0.15) * ({1, 2, 4})[duration])
end
function StartAuction(bid, buyout, duration, stack, num)
  H.started = H.started or {}
  tinsert(H.started, {bid = bid, buyout = buyout, duration = duration, stack = stack, num = num, id = H.sell and H.sell.id})
  if not H.sell or H.sell.count ~= stack then H.later('UI_ERROR_MESSAGE', 'bad stack'); return end
  H.sell = nil
  H.later('CHAT_MSG_SYSTEM', ERR_AUCTION_STARTED)
  H.later('NEW_AUCTION_UPDATE')
end
function CloseAuctionHouse() H.ah_closed = true end
function SetAuctionsTabShowing(v) H.tab_showing = v end
function PanelTemplates_SetNumTabs(f, n) f.numTabs = n end
function PanelTemplates_SetTab(f, i) f.selectedTab = i end
function PanelTemplates_TabResize() end
function GetMerchantNumItems() return 0 end
function LoadAddOn(name)
  if name == 'Blizzard_AuctionUI' and not H.loaded_addons[name] then
    H.loaded_addons[name] = 1
    AuctionFrame = CreateFrame('Frame', 'AuctionFrame', UIParent); AuctionFrame.__shown = false
    AuctionFrame.numTabs = 3
    AuctionFrameBrowse = CreateFrame('Frame', 'AuctionFrameBrowse', AuctionFrame)
    AuctionFrameBid = CreateFrame('Frame', 'AuctionFrameBid', AuctionFrame)
    AuctionFrameMoneyFrame = CreateFrame('Frame', 'AuctionFrameMoneyFrame', AuctionFrame)
    AuctionFrameAuctions = CreateFrame('Frame', 'AuctionFrameAuctions', AuctionFrame)
    local pages = {AuctionFrameBrowse, AuctionFrameBid, AuctionFrameAuctions}
    function AuctionFrameTab_OnClick(tab)
      local id = tab:GetID()
      PanelTemplates_SetTab(AuctionFrame, id)
      for i, page in ipairs(pages) do if i == id then page:Show() else page:Hide() end end
      SetAuctionsTabShowing(id == 3)
    end
    for i=1,3 do
      local tab = CreateFrame('Button', 'AuctionFrameTab' .. i, AuctionFrame)
      tab:SetID(i)
      tab:SetScript('OnClick', function(self) AuctionFrameTab_OnClick(self) end)
    end
    AuctionFrame:SetScript('OnShow', function() AuctionFrameTab_OnClick(AuctionFrameTab1) end)
    AuctionFrame:SetScript('OnHide', function() SetAuctionsTabShowing(false); CloseAuctionHouse() end)
    AuctionFrameAuctions:SetScript('OnEvent', function() end)
    AuctionDressUpFrame = CreateFrame('Frame', 'AuctionDressUpFrame', UIParent)
    function AuctionFrame_Show() if AuctionFrame:IsShown() then AuctionFrameBrowse_Update() else ShowUIPanel(AuctionFrame) end end
    function AuctionFrame_Hide() HideUIPanel(AuctionFrame) end
    function AuctionFrameBrowse_Update() end
    H.fire('ADDON_LOADED', name)
    return 1
  elseif name == 'Blizzard_TradeSkillUI' and not H.loaded_addons[name] then
    H.loaded_addons[name] = 1
    TradeSkillFrame = CreateFrame('Frame', 'TradeSkillFrame', UIParent)
    function TradeSkillFrame_SetSelection(i) end
    function TradeSkillFrame_Update() end
    H.fire('ADDON_LOADED', name)
    return 1
  end
end
function H.ah_show()
  -- UIParent_OnEvent: AuctionFrame_LoadUI(); AuctionFrame_Show()
  LoadAddOn('Blizzard_AuctionUI')
  if AuctionFrame_Show then AuctionFrame_Show() end
  H.fire('AUCTION_HOUSE_SHOW')
end
function H.ah_close()
  if AuctionFrame_Hide then AuctionFrame_Hide() end
  H.fire('AUCTION_HOUSE_CLOSED')
end
