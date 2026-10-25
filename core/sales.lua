EasyAH_module 'EasyAH.core.sales'

local T = require 'T'
local EasyAH = require 'EasyAH'
local info = require 'EasyAH.util.info'
local money = require 'EasyAH.util.money'

local function get_sales_db()
    if not EasyAH.faction_data then return {} end
    EasyAH.faction_data.sales_history = EasyAH.faction_data.sales_history or {}
    return EasyAH.faction_data.sales_history
end

local seen_invoices = {}

function record_invoice_sale(item_name, buyer, bid, buyout, deposit, consignment)
    local db = get_sales_db()
    local amount = (buyout and buyout > 0) and buyout or (bid or 0)
    local sig = format('%s_%s_%d_%d', tostring(item_name), tostring(buyer), bid or 0, buyout or 0)
    if seen_invoices[sig] then return end
    seen_invoices[sig] = true

    local item_id = info.item_id(item_name)
    local record = {
        item_name = item_name,
        item_id = item_id,
        buyer = buyer or 'Unknown',
        price = amount,
        deposit = deposit or 0,
        consignment = consignment or 0,
        net = amount + (deposit or 0) - (consignment or 0),
        time = time(),
    }
    tinsert(db, 1, record)
    while getn(db) > 500 do tremove(db) end
end
M.record_invoice_sale = record_invoice_sale

function scan_inbox()
    if not GetInboxNumItems or not GetInboxInvoiceInfo then return end
    local num_items = GetInboxNumItems() or 0
    for index = 1, num_items do
        local invoice_type, item_name, buyer, bid, buyout, deposit, consignment = GetInboxInvoiceInfo(index)
        if invoice_type == 'seller' and item_name then
            record_invoice_sale(item_name, buyer, bid, buyout, deposit, consignment)
        end
    end
end
M.scan_inbox = scan_inbox

function stats(item_id, item_key)
    local db = get_sales_db()
    local count, total_price = 0, 0
    local last_sale = nil
    for _, s in ipairs(db) do
        if (item_id and s.item_id == item_id) or (item_key and s.item_name and info.item_id(s.item_name) and (info.item_id(s.item_name) .. ':0' == item_key)) then
            count = count + 1
            total_price = total_price + (s.price or 0)
            if not last_sale then last_sale = s end
        end
    end
    if count == 0 then return nil end
    return {
        total_sold = count,
        avg_price = floor(total_price / count),
        last_sale = last_sale,
    }
end
M.stats = stats

function show_sales_window()
    local db = get_sales_db()
    local tw = require 'EasyAH.gui.text_window'
    local lines = {}
    tinsert(lines, {text=format('Sales History (Last %d sales):', getn(db)), r=0.8, g=0.8, b=1})
    if getn(db) == 0 then
        tinsert(lines, 'No completed auction sales recorded yet.')
        tinsert(lines, 'Sales are recorded automatically when checking auction invoices at the mailbox.')
    else
        for _, s in ipairs(db) do
            local time_str = date('%d/%m %H:%M', s.time or time())
            local price_str = s.price and money.to_string2(s.price) or '0'
            local buyer_str = s.buyer and (' |cffffd100to ' .. s.buyer .. '|r') or ''
            local net_str = s.net and (' (net: ' .. money.to_string2(s.net) .. ')') or ''
            tinsert(lines, {
                text=format('[%s] %s for %s%s%s', time_str, s.item_name or 'Item', price_str, buyer_str, net_str),
                r=0.4, g=0.9, b=0.4
            })
        end
    end
    tw.show('EasyAHSalesWindow', 'Auction Sales Log', lines, 680, 460, show_sales_window)
end
M.show_sales_window = show_sales_window

function EasyAH.handle.LOAD2()
    local f = CreateFrame('Frame')
    f:RegisterEvent('MAIL_INBOX_UPDATE')
    f:RegisterEvent('MAIL_SHOW')
    f:SetScript('OnEvent', function()
        scan_inbox()
    end)
end
