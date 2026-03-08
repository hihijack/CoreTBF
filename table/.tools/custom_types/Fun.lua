--- Fun 函数类型
---@author shanggjm

local reuse = LTC.CreateStrBuilder();
local fOut = Sheet.COutFile.Out;

---@type number 全局索引，同时也是GList的长度
local GIdx = 0;
---@type ParseTree[] 全局的函数解析结果列表
local GList = {};
---@type table<string,number> 函数体对应的全局索引
local FuncBody2GIdx = {};


---@Fun{V}:(Q/Quest)QuestActor:事件接口
---declare: (Q/Quest)QuestActor
---lib: 事件接口

---这个函数 _Ext 里也要用
---@param declare string 字段类型附加文本
---@param body string 函数体
---@param lib string 字段类型备注
---@param fromField Sheet.CField | LuaField 这个是来源的列，如果是 LuaField，要取出对应的源 field
---@param fromRecIdx number 来源的行索引
---@param fromSubIdx number 来源的列索引
---@return boolean, ParseTree, number  其中 ParseTree 的 extData 是body(解析时传入的)
local function ParseFieldFunc(declare, body, lib, fromField, fromRecIdx, fromSubIdx)
    -- print("ParseFieldFunc", " - declare:", declare, ",body:", body, ",lib:", lib, ",fromField:", fromField, ",fromRecIdx:", fromRecIdx, ",fromSubIdx:", fromSubIdx);
    if fromField.isLuaField then
        fromSubIdx = fromField:GetSubIdxInField(fromRecIdx)
        fromField = fromField.field;
    end

    local funcBody = declare .. "{\n" .. body .. "\n}"
    local idx = FuncBody2GIdx[funcBody];
    if idx ~= nil then -- 全局缓存过这个函数，单独处理引用关系
        local funObj = GList[idx];
        if REF_MGR ~= nil and fromField ~= nil and funObj.RefList ~= nil then
            for _, obj in ipairs(funObj.RefList) do
                REF_MGR.AddLink(obj.sheet, obj.recId, fromField, fromField.sheet:GetRecID(fromRecIdx), fromSubIdx);
            end
        end
        return true, funObj, idx;
    end
    GIdx = GIdx + 1;
    FuncBody2GIdx[funcBody] = GIdx;
    local rt, funObj = funMgr:ParseExpr("fun _f_" ..funcBody, lib, fromField, fromRecIdx, fromSubIdx, body);
    if not rt then -- 出错时，funObj是文本
        return false, string.format("\n\n%s", funObj), false;
    end
    GList[GIdx] = funObj;
    if REF_MGR ~= nil and fromField ~= nil and funObj.RefList ~= nil then
        for _, obj in ipairs(funObj.RefList) do
            REF_MGR.AddLink(obj.sheet, obj.recId, fromField, fromField.sheet:GetRecID(fromRecIdx), fromSubIdx);
        end
    end
    return true, funObj, GIdx;
end

local lanMap = {
    C = "lua",
    E = "erlang",
    J = "java"
};

--函数里，文本常量的处理函数，比如生成的函数中用于替换为多语言变量等
--多语言的文本常量处理函数
local stringParser = {
    ["C"] =  function(str)
        -- 去掉两边的引号才是真的文本内容
        local realStr = str:sub(2,-2);
        if realStr == "" then return '""'; end
        -- 非空文本才生成多语言
        local id = LocStringCollector:GenId(str:sub(2,-2));
        return 'Localize.Text('..id..')';
    end
}

---@class FunObject
---@field declare string
---@field lib string
---@field count number 函数数量
---@field funObjList ParseTree[]
---@field params {code:string,type:string}[] 参数列表
---@field paramCount number
---@field retType string 返回值类型
---@field GIdx2FunIdx table<number, number> 本列中首次出现某个全局函数的索引（对应上面的funIdx，即funList中的索引)，解析后清为nil
---@field funFieldCount number
---@field funFieldIdx table<Sheet.CField|LuaField, number>

