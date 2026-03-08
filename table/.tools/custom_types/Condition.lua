require("custom_types/kit/Kit")

---@type Sheet.CSheet
local tbCon;

--- 计数器类条件特殊检测
local counterConNameL = {
    ["普通计数器"] = true,
    ["日常计数器"] = true,
    ["周常计数器"] = true,
    ["生涯计数器"] = true,
    ["主线计数器"] = true,
    ["支线计数器"] = true,
    ["赛季计数器"] = true,
    ["章节计数器"] = true,
    ["霸业计数器"] = true,
    ["循环消耗活动计数器"] = true,
    ["每日0点烟器计数器"] = true
}

local function counterCheck(conArgsStr)
    local conArgs = {}
    for word in string.gmatch(conArgsStr, '([^,]+)') do
        table.insert(conArgs, word)
    end
    local conName = conArgs[1]
    local tbHandle = mgr.name2sheet["计数器处理方式"];
    local handleId = tbHandle:GetIdByName(conName);
    if handleId == nil then
        return false, ErrorType.NAME_NOT_FOUND, { "计数器处理方式", conName }
    end
    local handleIdx = tbHandle:GetRecIdx(handleId);
    local argTypes = tbHandle:GetValue(handleIdx, "args");
    -- 追回个数类型->整型
    table.insert(argTypes, 1, "$计数器处理方式")
    table.insert(argTypes, "整型")
    return Kit.CheckArgTypes(table.concat(conArgs, ","), argTypes)
end

local historyValueConName = "历史值"
local function historyValueCheck(conArgsStr)
    local conArgs = {}
    for word in string.gmatch(conArgsStr, '([^,]+)') do
        table.insert(conArgs, word)
    end
    local conName = conArgs[1]
    local tbHandle = mgr.name2sheet["历史值处理方式"];
    local handleId = tbHandle:GetIdByName(conName);
    if handleId == nil then
        return false, ErrorType.NAME_NOT_FOUND, { "历史值处理方式", conName }
    end
    local handleIdx = tbHandle:GetRecIdx(handleId);
    local argTypes = tbHandle:GetValue(handleIdx, "args");
    -- 追回个数类型->整型
    table.insert(argTypes, 1, "$历史值处理方式")
    table.insert(argTypes, "整型")
    return Kit.CheckArgTypes(table.concat(conArgs, ","), argTypes)
end

