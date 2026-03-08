--- Atom 原子
--- 值类型为文本
--- 这个类型在erlang导出为单引号的原子，其他导出字符串

CustomType.Atom = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_String,
    ---@param data string @字符串
    ---@return boolean, string
    Handler = function(data)
        return true, data;
    end,
    TypeStr = {
        C = "string",
        J = "String",
        PB = "string",
    },
    DefaultValue = {
        C = '""',
        J = '""',
        PB = '""',
    },
    Exporter = {
        C = function(str)
            return '"' .. str .. '"';
        end,
        E = function(str)
            return "'" .. str .. "'";
        end,
        J = function(str)
            return '"' .. str .. '"';
        end,
    }
};
