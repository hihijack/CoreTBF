--[[
    日期类型

    格式: yyyy-MM-dd HH:mm:ss
    允许只填写部分字段，例如: yyyy-MM-dd

    暂不考虑时区与夏令时问题， 仅支持本地时间(东八区)
--]]

local fn = {}
CustomType.DateTime = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_String,
    SupportLuaField = true,
    ---@param data string @字符串
    ---@return boolean, string
    Handler = function(data)
        return fn.parse(data);
    end,
    TypeStr = {
        PB = 'string',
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


-- 解析日期， 输出时间戳
---@param text string @时间文本
function fn.parse(text)
    -- 默认值为0
    if not text or string.len(text) == 0 then
        return true, 0;
    end

    -- 根据匹配表达式，解析时间
    local year, month, day, hour, min, sec = text:match("(%d+)-(%d+)-(%d+)%s*(%d+):(%d+):(%d+)");

    if year == nil
        or month == nil
        or day == nil
        or hour == nil
        or min == nil
        or sec == nil
    then
        return false, "格式: yyyy-MM-dd HH:mm:ss"
    end

    -- 时间限定
    -- 月
    month = tonumber(month);
    if month < 1 or month > 12 then
        return false, "月份范围为1-12";
    end
    -- 日
    day = tonumber(day);
    if day < 1 or day > 31 then
        return false, "日期范围为1-31";
    end
    -- 部分月份只有30天
    if month == 4 or month == 6 or month == 9 or month == 11 then
        if day > 30 then
            return false, "该月份只有30天";
        end
    end
    -- 2月
    if month == 2 then
        if day > 29 then
            return false, "2月份最多29天";
        end
        if day == 29 then
            -- 闰年
            if year % 4 ~= 0 or (year % 100 == 0 and year % 400 ~= 0) then
                return false, "闰年2月份最多29天";
            end
        end
    end
    -- 时
    hour = tonumber(hour);
    if hour < 0 or hour > 23 then
        return false, "小时范围为0-23";
    end
    -- 分
    min = tonumber(min);
    if min < 0 or min > 59 then
        return false, "分钟范围为0-59";
    end
    -- 秒
    sec = tonumber(sec);
    if sec < 0 or sec > 59 then
        return false, "秒范围为0-59";
    end


    -- 根据日期得到时间戳
    local time = os.time({
        year = year,
        month = month,
        day = day,
        hour = hour,
        min = min,
        sec = sec
    });
    return true, time;
end
