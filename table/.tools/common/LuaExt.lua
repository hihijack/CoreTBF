---
--- lua 标准库的一些扩展
---@author shanggjm
local str_find = string.find;
local str_sub = string.sub;
local str_gsub = string.gsub;
local str_upper = string.upper;
local str_lower = string.lower;

---@return string[]
function string.split(str, delimiter)
    str = tostring(str)
    delimiter = tostring(delimiter)
    if (delimiter == '') then
        return false
    end
    local st, sp;
    local pos = 1;
    local i = 1;
    local arr = {}

    st, sp = str_find(str, delimiter, pos, true);
    while st ~= nil do
        arr[i] = str_sub(str, pos, st - 1);
        i = i + 1;
        pos = sp + 1
        st, sp = str_find(str, delimiter, pos, true);
    end

    arr[i] = str_sub(str, pos);
    return arr
end

function string.trim(str)
    return (str_gsub(str, "^%s*(.-)%s*$", "%1"))
end

-- 只对小写+下划线进行首字母大写处理
function string.upperFirst(str)
    return str_gsub(str_gsub(str, "^%l", str_upper),"_([a-z])", str_upper);
end

local function replaceUpperLower(u,c)
    if u ~= "" then
        return str_upper(c);
    else
        return str_lower(c);
    end
end

-- 对所有字母处理，比上个接口慢
function string.upperFirstForce(str)
    return str_gsub(str_gsub(str, "^%l", str_upper), "([_]*)(.)", replaceUpperLower)
end