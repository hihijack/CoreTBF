--- 原始内容
--- 使用方法：
---  1. @Origin
---  2. @Origin:LuaToStr
--- 值：
---  文本，表格里原始文本
--- 导出产物
---  C:Lua：会将 [ 和 ] 替换为 { 和 } 使用了 LuaToStr 则导出为 [[原值]] 这样的文本
---  E:Erlang：原始导出
---  J:Java：导出为文本，并对双引号和换行转为转义
---@author shanggjm

CustomType.Origin = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_String,

    ---是否支持LuaField使用此类型
    SupportLuaField = true,

    ---@param field Sheet.CField | LuaField
    Start = function(field)
        field._Origin = {
            --- 客户端导出时，是否增加 [[ ]] 包装为文本
            luaToStr = field.typeName == "LuaToStr"
        };
        return true;
    end,
    ---@param data string @字符串
    ---@return boolean, string
    Handler = function(data)
        return true, data;
    end,
    TypeStr = {
        J = "String",
        PB = "string",
    },
    Exporter = {
        ---@param str string @字符串
        ---@param recIdx number
        ---@param field Sheet.CField | LuaField
        ---@return string
        C = function(str, recIdx, field)
            if str == '' then
                return 'nil'
            end
            str = string.gsub(str, "%[", "{")
            str = string.gsub(str, "%]", "}")
            return field._Origin.luaToStr and "[[" .. str .. "]]" or str;
        end,
        ---@param str string @字符串
        ---@param recIdx number
        ---@param field Sheet.CField | LuaField
        ---@return string
        E = function(str)
            return str;
        end,
        ---@param str string @字符串
        ---@param recIdx number
        ---@param field Sheet.CField | LuaField
        ---@return string
        J = function(str)
            if str == "" then
                return;
            end
            return '"' .. str:gsub('\"', "\\\""):gsub("\n", "\\n") .. '"';
        end,
    },
    DefaultValue = {
        C = "nil",
    },
};