---@param field Sheet.CField|LuaField
local function InitFuncField(field)
    ---@type Sheet.CSheet
    local tb = field.sheet;
    ---@type FunObject
    field._Func = {
        declare = field.typeName,
        lib = field.typeComment,
        count = 0,
        funObjList = {},
        params = {},
        paramCount = 0,
        retType = "void",
        GIdx2FunIdx = {},
        funFieldCount = 0,
        funFieldIdx = {},
    };
    local cfg = field._Func;
    for v,t in cfg.declare:gmatch("(%w+)/(%w+)") do
        table.insert(cfg.params, {code = v, type = t});
    end
    cfg.paramCount = #cfg.params;
    local rt,_, retType = cfg.declare:find("%)(.+)");
    if not rt then
        retType = "void"; -- 没有配置返回值类型，当做 void 处理
    end
    cfg.retType = retType;
    --- 获取指定索引在本列中的缓存位置
    cfg._cacheToFieldFunIdx = function (globalIdx, funObj)
        local funIdx = cfg.GIdx2FunIdx[globalIdx];
        if funIdx ~= nil then -- 本列中缓存过这个globalIdx
            return funIdx;
        end
        cfg.count = cfg.count + 1;
        cfg.funObjList[cfg.count] = funObj;
        cfg.GIdx2FunIdx[globalIdx] = cfg.count;
        return cfg.count;
    end

    cfg.getParsedFunctions = function(groupName)
        local language = lanMap[groupName];
        if Works.ExportPbFlag and language == "lua" then
            language = "cs"
        end
        local strParser = stringParser[groupName];
        local list = {};
        local fieldIdxInSheet = field:GetFuncIdxInSheet();
        for funIdx, funObj in ipairs(cfg.funObjList) do
            local funStr = funMgr:GenFunStr(funObj, language, strParser);
            if groupName == "C" then
                if not Works.ExportPbFlag then
                    ---lua
                    list[funIdx] = "f" .. funIdx .. " = " .. funStr:gsub(" _f_", "", 1); -- 每行保留匿名函数
                else
                    ---cs
                    funStr = funStr:gsub("_f_", "", 1);
                    funStr = funStr:gsub("->", "=>", 1);
                    list[funIdx] = funStr
                end

            elseif groupName == "E" then
                list[funIdx] = funStr:gsub("_f_", "f" .. fieldIdxInSheet .. "_".. funIdx .."_", 1);
            elseif groupName == "J" then
                list[funIdx] = funStr:sub(4); -- java的结果是 _f_() -> { ... }, 去掉前 _f_
            end
        end
        return #list > 0 and list or nil;
    end

    cfg.getBodyList = function()
        local list = {};
        for funIdx, funObj in ipairs(cfg.funObjList) do
            list[funIdx] = funObj.extData:gsub('"', '\\"'):gsub("\n", "\\n");
        end
        return #list > 0 and list or nil;
    end

    ---当field是luaField时，tb将会是nil
    if tb ~= nil then
        if (tb._Func == nil) then
            tb._Func = {
                funFieldCount = 0;
                ---@type table<Sheet.CField|LuaField, number> 函数列的索引
                funFieldIdx = {};
            }
        end
        tb._Func.funFieldCount = tb._Func.funFieldCount + 1;
        tb._Func.funFieldIdx[field] = tb._Func.funFieldCount;
    else
        ---LuaField中的Func处理
        field._Func.funFieldCount = field._Func.funFieldCount + 1;
        field._Func.funFieldIdx[field] = field._Func.funFieldCount;
    end
    return true;
end

