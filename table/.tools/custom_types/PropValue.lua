---@type Sheet.CSheet
local tbAttr;

CustomType.PropValue = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_LuaData,
    TypeStr = {
        C = "number", -- TODO:这个类型要考虑实际导出数据，这里只是为了先保证产物一致
        PB = "pb_prop_value"
    },
    ---@return boolean, string
    Init = function()
        tbAttr = mgr.name2sheet["单位属性"];
        return true;
    end,

    ---@param data string @字符串
    ---@param recIdx number @lineNumber
    ---@param field Sheet.CField
    ---@return boolean, number
    Handler = function(data, recIdx, subIdx, field)
        -- 如果没数据，则不进行解析
        if data == "" then
            return true, nil;
        end

        -- format
        local ret, _, attrName, attrValue = data:find("^([^:]+):?([^$]*)$");
        if not ret then
            return false, "format error!" .. data;
        end

        local attrId = tbAttr:GetIdByName(attrName, field, recIdx, subIdx)
        if attrId == nil then
            return false, "error attr name"
        end
        local attrIdx = tbAttr:GetRecIdx(attrId)
        local argType = tbAttr:GetValue(attrIdx, "args");

        local value = attrValue;
        if argType:sub(1, 1) == "$" then
            local relTb = mgr.name2sheet[argType:sub(2)];
            if not relTb then
                return false, "rel table " .. argType .. " is not exist"
            end
            attrValue = relTb:GetIdByName(value, field, recIdx, subIdx);
            if attrValue == nil then
                return false, "rel table has not name " .. value
            end
        elseif argType == "整型" then
            if tonumber(value) == nil then
                return false, value..' is not  '..argType
            end
        elseif argType == "小数" then
            if tonumber(value) == nil then
                return false,value..' is not  '..argType
            end
        elseif argType == "字符串" then
            attrValue = "\""..value.."\""
        elseif argType == "布尔值" then
            if tonumber(value) then
                value = tonumber(value)
                if value == 1 then
                    attrValue = "true"
                elseif value == 0 then
                    attrValue = "false"
                else
                    return false,'bool need true or false 、 1 、 0'
                end
            else
                value = string.lower(value)
                if value == "true" then
                    attrValue = "true"
                elseif value == "false" then
                    attrValue = "false"
                else
                    return false,'bool need true or false 、 1 、 0'
                end
            end

        end

        ---@class PropValueValue
        local propValue = { id = attrId, value = attrValue };
        return true, propValue;
    end,

    Exporter = {
        ---@param propValue PropValueValue
        ---@return string
        C = function(propValue)
            if propValue == nil then
                return ""
            end
            return "{" .. propValue.id .. "," .. propValue.value .. "}";
        end,

        ---@param propValue PropValueValue
        ---@return string
        E = function(propValue)
            if propValue == nil then
                return ""
            end
            return "{" .. propValue.id .. "," .. propValue.value .. "}";
        end,
    },
    DefaultValue = {
        C = "nil",
    },
};
