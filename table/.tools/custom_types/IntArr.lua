
--- IntArr 用于代替int[]，某些情况下无法使用int[]时使用IntArr
--- Created by cd_meijw.
--- DateTime: 2023/5/6 10:39
--- @author shanggjm

CustomType.IntArr = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_String,
    ---@param data string @字符串
    ---@return boolean, string
    Handler = function(data)
        if data == "" then
            return true, "";
        end
        local ret = data:gsub("-?%d+,?", function () return ""; end);
        if ret ~= "" then
            -- 格式不对
            return false, "可用格式为： num,num,...  (都是数字,中间是半角逗号)\n备注:不能有多余的空格";
        end
        return true, data;
    end,
    TypeStr = {
        C = "number[]",
        J = "long[]"
    },
    Exporter = {
        ---@param str string @字符串
        C = function(str)
            return "{" .. str .."}"
        end,
        ---@param str string @字符串
        E = function(str)
            return "[" .. str .."]"
        end,
        ---@param str string @字符串
        J = function(str)
            return "new long[]{ " .. str .." }"
        end,
    },
    DefaultValue = {
        C = "{}",
    },
};