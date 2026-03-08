--- 自定义类型支持脚本
---@author shanggjm

-- 模板如下：
--[[

--- 源数据类型（必有）
CustomType.TypeName = {
    --- 源数据类型（必有）
    ---@type SheetEFVT
    SrcValueType = Sheet.EFVT_String, -- 决定了 Handler data参数的类型
    --- 返回数据类型（必有）
    ---@type SheetEFVT
    ResultValueType = Sheet.EFVT_String, -- 决定了 Handler 返回值的类型，也决定了Exporter里data参的值
    ---是否支持LuaField使用此类型
    SupportLuaField = false,
    --- 返回 boolean,执行时机为初始化表格之后，解析自定义数据之前
    ---@return boolean
    Init = function()
        return true;
    end,
    --- 该列开始解析
    ---@param field Sheet.CField
    ---@return boolean, string | nil 失败返回 false,原因，成功返回 true 即可
    Start = function(field)
        return false, "未实现，联系程序同学！";
        -- return true;
    end,
    ---数据处理函数,data的类型为 SrcValueType，返回值类型必须符合 ResultValueType
    ---@param data any 数据，实际类型受 SrcValueType 约束（EFVT_Int->number,EFVT_Float->number,EFVT_Bool->boolean,EFVT_String->string)
    ---@param recIdx number 当前角析的是哪一行的数据
    ---@param subIdx number 当前角析的是该数据的第几个下标（数组专用，非数组衡为1）
    ---@param field Sheet.CField 当前所解析的实际类
    ---@return boolean, string | any 失败返回false,原因，成功返回 true,数据 数据实际类型受 ResultValueType 约束（EFVT_Int->number,EFVT_Float->number,EFVT_Bool->boolean,EFVT_String->string,EFVT_LuaData->自己定义的类型描述)
    Handler = function(data, recIdx, subIdx, field)
        return false, "未实现，联系程序同学！";
        -- return true, data;
    end,
    --- 该列解析结束
    ---@param field Sheet.CField
    ---@return boolean, string | nil 失败返回 false,原因，成功返回 true 即可
    End = function(field)
        return false, "未实现，联系程序同学！";
        -- return true;
    end,
    --- 描述类型
    --- field:GetTypeStr(groupName);
    TypeStr = { -- 这里面可以是文本，也可以是函数
        C = "string",
        ---@param field Sheet.CField
        J = function(field)
            return "String";
        end
    },
    --- 类型的默认值，这里面可以是文本，也可以是函数
    --- local typeStr = field:GetDefaultValue(groupName);
    DefaultValue = {
        C = "nil",
        ---@param field Sheet.CField
        J = function(field)
            return "null";
        end
    },
    --- 导出函数，数据为Handler返回的值，Key C/E 是表格中第一格的对应的方案名 C: E:
    --- local value = field:GetParsedValue(recIdx, groupName);
    Exporter = { -- 以下函数的第一参，是Handler函数的返回值里的数据
        ---@param data any

        C = function(data, recIdx, field, subIdx )
            return tostring(data);
        end,
        ---@param field Sheet.CField
        E = function(data, recIdx, field, subIdx )
            return tostring(data);
        end,
    },
    --- 自定义类型的定制行为，允许导出流程制定一些通用的过程，用于特定导出环节使用
    --- local ret = field:RunCustomAction("Action1", arg1, arg2);
    Action = {
        ---@param field Sheet.CField
        Action1 = function(field, arg1, arg2)
            return ret;
        end
    }
}
]]

-- 合法的自定义值类型
local validSrcValueType = {
    [Sheet.EFVT_Int] = true;
    [Sheet.EFVT_Float] = true;
    [Sheet.EFVT_String] = true;
    [Sheet.EFVT_Bool] = true;
};
-- 合法的返回自定义值类型
local validResuleValueType = {
    [Sheet.EFVT_Int] = true;
    [Sheet.EFVT_Float] = true;
    [Sheet.EFVT_String] = true;
    [Sheet.EFVT_Bool] = true;
    [Sheet.EFVT_LuaData] = true;
};

CustomType = {};
-- 遍历custom_types加载脚本
requireDir("custom_types/");

