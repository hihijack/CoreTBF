--- Time 时间类型
---@author cd_zhulg

local fn = {}
local CHAR_CODE = {
    [0] = string.byte("0", 1),
    [9] = string.byte("9", 1),
    [" "] = string.byte(" ", 1)
}
local KEY_WORD = {
    ["w"] = 60 * 60 * 24 * 7, -- 周
    ["d"] = 60 * 60 * 24, -- 天
    ["h"] = 60 * 60, -- 小时
    ["m"] = 60, -- 分钟
    ["s"] = 1  -- 秒
}
CustomType.Time = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_String,
    SupportLuaField = true,
    ---@param data string @字符串
    ---@return boolean, string
    Handler = function(data)
        return fn.parse(data);
    end,
    TypeStr = {
        PB = 'uint32',
    },
    Exporter = {
        ---@param time string @时间
        ---@return string
        C = function(time)
            return time;
        end,
        ---@param time string @时间
        ---@return string
        E = function(time)
            return time;
        end,
    },
    DefaultValue = {
        C = "0",
    },
};

-- 解析时间
---@param text string @时间文本
function fn.parse(text)
    -- 默认值为0
    if not text or string.len(text) == 0 then
        return true, 0;
    end

    -- 直接配置秒
    local num = tonumber(text);
    if type(num) == 'number' and num > 0 then
        return true, num;
    end
    local index = 1;
    local time = 0;
    local len = string.len(text);
    while index < len do
        -- 过滤空格
        while index < len and string.byte(text, index) == CHAR_CODE[" "] do
            index = index + 1;
        end

        -- 时间数值解析
        local start = index;
        while index <= len and string.byte(text, index) >= CHAR_CODE[0] and string.byte(text, index) <= CHAR_CODE[9] do
            index = index + 1;
        end
        local numText = string.sub(text, start, index - 1);
        num = tonumber(numText);
        if type(num) ~= 'number' or num <= 0 then
            return false, text;
        end

        -- 时间单位解析
        start = index;
        while index <= len and (string.byte(text, index) < CHAR_CODE[0] or string.byte(text, index) > CHAR_CODE[9]) do
            index = index + 1;
        end
        local unitText = string.sub(text, start, index - 1);
        local unitTime = KEY_WORD[unitText];
        if not unitTime then
            return false, text;
        end
        time = time + num * unitTime;
    end
    return true, time;
end