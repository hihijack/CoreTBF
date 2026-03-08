--- 生成服务端配置数据的 erl 文件

local GROUP_NAME = "E";

local REUSE_PARAM_TABLE = {};

local fOut = Sheet.COutFile.Out;

--- 字段导出服务端Erl，判断表格是否为空格
--- 注意这个接口不支持 LuaField!!!
---@param field Sheet.CField
---@param value string
---@param recIdx number
---@return boolean
local function FieldExportErlIsEmpty(field, value, recIdx)
    if value == nil then
        return true;
        --数组
    elseif value == "" then
        return field.isArray or field.type == Sheet.EFT_Custom or field.IsEmpty(field, recIdx);
        --自定义格式
    elseif value == "[]" then
        return field.isArray;
    else
        return field.IsEmpty(field, recIdx)
    end
end

---收集记录集合
---@param tb Sheet.CSheet
---@param fields Sheet.CField[]
---@param extFields LuaField[]
---@param funLines Sheet.COutFile
local function CollectFields(tb, fields, extFields, funLines, exportLines, headLines, exportTypeLines, isExportName)
    -- 生成头定义，可以把自定义类型和基础类型合在一起生成
    ---@type (Sheet.CField|LuaField) []
    local allFields = {};
    for _, f in ipairs(fields) do
        table.insert(allFields, f)
    end
    for _, f in ipairs(extFields) do
        table.insert(allFields, f)
    end

    local paramCnt, param;
    -- 表上有键，用表键生成函数，否则用ID列进行生成
    paramCnt = 1;
    param = tb.idField.code:upperFirst();
    local upperCode = string.upper(tb:GetGroupCode(GROUP_NAME));
    fOut(exportTypeLines, "-export_type([", tb.idField.code, "/0]).\r\n");
    fOut(funLines, "% [类型]表格主键：", tb.idField.name, "\r\n",
        "-type ", tb.idField.code, "() :: integer().\r\n");

    if tb:HasGroup("IDList") then
        -- 需要导出ID列，就导出ID列
        fOut(funLines, "%% 所有ID列表\r\n",
            "id_list() -> [", tb:GetIdList(), ",", "].\r\n");
        fOut(exportLines, "-export([id_list/0]).\r\n");
        -- 头文件
        fOut(headLines, "%% 所有ID列表\r\n",
            "-define(ID_LIST_", upperCode, ", [", tb:GetIdList(), ",", "]).\r\n")
    end

    if tb:HasGroup("MaxID") then
        -- 需要导出ID列，就导出ID列
        fOut(funLines, "%% 最大ID\r\n",
            "max_id() -> ", tb:GetMaxId(), ".\r\n");
        fOut(exportLines, "-export([max_id/0]).\r\n");

        fOut(headLines, "%% 最大ID\r\n",
            "-define(MAX_ID_", upperCode, ", ", tb:GetMaxId(), ").\r\n");
    end

    fOut(funLines, "%% 记录是否存在\r\n",
        "exist(", param, ") -> e_(", param, ").\r\n");
    fOut(exportLines, "-export([exist/", paramCnt, "]).\r\n");

    if tb:HasGroup("Assert") then
        fOut(funLines, "%% 断言记录是否存在\r\n",
            "assert(", param, ") -> kit:assert(exist(", param, "), error:err_TB_TID_NOT_EXIST([", param, "])).\r\n");
        fOut(exportLines, "-export([assert/", paramCnt, "]).\r\n");
    end

    if #allFields == 0 then
        return ;
    end
    fOut(funLines, "\r\n%% 取值函数\r\n");
    local nameField = tb.nameField
    if isExportName then
        fOut(funLines, "%% ", nameField.name:gsub("\n", " "), "\r\n",
            nameField.code, "(", param, ", Def) -> case v", 0, "_(", param, ") of no_cfg -> Def; V -> V end.\r\n");
        fOut(exportLines, "-export([", nameField.code, "/", paramCnt + 1, "]).\r\n");
    end
    for i, field in ipairs(allFields) do
        if field._Func == nil then
            fOut(funLines, "%% ", field.name:gsub("\n", " "), "\r\n",
                field.code, "(", param, ", Def) -> case v", i, "_(", param, ") of no_cfg -> Def; V -> V end.\r\n");
            fOut(exportLines, "-export([", field.code, "/", paramCnt + 1, "]).\r\n");
        else
            local cfg = field._Func;
            local funParamCnt = cfg.paramCount;
            local funParamsDot = "";
            local funParams = "";
            if funParamCnt > 0 then
                funParamsDot = ", ";
                local params = REUSE_PARAM_TABLE; -- 复用, concat时需要指定长度
                for i, param in ipairs(cfg.params) do
                    params[i] = param.code;
                end
                funParams = table.concat(params, ", ", 1, funParamCnt);
            end
            fOut(funLines, "%% ", field.name, "\r\n");
            if field.isArray then
                fOut(funLines, "run_", field.code, "(", param, ", ArrIdx", funParamsDot, funParams, ", Def) -> case v", i, "_(ArrIdx, ", param, ") of no_cfg -> Def; F -> F(", funParams, ") end.\r\n");
                fOut(exportLines, "-export([run_", field.code, "/", paramCnt + funParamCnt + 2, "]).\r\n");
            else
                fOut(funLines, "run_", field.code, "(", param, funParamsDot, funParams, ", Def) -> case v", i, "_(", param, ") of no_cfg -> Def; F -> F(", funParams, ") end.\r\n");
                fOut(exportLines, "-export([run_", field.code, "/", paramCnt + funParamCnt + 1, "]).\r\n");
            end
        end
    end
