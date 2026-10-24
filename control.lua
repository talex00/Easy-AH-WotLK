EasyAH_module 'EasyAH'
local T = require 'T'
local event_frame = CreateFrame('Frame')
local listeners, threads, registered = {}, {}, {}
local current_id, sequence = nil, 0
local function new_id() sequence = sequence + 1; return sequence end
function M.thread_id() return current_id end
function M.kill_thread(id) if threads[id] then threads[id].killed = true end end
function M.kill_listener(id) if listeners[id] then listeners[id].killed = true end end
function M.event_listener(name, callback)
    local id = new_id()
    listeners[id] = {event=name, cb=callback, kill=function(value) if value ~= false then kill_listener(id) end end}
    registered[name] = true
    event_frame:RegisterEvent(name)
    return id
end
function M.on_next_event(name, callback)
    return event_listener(name, function(kill) kill(); callback() end)
end
-- Lua 5.1: explicit varargs instead of the implicit `arg` table / table.setn.
-- The function and its arguments are kept in an ordinary table owned by the
-- closure, never in a pooled T.temp table that could be recycled meanwhile.
local function continuation(f, ...)
    local n, args = select('#', ...), {...}
    return function() return f(unpack(args, 1, n)) end
end
function M.thread(...)
    local id = new_id()
    threads[id] = {k=continuation(...)}
    return id
end
function M.wait(...)
    if current_id and threads[current_id] and not threads[current_id].killed then
        threads[current_id].k = continuation(...)
    end
end
function M.when(condition, callback, ...)
    if condition() then
        return callback(...)
    end
    return wait(when, condition, callback, ...)
end
local function report(err)
    require('EasyAH.core.safety').cancel('Lua error')
    if _M.stop_all then stop_all() end
    if geterrorhandler then geterrorhandler()(err) else print(tostring(err)) end
end
-- event arguments are passed to the listeners explicitly: cb(kill, ...)
function EVENT(self, event, ...)
    local ids = {}
    for id, listener in pairs(listeners) do if not listener.killed and listener.event == event then tinsert(ids, id) end end
    sort(ids)
    for _, id in ipairs(ids) do
        local listener = listeners[id]
        if listener and not listener.killed then
            local ok, err = pcall(listener.cb, listener.kill, ...)
            if not ok then kill_listener(id); report(err) end
        end
    end
end
function UPDATE()
    local needed = {}
    for id, listener in pairs(listeners) do
        if listener.killed then listeners[id] = nil else needed[listener.event] = true end
    end
    for name in pairs(registered) do
        if not needed[name] then event_frame:UnregisterEvent(name); registered[name] = nil end
    end
    local ids = {}
    for id in pairs(threads) do tinsert(ids, id) end
    sort(ids)
    for _, id in ipairs(ids) do
        local task = threads[id]
        if task then
            if task.killed or not task.k then threads[id] = nil
            else
                local k = task.k
                task.k = nil
                current_id = id
                local ok, err = pcall(k)
                current_id = nil
                if not ok then task.killed = true; report(err) end
            end
        end
    end
end
function handle.LOAD()
    event_frame:SetScript('OnUpdate', UPDATE)
    event_frame:SetScript('OnEvent', EVENT)
end