CustomType.Condition = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_LuaData,
    SupportLuaField = true,
    ---@param data string @字符串
    ---@return boolean, string
    Init = function()
        tbCon = mgr.name2sheet["条件表"];

        return true;
    end,

    ---@param field Sheet.CField
    Start = function(field)
        ---@type Sheet.CSheet
        local tb = field.sheet;
        local codes = field.typeName;

        field._Condition = {
            ---是否多格配置，false表示单格配置
            comboTag = false;
            ---多络配置时的类型字段
            conTypeKey = "";
            conArgsKey = "";
            conNeedKey = "";
        };

        local cfg = field._Condition;
        -- 如果Condition有带附加列，则用附加列数据
        if codes ~= "" then
            local _, _, retConType, retConArgs, retConNeed = codes:find("^([^,]+),([^,]+),([^,]+)$");
            cfg.comboTag = true;
            cfg.conTypeKey = retConType;
            cfg.conArgsKey = retConArgs;
            cfg.conNeedKey = retConNeed;

            if tb.code2field[cfg.conTypeKey] == nil then
                return false, string.format("配置的列代码[%s]无效！", cfg.conTypeKey);
            end
            if tb.code2field[cfg.conArgsKey] == nil then
                return false, string.format("配置的列代码[%s]无效！", cfg.conArgsKey);
            end
            if tb.code2field[cfg.conNeedKey] == nil then
                return false, string.format("配置的列代码[%s]无效！", cfg.conNeedKey);
            end
        end
        return true;
    end,

    ---@param data string @字符串
    ---@param recIdx number @lineNumber
    ---@param field Sheet.CField
    ---@return boolean, ConditionValue
    Handler = function(data, recIdx, subIdx, field)
        local cfg = field._Condition;
        -- 如果需要附加列组合，则把data数据重新进行组合
        if cfg.comboTag then
            local tmpStr = '';
            local conType, conArgs, conNeed = field.sheet:GetValue(recIdx, cfg.conTypeKey, cfg.conArgsKey, cfg.conNeedKey);
            if conArgs ~= nil and #conArgs > 0 then
                tmpStr = Kit.ListJoin(conArgs, ',');
            end
            if conNeed ~= 0 then
                if tmpStr ~= '' then
                    tmpStr = string.format('%s%s%s', tmpStr, ',', conNeed);
                else
                    tmpStr = string.format('%s', conNeed)
                end
            end
            if tmpStr ~= '' then
                data = string.format('%s%s%s', conType, ':', tmpStr);
            else
                data = string.format('%s', conType)
            end
        end
        -- 如果没数据，则不进行解析
        if data == "" then
            return true, nil;
        end

        -- format
        -- conname
        local ret, _, conName, conArgStr = data:find("^([^:]+):?([^$]*)$");
        if not ret then
            return false, "format error!" .. data;
        end
        local conId = tbCon:GetIdByName(conName, field, recIdx, subIdx);
        if conId == nil then
            return false, "error condition name"
        end
        local conIdx = tbCon:GetRecIdx(conId);
        local argTypes = tbCon:GetValue(conIdx, "args");

        local checkRet, checkResult, errorArgs = false, nil, nil

        --- 计数器类条件特殊检测
        if counterConNameL[conName] then
            checkRet, checkResult, errorArgs = counterCheck(conArgStr)
        elseif conName == historyValueConName then
            checkRet, checkResult, errorArgs = historyValueCheck(conArgStr)
        else
            checkRet, checkResult, errorArgs = Kit.CheckArgTypes(conArgStr, argTypes)
        end

        if checkRet == false then
            if checkResult == ErrorType.ARG_LENGTH_NOT_MATCH then
                return false, string.format('ERROR: 参数长度不匹配，需要 %s 个，实际提供 %s 个！', errorArgs[2], errorArgs[1])
            elseif checkResult == ErrorType.MUST_NOT_SURE_ARGS then
                return false, string.format('ERROR: %s 必须是不定参！', errorArgs[1])
            elseif checkResult == ErrorType.FORBIDDEN_NOT_SURE_ARGS then
                return false, string.format('ERROR: %s 禁止传入不定参！', errorArgs[1])
            elseif checkResult == ErrorType.EXCEL_NOT_EXIST then
                return false, string.format('ERROR: %s 表格未找到！', errorArgs[1])
            elseif checkResult == ErrorType.NAME_NOT_FOUND then
                return false, string.format('ERROR: %s 表格中未找到 %s 的名字记录！', errorArgs[2], errorArgs[1])
            elseif checkResult == ErrorType.ARG_TYPE_NOT_MATCH then
                return false, string.format('ERROR: 数据类型不匹配，需要类型为： %s, 实际传入值为： %s ！', errorArgs[2], errorArgs[1])
            elseif checkResult == ErrorType.BOOL_TYPE_NOT_MATCH then
                return false, string.format('ERROR: 布尔类型传参错误，需要传入 0/1/true/false ，实际传入值为 %s ！', errorArgs[1])
            end
        end

        ---@class ConditionValue
        local conValue = {
            ---@type number 条件ID
            conId = conId,
            ---@type any[] 条件参数
            args = checkResult
        };
        return true, conValue;
    end,

    TypeStr = {
        C = "number", -- TODO:这个类型要考虑实际导出数据，这里只是为了先保证产物一致
        PB = "pb_condition",
    },

    Exporter = {
        ---@param value ConditionValue @第几个条件
        ---@return string
        C = function(value)
            if not Works.ExportPbFlag then
                if value == nil then
                    return ""
                end
                if #value.args > 0 then
                    for k, v in pairs(value.args) do
                        --如果是不定参  先转换成字符串
                        if type(v) == 'table' then
                            local temp = '{' .. table.concat(v, ", ") .. '}'
                            value.args[k] = temp
                        end
                    end
                    return "{" .. value.conId .. ", {" .. table.concat(value.args, ", ") .. "}}"
                else
                    return "{" .. value.conId .. "}"
                end
            else
                if value == nil then
                    return {}
                    --return ""
                end

                local outValue = {}
                outValue.cond_tid = value.conId; --条件tid
                outValue.args = {}; --条件参数

                if #value.args > 0 then

                    for k, v in pairs(value.args) do
                        --如果是不定参  先转换成字符串
                        if type(v) == 'table' then
                            local temp = '{' .. table.concat(v, ", ") .. '}'
                            print("k:" .. k .. ",temp:" .. temp)
                            value.args[k] = temp
                        end
                        --print("k:"..k..",v:"..v)
                        local arg_data = {
                            arg_in_num = 0, -- 默认值
                            arg_in_str = "",
                        }
                        if type(v) == "number" then
                            arg_data.arg_in_num = v
                        elseif type(v) == "string" then
                            arg_data.arg_in_str = v
                            local num = tonumber(v)
                            if num then
                                arg_data.arg_in_num = num
                            end
                        end
                        table.insert(outValue.args, arg_data)
                    end

                    return outValue;
                    --return "{" .. value.conId .. ", {" .. table.concat(value.args, ", ") .. "}}"
                else
                    --return "{" .. value.conId .. "}"
                    return outValue;
                end
            end


        end,

        ---@param value ConditionValue @第几个条件
        ---@return string
        E = function(value)
            if value == nil then
                return ""
            end
            if #value.args > 0 then
                for k, v in pairs(value.args) do
                    --如果是不定参  先转换成字符串
                    if type(v) == 'string' and v:find('{') then
                        local temp = '[' .. v:sub(2, #v - 1) .. ']'
                        value.args[k] = temp
                    end
                end
            end
            return "{" .. value.conId .. ", {" .. table.concat(value.args, ", ") .. "}}"
        end,
    },
    DefaultValue = {
        C = "nil",
    },
};