end

---收集代码集合
---@param tb Sheet.CSheet
---@param funLines Sheet.COutFile
local function CollectCodeName(tb, funLines, exportLines, headLines)
    if tb.codeNameField ~= nil and tb.codeNameField:HasGroup(GROUP_NAME) and #tb.codeNameField._CodeName.list > 0 then
        fOut(funLines, "\r\n%% 代码别名函数\r\n");
        fOut(headLines, "\r\n%% 代码别名函数\r\n");
        local hasName = tb.nameField ~= nil;
        for _, obj in ipairs(tb.codeNameField._CodeName.list) do
            local code = obj.code:upper();
            if hasName then
                fOut(funLines, "code_", code, "() -> ", obj.id, ".\t%%", obj.name, "\r\n");
            else
                fOut(funLines, "code_", code, "() -> ", obj.id, ".\r\n");
            end
            fOut(exportLines, "-export([code_", code, "/0]).\r\n");

            --头文件
            fOut(headLines, "-define(CODE_", code, ", ", obj.id, ").\t%%", obj.name or "nil", "\r\n");
        end
    end

end

--- 收集枚举集合
---@param tb Sheet.CSheet
---@param funLines Sheet.COutFile
---@param exportLines Sheet.COutFile
---@param headLines Sheet.COutFile
---@param exportTypeLines Sheet.COutFile
local function CollectEnums(tb, funLines, exportLines, headLines, exportTypeLines)
    --- 枚举列包括扩展列中的枚举，以及自定义列关联的枚举列
    ---@type (Sheet.CField|LuaField)[]
    local enumFields = {};
    for _, f in ipairs(tb:GetExportRefEnumFields(GROUP_NAME)) do
        table.insert(enumFields, f);
    end
    for _, f in ipairs(tb:GetExtEnumFields(GROUP_NAME)) do
        table.insert(enumFields, f);
    end

    local first = false;
    for _, field in ipairs(enumFields) do
        if not first then
            fOut(funLines, "\r\n%% 枚举函数\r\n");
            fOut(headLines, "\r\n%% 枚举函数\r\n");
            first = true;
        end
        fOut(exportTypeLines, "-export_type([", field.code, "/0]).\r\n");
        fOut(funLines, "% [类型]表格枚举：", field.name, "\r\n",
            "-type ", field.code, "() :: integer().\r\n");
        for _, enum in ipairs(field.enums) do
            if enum.code ~= "" then
                fOut(funLines, "enum_", enum.code, "() -> ", enum.value, ".\t%%", enum.name, "\r\n");
                fOut(exportLines, "-export([enum_", enum.code, "/0]).\r\n");

                --头文件
                fOut(headLines, "-define(ENUM_", enum.code, ", ", enum.value, ").\t%%", enum.name, "\r\n");
            end
        end
    end