CustomType.Fun = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_Int,
    ---是否支持LuaField使用此类型
    SupportLuaField = true;
    Init = function()
        if not funMgr:Init() then
            return false, "初始化函数库失败!";
        end
        return true;
    end,
    ---@param field Sheet.CField | LuaField
    Start = function (field)
        return InitFuncField(field);
    end,
    ---@param body string
    ---@param recIdx number
    ---@param field Sheet.CField | LuaField
    ---@return boolean, string
    Handler = function(body, recIdx, subIdx, field)
        if body == "" then
            return true, 0;
        end
        local cfg = field._Func;
        local ret, funObj, globalIdx = ParseFieldFunc(cfg.declare, body, cfg.lib, field, recIdx, subIdx);
        if not ret then
            return false, funObj, false; --失败时这个funObj是错误文本
        end
        return true, cfg._cacheToFieldFunIdx(globalIdx, funObj);
    end,
    TypeStr = {
        ---@param field Sheet.CField | LuaField
        C = function(field)
            -- 非数组直接 fun(a1:t1):ret
            -- 数组要防止外层加上[]被识别为返回值，要加上小括号包一下 (fun(a1:t1):ret)[]
            local cfg = field._Func;
            reuse.Reset().Push( field.isArray and "(" or "", "fun(");
            local ClientLanType = "lua"
            if Works.ExportPbFlag == true then
                ClientLanType = "cs"
            end
            for _, param in ipairs(cfg.params) do
                reuse.Push(param.code, ":", funMgr:GetLanTypeStr(param.type, ClientLanType), ",");
            end
            reuse.PopEq(",").Push("):", funMgr:GetLanTypeStr(cfg.retType, ClientLanType), field.isArray and ")" or "");
            return reuse.Str();
        end,
        ---@param field Sheet.CField | LuaField
        J = function(field)
            return "I"..field.code:upperFirst();
        end
    },
    DefaultValue = {
        C = "nil",
        J = "null"
    },
    Exporter = {
        ---@param funIdx number
        ---@return string
        E = function(funIdx, recIdx, field)
            if not Works.ExportPbFlag then
                if funIdx == 0 then
                    return nil;
                end
                local cfg = field._Func;
                return string.format("fun f%d_%d_/%d", field:GetFuncIdxInSheet(), funIdx, cfg.paramCount);
            else
                return funIdx == 0 and "nil" or string.format("f%d.f%d", field:GetFuncIdxInSheet(), funIdx);
            end
        end,
        ---@param funIdx number
        ---@param recIdx number
        ---@param field Sheet.CField | LuaField
        ---@return string
        C = function(funIdx, recIdx, field)
            return funIdx == 0 and "nil" or string.format("f%d.f%d", field:GetFuncIdxInSheet(), funIdx);
        end,
        ---@param funIdx string @字符串
        ---@param recIdx number
        ---@param field Sheet.CField | LuaField
        ---@return string
        J = function(funIdx, recIdx, field)
            return funIdx == 0 and "null" or string.format("f%d[%d]", field:GetFuncIdxInSheet(), funIdx);
        end,
    },

    Action = {
        ---生成并写出JAVA类定义
        ---@param field Sheet.CField
        ---@param file Sheet.COutFile
        OutJavaClass = function(field, file)
            -- 函数生成 run 接口
            local cfg = field._Func;
            local retType = funMgr:GetLanTypeStr(cfg.retType, "java") or "[未知类型]";
            local params = {};
            for i, param in ipairs(cfg.params) do
                params[i] = string.format("%s %s", funMgr:GetLanTypeStr(param.type, "java") or "[未知类型]", param.code);
            end

            fOut(file, "\t// ", field.customTypeName, "<", cfg.declare, ":", cfg.lib, ">\r\n",
                    "\tpublic interface I", field.code:upperFirst(), "{\r\n",
                    "\t\tpublic ", retType, " run(", params, ", ", ");\r\n",
                    "\t}\r\n"
            );
        end,
        ---生成并写出CSharp类定义
        ---@param field Sheet.CField
        ---@param file Sheet.COutFile
        OutCSharpClass = function(field, file)
            -- 函数生成 run 接口
            local cfg = field._Func;
            local retType = funMgr:GetLanTypeStr(cfg.retType, "cs") or "[未知类型]";
            local params = {};
            for i, param in ipairs(cfg.params) do
                params[i] = string.format("%s %s", funMgr:GetLanTypeStr(param.type, "java") or "[未知类型]", param.code);
            end

            fOut(file, "\t// ", field.customTypeName, "<", cfg.declare, ":", cfg.lib, ">\r\n",
                    "\tpublic interface I", field.code:upperFirst(), "{\r\n",
                    "\t\tpublic ", retType, " run(", params, ", ", ");\r\n",
                    "\t}\r\n"
            );
        end,
    }
};

---获取指定表中，所有被引用列导出的列
---@return Sheet.CField[]
function Sheet.CSheet:GetExportRefFuncFields(groupName)
    local fields = {};
    for _, field in ipairs(self.fields) do
        if field._Func and field:HasExportRef(groupName) then
            table.insert(fields, field);
        end
    end
    return fields;
end

---如果自己是函数列，取出它在表格中是第几个函数列
---@return number | nil
function Sheet.CField:GetFuncIdxInSheet()
    if self._Func then
        return self.sheet._Func.funFieldIdx[self];
    end
    return nil;
end

---获取指定列的所有函数体原文本
---@return string[] | nil
function Sheet.CField:GetFuncBodyList()
    if self._Func ~= nil then -- 非函数列没有
        return self._Func.getBodyList();
    end
    return nil;
end

---获取指定列的所有函数体转换后的文本
---@return string[] | nil
function Sheet.CField:GetFuncParsedBodyList(groupName)
    if self._Func ~= nil then -- 非函数列没有
        return self._Func.getParsedFunctions(groupName);
    end
    return nil;
end

-----获取指定表中，所有被引用列导出的列
---@return LuaField[]
function Sheet.CSheet:GetExtExportRefFuncFields(groupName)
    if self._Ext == nil then
        return;
    end
    local fields = {};
    for _, luaField in ipairs(self:GetExtFields(groupName)) do
        if luaField._Func then
            table.insert(fields, luaField);
        end
    end
    return #fields > 0 and fields or nil;
end

---如果自己是函数列，取出它在表格中是第几个函数列
---@return number | nil
function LuaField:GetFuncIdxInSheet()
    if self._Func then
        return self._Func.funFieldIdx[self];
    end
    return nil;
end

---获取指定列的所有函数体原文本
---@return string[] | nil
function LuaField:GetFuncBodyList()
    if self._Func ~= nil then -- 非函数列没有
        return self._Func.getBodyList();
    end
    return nil;
end

---获取指定列的所有函数体转换后的文本
---@return string[] | nil
function LuaField:GetFuncParsedBodyList(groupName)
    if self._Func ~= nil then -- 非函数列没有
        return self._Func.getParsedFunctions(groupName);
    end
    return nil;
end