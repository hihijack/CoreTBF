--- ExtValue（扩展列）

CustomType.ExtValue = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_LuaData,
    ---@param field Sheet.CField
    Start = function (field)
        ---@type Sheet.CSheet
        local tb = field.sheet;
        if not field.isArray then
            return false, "必须是数组列！"
        end

        if tb._Ext == nil then
            return false, "表必须有 ExtKey 列！";
        end

        if field.linkArrayCode ~= tb._Ext.keyField.code then
            return false, "数组长度必须关联ExtKey列！"
        end

        if tb._Ext.valueField ~= nil then
            return false, "表只能有一个 ExtValue 列！";
        end
        tb._Ext.valueField = field;

        -- 关联数值列
        -- 关联后才能取值等
        for _, luaField in ipairs(tb._Ext.fields) do
            luaField:BindField(field);
        end

        return true;
    end,
    ---@param str string
    ---@param recIdx number
    ---@param subIdx number
    ---@param field Sheet.CField
    ---@return boolean, string
    Handler = function(str, recIdx, subIdx, field)
        local ext = field.sheet._Ext;
        local luaField = ext.recIdx2Fields[recIdx][subIdx];

        local ret, strOrValue = luaField:OriginParseValue(str, recIdx, subIdx);
        if not ret then
            return false, strOrValue;
        end
        return true, strOrValue;
    end,
    TypeStr = {
        PB = "string"
    },
    Exporter = {
        ---@param field Sheet.CField
        C = function (_, recIdx, field, subIdx)
            return "".. field.sheet._Ext.recIdx2Fields[recIdx][subIdx]:GetParsedValue(recIdx, "C");
        end,
        ---@param field Sheet.CField
        E = function (_, recIdx, field, subIdx)
            return field.sheet._Ext.recIdx2Fields[recIdx][subIdx]:GetParsedValue(recIdx, "E");
        end,
        ---@param field Sheet.CField
        J = function (_, recIdx, field, subIdx)
            return field.sheet._Ext.recIdx2Fields[recIdx][subIdx]:GetParsedValue(recIdx, "J");
        end,
        ---@param field Sheet.CField
        CS = function (_, recIdx, field, subIdx)	---TODO 实际还没用上
            return field.sheet._Ext.recIdx2Fields[recIdx][subIdx]:GetParsedValue(recIdx, "CS");
        end,
    },
    DefaultValue = {
        C = "nil",
    },
};