end

---收集表格函数集合
---@param fields (Sheet.CField|LuaField)[]
---@param file Sheet.COutFile
local function WriteFunctionFields(fields, file)
    if fields == nil then
        return ;
    end
    -- 写出表函数，如果有的话
    for _, f in ipairs(fields) do
        local funs = f:GetFuncParsedBodyList(GROUP_NAME);
        if funs then
            fOut(file, funs, "\r\n", "\r\n");
        end
    end
end

---收集表格函数集合
---@param tb Sheet.CSheet
local function WriteFunctions(tb, funLines)
    local FUN_HEADER = "\r\n%% 脚本函数集合\r\n";
    fOut(funLines, FUN_HEADER); -- 先写出注释，如果没有内容再回退
    WriteFunctionFields(tb:GetExportRefFuncFields(GROUP_NAME), funLines);
    WriteFunctionFields(tb:GetExtExportRefFuncFields(GROUP_NAME), funLines);
    funLines:ReplaceEnd(FUN_HEADER, ""); -- 先写出注释，如果没有内容再回退
end

---收集聚合的访问接口
---@param collectors Sheet.CSheetCollector[]
---@param funLines Sheet.COutFile
---@param exportLines Sheet.COutFile
local function CollectCollectors(collectors, funLines, exportLines)
    if collectors == nil then
        return ;
    end

    for collectorIdx, collector in ipairs(collectors) do
        local fields = collector.fields;
        local codes = {};
        local codesUpper = {};
        local names = {};
        for i, field in ipairs(fields) do
            codes[i] = field.code;
            codesUpper[i] = field.code:upperFirst();
            names[i] = field.name;
        end

        local paramDef = table.concat(codesUpper, ", ");
        local funNameDef = table.concat(codes, "_");

        fOut(funLines, "%% 聚合ID列表：", names, " + ", "\r\n");
        fOut(funLines, "get_ids_by_", funNameDef, "(", paramDef, ", Def) -> case c", collectorIdx, "_(", paramDef, ") of no_cfg -> Def; V -> V end.\r\n");
        fOut(exportLines, "-export([get_ids_by_", funNameDef, "/", #fields + 1, "]).\r\n");
    end
end

local LINE_PARTS = { "_", "_, _", "_, _, _", "_, _, _, _", "_, _, _, _, _" }

---聚合数据收集
---@param collectors Sheet.CSheetCollector[]
---@param funLines Sheet.COutFile
local function CollectCollectorDatas(collectors, funLines)
    if collectors == nil then
        return ;
    end

    for collectorIdx, collector in ipairs(collectors) do
        local fields = collector.fields;
        local values = {};
        for _, data in ipairs(collector.list) do
            mgr:GetParsedValue(data.recIdx, fields, GROUP_NAME, values);
            fOut(funLines, "c", collectorIdx, "_(", values, ", ", ") -> [", data.ids, ",", "];\r\n");
        end
        fOut(funLines, "c", collectorIdx, "_(", LINE_PARTS[#fields], ") -> no_cfg.\r\n");
    end
end

---收集聚合的访问接口
---@param indices Sheet.CSheetIndex[]
---@param funLines Sheet.COutFile
---@param exportLines Sheet.COutFile
local function CollectIndices(indices, funLines, exportLines)
    if indices == nil then
        return ;
    end

    for indexIdx, index in ipairs(indices) do
        local fields = index.fields;
        local codes = {};
        local codesUpper = {};
        local names = {};
        for i, field in ipairs(fields) do
            codes[i] = field.code;
            codesUpper[i] = field.code:upperFirst();
            names[i] = field.name;
        end

        local paramDef = table.concat(codesUpper, ", ");
        local funNameDef = table.concat(codes, "_");

        fOut(funLines, "%% 索引ID：", names, " + ", "\r\n",
            "get_id_by_", funNameDef, "(", paramDef, ", Def) -> case i", indexIdx, "_(", paramDef, ") of def -> Def; V -> V end.\r\n");
        fOut(exportLines, "-export([get_id_by_", funNameDef, "/", #fields + 1, "]).\r\n");
    end
end

---聚合数据收集
---@param tb Sheet.CSheet
---@param indices Sheet.CSheetIndex[]
---@param funLines Sheet.COutFile
local function CollectIndexDatas(tb, indices, funLines)
    if indices == nil then
        return ;
    end

    local idList = tb:GetIdList();
    for indexIdx, index in ipairs(indices) do
        local fields = index.fields;
        local values = {};

        for recIdx = 1, tb.recCount do
            mgr:GetParsedValue(recIdx, fields, GROUP_NAME, values);
            fOut(funLines, "i", indexIdx, "_(", values, ", ", ") -> ", idList[recIdx], ";\r\n");
        end
        fOut(funLines, "i", indexIdx, "_(", LINE_PARTS[#fields], ") -> def.\r\n");
    end
end

---收集数据函数集合
---@param tb Sheet.CSheet
---@param fields Sheet.CField[]
---@param extFields LuaField[]
---@param funLines Sheet.COutFile
local function CollectDataFunctions(tb, fields, extFields, funLines, isExportName)
    fOut(funLines, "\r\n%% 数据函数集合\r\n");
    local idList;

    if tb.recCount > 0 then
        idList = tb:GetIdList();
        fOut(funLines, "e_(", idList, ") -> true;\r\ne_(", ") -> true;\r\n");
    end
    fOut(funLines, "e_(_) -> false.\r\n");
    local nameField = tb.nameField
    if isExportName then
        for recIdx = 1, tb.recCount do
            local funVar = nameField:GetParsedValue(recIdx, GROUP_NAME, true);
            if not FieldExportErlIsEmpty(nameField, funVar, recIdx) then
                fOut(funLines, "v", 0, "_(", idList[recIdx], ") -> ", funVar, ";\r\n");
            end
        end
        fOut(funLines, "v", 0, "_(_) -> no_cfg.\r\n");
    end
    if #fields == 0 and #extFields == 0 then
        return ;
    end

    local fieldCnt = #fields;

    for fieldIdx, field in ipairs(fields) do
        if field._Func == nil then
            for recIdx = 1, tb.recCount do
                local funVar = field:GetParsedValue(recIdx, GROUP_NAME, true);
                if not FieldExportErlIsEmpty(field, funVar, recIdx) then
                    fOut(funLines, "v", fieldIdx, "_(", idList[recIdx], ") -> ", funVar, ";\r\n");
                end
            end
            fOut(funLines, "v", fieldIdx, "_(_) -> no_cfg.\r\n");
        else
            for recIdx = 1, tb.recCount do
                local funVar = field:GetParsedValue(recIdx, GROUP_NAME);
                if field.isArray then
                    for i = 1, #funVar do
                        if funVar[i] then
                            fOut(funLines, "v", fieldIdx, "_(", i, ",", idList[recIdx], ") -> ", funVar[i], ";\r\n");
                        end
                    end
                else
                    if funVar then
                        fOut(funLines, "v", fieldIdx, "_(", idList[recIdx], ") -> ", funVar, ";\r\n");
                    end
                end
            end
            if field.isArray then
                fOut(funLines, "v", fieldIdx, "_(_,_) -> no_cfg.\r\n");
            else
                fOut(funLines, "v", fieldIdx, "_(_) -> no_cfg.\r\n");
            end
        end
    end

    --处理扩展字段
    for extFieldIdx, field in ipairs(extFields) do
        local fieldIdx = fieldCnt + extFieldIdx;
        if field._Func == nil then
            for _, recIdx in ipairs(field:GetUsedRecIdx()) do
                local funVar = field:GetParsedValue(recIdx, GROUP_NAME, true);
                if funVar ~= nil and funVar ~= "" and funVar ~= "[]" then
                    fOut(funLines, "v", fieldIdx, "_(", idList[recIdx], ") -> ", funVar, ";\r\n");
                end
            end
            fOut(funLines, "v", fieldIdx, "_(_) -> no_cfg.\r\n");
        else
            for _, recIdx in ipairs(field:GetUsedRecIdx()) do
                local funVar = field:GetParsedValue(recIdx, GROUP_NAME);
                if field.isArray then
                    for i = 1, #funVar do
                        if funVar[i] then
                            fOut(funLines, "v", fieldIdx, "_(", i, ",", idList[recIdx], ") -> ", funVar[i], ";\r\n");
                        end
                    end
                else
                    if funVar then
                        fOut(funLines, "v", fieldIdx, "_(", idList[recIdx], ") -> ", funVar, ";\r\n");
                    end
                end
            end
            if field.isArray then
                fOut(funLines, "v", fieldIdx, "_(_,_) -> no_cfg.\r\n");
            else
                fOut(funLines, "v", fieldIdx, "_(_) -> no_cfg.\r\n");
            end
        end
    end
end

---@param tb Sheet.CSheet
---@param funLines Sheet.COutFile 复用的临时文件
---@param exportLines Sheet.COutFile 复用的临时文件
---@param exportTypeLines Sheet.COutFile 复用的临时文件
---@param headLines Sheet.COutFile 复用的临时文件
local function ExportTable(tb, funLines, exportLines, exportTypeLines, headLines)
    -- 收集要用的列号，名字列不收集,CodeName列也不收集
    local fields = tb:GetExportFields(GROUP_NAME)
    local collectors = tb:GetCollectors(GROUP_NAME)
    local indices = tb:GetIndices(GROUP_NAME)
    local extFields = tb:GetExtFields(GROUP_NAME)

    if tb:HasGroup("LimitID") then
        local maxNumber = tb:GetGroupCode("LimitID")
        local tempMaxId = tb:GetMaxId() or 0
        if maxNumber ~= nil and maxNumber ~= "" and tempMaxId > tonumber(maxNumber) then
            ToolLog("Error====>>配置超出最大Id, 表名<<==>>[%s]", tb.name)
            return false
        end
    end

    --效验IDList
    if tb:HasGroup("IDEqual") then
        if not tb.idField.relationName then
            ToolLog("Error====>>未配置引用, 表名<<==>>[%s]", tb.name)
            return false
        end
        -- 检查引用ID列必须相同
        local refTb = mgr.name2sheet[tb.idField.relationName]
        local IDList = tb:GetIdList()
        local refIDList = refTb:GetIdList()
        local isHave, refId
        for i = 1, #refIDList do
            isHave = false
            refId = refIDList[i]
            for k = 1, #IDList do
                if refId == IDList[k] then
                    isHave = true
                    break
                end
            end
            if not isHave then
                ToolLog("Error====>>配置引用ID不相等, 表名<<==>>[%s]", tb.name)
                return false
            end
        end
    end

    local isExportName = tb:HasGroup("ExportErlName")
    CollectFields(tb, fields, extFields, funLines, exportLines, headLines, exportTypeLines, isExportName); -- 收集字段函数
    CollectCollectors(collectors, funLines, exportLines); -- 收集聚合的访问接口
    CollectIndices(indices, funLines, exportLines); -- 收集索引的访问接口
    CollectCodeName(tb, funLines, exportLines, headLines);  -- 收集 CodeName
    CollectEnums(tb, funLines, exportLines, headLines, exportTypeLines);  -- 收集枚举
    CollectDataFunctions(tb, fields, extFields, funLines, isExportName);  -- 收集数据函数集
    CollectCollectorDatas(collectors, funLines); -- 收集聚合的数据
    CollectIndexDatas(tb, indices, funLines); -- 收集索引的数据
    WriteFunctions(tb, funLines);  -- 收集函数集

    if not funLines:IsEmpty() then
        local tbCode = tb:GetGroupCode(GROUP_NAME);
        local path = PATH.DIR_ERL_SRC .. "tb_" .. tbCode:lower() .. ".erl";
        local file = mgr:CreateOutFile(path);
        -- 写出文件头(取表格路径和表格名字)
        file:OutErlHeader(tb);
        -- 写出记录
        fOut(file, '-module(tb_', tbCode:lower(), ').\r\n',
            '\r\n',
            '-description("tb_', tbCode:lower(), '").\r\n',
            "-copyright({jzyx, 'www.jzyx.com'}).\r\n",
            "-author(mgtool).\r\n",
            "-vsn(1).\r\n");

        fOut(file, "\r\n%%%================================EXPORT================================\r\n");
        file:RushFile(exportLines);
        file:ReplaceEnd("\r\n", ""); -- 去除多余的换行
        fOut(file, "\r\n%%%==============================EXPORT TYPE=============================\r\n");
        file:RushFile(exportTypeLines);
        file:ReplaceEnd("\r\n", ""); -- 去除多余的换行
        fOut(file, "\r\n%%%============================EXPORT FUNCTION===========================\r\n");
        file:RushFile(funLines);
        file:ReplaceEnd("\r\n", ""); -- 去除多余的换行
        if not mgr:CloseOutFile(file) then
            return false;
        end
    end
    --头文件导出
    if not headLines:IsEmpty() then
        local tbCode = tb:GetGroupCode(GROUP_NAME);
        local path = PATH.DIR_ERL_HRL .. "tb_" .. tbCode:lower() .. ".hrl";
        local file = mgr:CreateOutFile(path);
        -- 写出文件头(取表格路径和表格名字)
        file:OutErlHeader(tb);
        -- 写出记录
        fOut(file, '-description("tb_', tbCode:lower(), '").\r\n',
            "-copyright({jzyx, 'www.jzyx.com'}).\r\n",
            "-author(tools).\r\n",
            "-vsn(1).\r\n");
        fOut(file, '-ifndef(__INCLUDE_TB_', tbCode:upper(), '_H__).')
        fOut(file, '\r\n-define(__INCLUDE_TB_', tbCode:upper(), '_H__, 1).')
        fOut(file, "\r\n%%%============================ DEFINE ===========================\r\n");
        file:RushFile(headLines);
        fOut(file, '\n\n-endif.')
        if not mgr:CloseOutFile(file) then
            return false;
        end
    end
    return true;
end

-- 导erlang代码
function Works.ExportErlCode()
    ToolLog("生成服务端表格代码...")
    local checker = LTC.CreateCheckSet();

    local funLines = mgr:CreateOutFile();
    local exportLines = mgr:CreateOutFile();
    local exportTypeLines = mgr:CreateOutFile();
    local headLines = mgr:CreateOutFile();

    for _, tb in ipairs(mgr:GetSheets(GROUP_NAME)) do
        ---@type Sheet.CSheet
        local failTb = checker.Add(tb:GetGroupCode(GROUP_NAME), tb);
        if failTb then
            ToolLog("%s: 表[%s]配置的服务端导出名[%s]与\n%s: 表[%s]重复", tb.fileName, tb.name, tb:GetGroupCode(GROUP_NAME), failTb.fileName, failTb.name);
            return false;
        end
        if not ExportTable(tb, funLines, exportLines, exportTypeLines, headLines) then
            return false;
        end
    end

    mgr:CloseOutFile(funLines, false);
    mgr:CloseOutFile(exportLines, false);
    mgr:CloseOutFile(exportTypeLines, false);
    mgr:CloseOutFile(headLines, false);

    return true;
end
