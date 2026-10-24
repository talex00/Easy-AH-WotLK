EasyAH_module 'EasyAH.util.sort'

local T = require 'T'

M.EQ = 0
M.LT = 1
M.GT = 2

function M.compare(a, b, desc)
    if a < b then
        return desc and GT or LT
    elseif a > b then
        return desc and LT or GT
    else
        return EQ
    end
end

-- multi_lt(a1, b1, a2, b2, ...): lexicographic "less than" over value pairs
function M.multi_lt(...)
	for i = 1, select('#', ...), 2 do
        local a, b = select(i, ...)
        if a and b and a ~= b then
            return a < b
        elseif not a and b then
            return true
        elseif not b then
            return false
        end
	end
	return false
end