local function typeInit()
    for customType,cfg in pairs(CustomType) do
        if cfg.Init ~= nil then
            if type(cfg.Init) ~= "function" then
                return false, string.format("请联系开发同学，自定义类型[%s]的配置中的[Init]不是可执行函数", customType);
            end
            local ret, res, err = pcall(cfg.Init);
            if not ret then
                return false, string.format("请联系开发同学，自定义类型[%s]的初始化出错了:\n%s", customType, res);
            end
            if not res then
                return false, err;
            end
        end
    end
    return true;
end

---临时的类型变量
---begin -> custom -> end
local parser;

--- 自定义类型函数列解析前调用(由SgTool的C层里调用)
---@param type string @自定义类型的名字
---@param field Sheet.CField @字段
local function fieldStart(type, field)
    parser = CustomType[type];
    if parser.Start then
        return parser.Start(field);
    end
    return true;
end

---@param data any @根据 SetCustomType 的第二参来定类型
---@param recIdx number @记录索引
---@param subIdx number @数组下标
---@param field Sheet.CField @字段
local function fieldHandler(data, recIdx, subIdx, field)
    return parser.Handler(data, recIdx, subIdx, field);
end

--- 自定义类型函数列解析后调用(由SgTool的C层里调用)
---@param field Sheet.CField 字段
local function fieldEnd(field)
    if parser.End then
        return parser.End(field);
    end
    return true;
end

--- 取自定义类型的导出函数
---@param customType string @类型
---@param groupName string @表格分组
---@return function | nil
function GetCustomTypeExportFunc(customType, groupName)
    local customExporter = CustomType[customType].Exporter;
    local func = customExporter ~= nil and customExporter[groupName] or nil;
    if type(func) == "function" then
        return func;
    end
    return nil;
end

--- 取自定义类型的导出函数
---@param customType string @类型
---@param groupName string @表格分组
---@param field Sheet.CField @列
---@return function | nil
function GetCustomTypeStr(customType, groupName, field)
    local typeStrs = CustomType[customType].TypeStr;
    if typeStrs == nil then
        return typeStrs;
    end
    local typeStr = typeStrs[groupName];
    if type(typeStr) == "function" then
        return typeStr(field)
    end
    return typeStr;
end

--- 取自定义类型的导出函数
---@param customType string @类型
---@param groupName string @表格分组
---@param field Sheet.CField @列
---@return function | nil
function GetCustomDefaultValue(customType, groupName, field)
    local defValues = CustomType[customType].DefaultValue;
    if defValues == nil then
        return defValues;
    end
    local defValue = defValues[groupName];
    if type(defValue) == "function" then
        return defValue(field)
    end
    return defValue;
end

--- 取自定义类型的导出函数
---@param customType string @类型
---@param field Sheet.CField @列
---@return function | nil
function RunCustomDefaultValue(customType, field)
    local defValues = CustomType[customType].DefaultValue;
    if defValues == nil then
        return defValues;
    end
    local defValue = defValues[groupName];
    if type(defValue) == "function" then
        return defValue(field)
    end
    return defValue;
end


--------------------------------------------------------
--- 注册自定义类型
function Works.LoadCustomType()
    if not mgr:SetCustomCallBack(typeInit, fieldStart, fieldEnd, fieldHandler) then
        ToolLog("设置自定义回调函数失败，请联系开发同学检查");
        return false;
    end
    for customType,cfg in pairs(CustomType) do
        if (not validSrcValueType[cfg.SrcValueType]) then
            ToolLog("请联系开发同学，自定义类型[%s]配置中的[SrcValueType]值有误", customType);
            return false;
        end
        if (not validResuleValueType[cfg.ResultValueType]) then
            ToolLog("请联系开发同学，自定义类型[%s]配置中的[ResultValueType]值有误", customType);
            return false;
        end
        if (type(cfg.Handler) ~= "function") then
            ToolLog("请联系开发同学，自定义类型[%s]没有配置[Handler]函数", customType);
            return false;
        end
        if (cfg.TypeStr == nil) then
            cfg.TypeStr = {}
        end
        if (cfg.DefaultValue == nil) then
            cfg.DefaultValue = {}
        end
        -- 检查必选参数
        mgr:SetCustomType(customType, cfg.SrcValueType, cfg.ResultValueType);
    end
    return true;
end