--- KVMap Key不能重复的Map
--- 配置时，类型使用 @KVMap:列代码1,列代码2
--- lua 导出 Table， 服务器导出 KVList
---@author shanggjm

--- 老的表格路径，用来生成老表的名字关联
local reuse = LTC.CreateStrBuilder();

CustomType.KVMap = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_String,
    ---@param field Sheet.CField
    Start = function (field)
        local codes = field.typeName;
        local ret, _, keyColCode, valueColCode = codes:find("(.*),(.*)");
        if not ret then
            return false, "需要指定对应的key的value的列代码，格式为：@KVMap:keycode,valuecode";
        end
        if field.isArray then
            return false, "@KVMap不允许使用数组形式"
        end

        ---@type Sheet.CSheet
        local tb = field.sheet;
        local keyField = tb.code2field[keyColCode];
        local valueField = tb.code2field[valueColCode];
        if not keyField then
            return false, string.format("指定了无效的的key列[%s]", keyColCode);
        end
        if not valueField then
            return false, string.format("指定了无效的的value列[%s]", valueColCode);
        end
        if not keyField.isArray or not valueField.isArray then
            return false, "关联的列必须是数组列";
        end
        if valueField.linkArrayCode ~= keyColCode then
            return false, "value列的长度必须关联于key列";
        end
        --if keyField.valueType ~= Sheet.EFVT_Int then
        --    return false, "目前Key只支持值类型为数字";
        --end

        -- 增加导出引用关联
        field:AddExportRef(keyField);
        field:AddExportRef(valueField);
        field._KVMap ={
            ---@type Sheet.CField
            keyField = keyField,
            ---@type Sheet.CField
            valueField = valueField,
            ---@type string[][]
            recKeys = {},
            keyIsString = keyField.valueType == Sheet.EFVT_String;
        };
        return true;
    end,
    ---@param str string
    ---@param recIdx number
    ---@param field Sheet.CField
    ---@return boolean, string
    Handler = function(str, recIdx, _, field)
        local cfg = field._KVMap;
        local keyMap = {};
        local keys = cfg.keyField:GetValue(recIdx);
        for i = 1, #keys do
            local key = keys[i];
            if keyMap[key] ~= nil then
                local code = cfg.keyField.code;
                ---@type Sheet.CSheet
                local tb = field.sheet;
                local keyAddr, keyPageName, keyFileName = tb:GetCellAddr(recIdx, code, keyMap[key]);
                local iAddr, iPageName, iFileName = tb:GetCellAddr(recIdx, code, i);
                return false, string.format("关联的key列配置了相同的值，见表(%s)[%s]位置[%s]和表(%s)[%s]位置[%s]",
                        keyFileName, keyPageName, keyAddr,
                        iFileName, iPageName, iAddr);
            end
            keyMap[key] = i
        end
        cfg.recKeys[recIdx] = keys;
        return true, str;
    end,
    TypeStr = {
        C = "table<number, number>",
        J = function(field)
            local keyType = field._KVMap.keyField:GetTypeStr("JBOXED");
            local valueType = field._KVMap.valueField:GetTypeStr("JBOXED");
            return string.format("Map<%s, %s>", keyType, valueType);
        end,
        PB = function(field)
            local keyType = field._KVMap.keyField:GetTypeStr("PB");
            local valueType = field._KVMap.valueField:GetTypeStr("PB");
            local ret = string.format("map<%s, %s>", keyType, valueType);
            return ret
        end
    },
    DefaultValue = {
        C = "{}",
        J = "null"
    },
    Exporter = {
        ---@param _ string
        ---@param recIdx number
        ---@param field Sheet.CField
        E = function (_, recIdx, field)
            local cfg = field._KVMap;
            if cfg.parseErlKeyFun == nil then
                cfg.parseErlKeyFun = cfg.keyField:GetValueParseFun("E");
                cfg.parseErlValueFun = cfg.valueField:GetValueParseFun("E");
            end
            local keys = cfg.parseErlKeyFun(recIdx)
            if #keys == 0 then
                return "[]"
            end
            local values = cfg.parseErlValueFun(recIdx);
            reuse.Reset().Push("[");
            for i = 1, #keys do
                reuse.Push("{", keys[i], ', ', values[i], "}", ", ");
            end
            reuse.PopEq(", ").Push("]");
            return reuse.Str();
        end,
        ---@param _ string
        ---@param recIdx number
        ---@param field Sheet.CField
        C = function (_, recIdx, field)
            if not Works.ExportPbFlag then
                local cfg = field._KVMap;
                if cfg.parseLuaKeyFun == nil then
                    cfg.parseLuaKeyFun = cfg.keyField:GetValueParseFun("C");
                    cfg.parseLuaValueFun = cfg.valueField:GetValueParseFun("C");
                end
                local keys = cfg.parseLuaKeyFun(recIdx)
                if #keys == 0 then
                    return "{}"
                end

                local values = cfg.parseLuaValueFun(recIdx);
                reuse.Reset().Push("{");
                for i = 1, #keys do
                    reuse.Push("[", keys[i], '] = ', values[i], ",");
                end
                reuse.PopEq(",").Push("}");
                return reuse.Str();
			else
				local cfg = field._KVMap;
                if cfg.parseLuaKeyFun == nil then
                    cfg.parseLuaKeyFun = cfg.keyField:GetValueParseFun("C");
                    cfg.parseLuaValueFun = cfg.valueField:GetValueParseFun("C");
                end
                local keys = cfg.parseLuaKeyFun(recIdx)
                if #keys == 0 then
                    return {}
                end
                -- if #keys == 0 then
                --     return "{}"
                -- end
                local kvMap = {}
                local values = cfg.parseLuaValueFun(recIdx);
                -- local tb = field.sheet;
                for i = 1, #keys do
                    if keys[i] ~= nil and values[i] ~= nil then
                        if type(values[i]) == "number" then
                            -- if values[i] > 2147483647 then
                            --     ToolLog("%s, 类型：%s, 当前数值：%s, 数值溢出,取该类型最大值", cfg.valueField.name, cfg.valueField.type, values[i])
                            -- end
                            values[i] = math.min(values[i], 2147483647)
                        end
                        kvMap[keys[i]] = values[i]
                        
                    end
                end
                return kvMap
			end
        end,
        ---@param _ string
        ---@param recIdx number
        ---@param field Sheet.CField
        J = function (_, recIdx, field)
            local cfg = field._KVMap;
            if cfg.parsJavaKeyFun == nil then
                cfg.parsJavaKeyFun = cfg.keyField:GetValueParseFun("J");
                cfg.parsJavaValueFun = cfg.valueField:GetValueParseFun("J");
            end
            local keys = cfg.parsJavaKeyFun(recIdx)
            if #keys == 0 then
                return ""
            end

            local values = cfg.parsJavaValueFun(recIdx);
            reuse.Reset();
            if #keys <= 10 then -- 不超过10个，用Map.of来实例化
                reuse.Push("Map.of(")
                if cfg.keyIsString then
                    for i = 1, #keys do reuse.Push("\"", keys[i], "\",",values[i], ","); end
                else
                    for i = 1, #keys do reuse.Push( keys[i], ",",values[i], ","); end
                end
                reuse.PopEq(",").Push(")")
            else -- 超过10个，用 Map.entry 实例化
                reuse.Push("Map.ofEntries(")
                if cfg.keyIsString then
                    for i = 1, #keys do reuse.Push("Map.entry(\"", keys[i], "\",",values[i], ")", ","); end
                else
                    for i = 1, #keys do reuse.Push("Map.entry(", keys[i], ",",values[i], ")", ","); end
                end
                reuse.PopEq(",").Push(")")
            end
            return reuse.Str();
        end,
    }

};
