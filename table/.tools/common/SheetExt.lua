---
--- Sheet库API
--- 本文件不用于执行，只用于 IDE 提醒使用
---@author shanggjm

-----------------------------------------------------------
--- 管理器及读表封装函数
---@type Sheet.CSheetMgr
mgr = Sheet.GetSheetMgr();
--将是和否也加为布尔值的有效输入值
mgr:SetBoolStr("是", true);
mgr:SetBoolStr("否", false);

--------------------------------------------------------
--- CSheet 字段的通用读取函数

local table_concat = table.concat;
local math_floor = math.floor;
local string_gsub = string.gsub;
-- 记录根据 ValueType 来读取导出的内容，下标见 Sheet.EFVT_ 系列的定义
local VTParseFunctions = {
    [""] = {
        nil,-- 整数直接读
        function(numV) 
            return math_floor((numV + 0.00000001) * 1000) / 1000; 
        end,-- 小数保留3位小数
        function(strV) 
            if not Works.ExportPbFlag then
                return '"' .. string_gsub(strV,'\n', '\\n') .. '"'; 
            else
                return string_gsub(strV,'\n', '\\n'); 
            end
        end,-- 字符串加上双引号并处理转义
        function(bV) 
            if Works.ExportPbFlag then
                return bV;    -- C#: 布尔值处理后返回 true 或 false
            else
                return bV and 'true' or 'false';    -- lua: 布尔值处理后返回 true 或 false —— 字符串
            end
        end,
        function(luaValue) tostring(luaValue) end,-- Lua数据类型，默认tostring，理论上这个应该是由自定义类型的Exporter生成
    },
    ["J"] = {
        function(v) return v .. "L"; end,-- 整数直接读
        function(numV)
            local str = tostring(math_floor(numV * 1000) / 1000);
            if string.find(str, "%.") == nil then
                return str..".0";
            end
            return str;
        end,-- 小数保留3位小数
        function(strV) return '"' .. string_gsub(strV,'\n', '\\n') .. '"'; end,-- 字符串加上双引号并处理转义
        function(bV) return bV and 'true' or 'false'; end,-- 布尔值处理后返回 true 或 false
    },
    ["CS"] = {	---TODO 实际还没用上
        function(v) return v; end,-- 整数直接读
        function(numV)  
            local str = tostring(math_floor(numV * 1000) / 1000);
            if string.find(str, "%.") == nil then
                return str..".0";
            end
            ---强行在此处将其强转成FFloat
            return "(FFloat)"..str;
        end,-- 小数保留3位小数
        function(strV) return '"' .. string_gsub(strV,'\n', '\\n') .. '"'; end,-- 字符串加上双引号并处理转义
        function(bV) return bV and 'true' or 'false'; end,-- 布尔值处理后返回 true 或 false
    },
};

local ArrayParser = {
    C = function(list) 
        if not Works.ExportPbFlag then
            return "{" .. table_concat(list, ", ") .."}" 
        else
            ---导出给cs
            return list
        end
    end,
    E = function(list) return "[" .. table_concat(list, ", ") .."]" end,
    H = function(list) return table_concat(list) end,
    J = function(list, typeStr) return "new ".. typeStr .. "[] { " .. table_concat(list, ", ") .." }" end,
};

function Sheet.CSheet:InitFieldParser()
    for _, field in ipairs(self.fields) do
        field.__parseFunctions = {};
    end
    return true;
end

--- 获取该列指定记录的格子地址，所在表页名，所在文件名（如果是分表中没有该列，则地址值是 nopos）
--- @overload fun(recIdx:number):string,string,string
--- @param recIdx number
--- @return string,string,string
function Sheet.CField:GetCellAddr(recIdx, subIdx)
    return self.sheet:GetCellAddr(recIdx, self.code, subIdx);
end

--- 读取指定记录中某列的值，并进行结果的格式化
---@overload fun(recIdx:number, groupName:string):string | string[]
---@param recIdx number @记录索引
---@param groupName string @分组名
---@param parseArray boolean @将数组值进行格式化成文本
---@return string | string[] @是否数组，如果是数组则返回字符串列表
function Sheet.CField:GetParsedValue(recIdx, groupName, parseArray)
    local parseFun = self.__parseFunctions[groupName] or self:GetValueParseFun(groupName);
    return parseFun(recIdx, parseArray);
end

--- 读取指定记录中某列的值，并进行结果的格式化
---注意，这个接口同样服务于 LuaField!!!!
---@param groupName string @分组名
---@return string | string[] @是否数组，如果是数组则返回字符串列表
function Sheet.CField:GetValueParseFun(groupName)
    local parseFun = self.__parseFunctions[groupName];
    if parseFun then
        return parseFun;
    end

    local fun; -- 解析一个格子的数据的函数
    local field = self; ---引入Lua机制后，这个接口也服务于 LuaFunc
    local fieldGetValue = self.GetValue;

    if self.customTypeName ~= nil then
        -- 自定义列处理: 检查 CustomType 是否有针对该类型的定义，并且有针对该Group的导出函数
        -- 有定义直接用定义的函数
        fun = GetCustomTypeExportFunc(self.customTypeName, groupName);
    end

    if fun == nil then  -- 不是自定义类型，不是关联，就是普通的类型
        local vtFuns = VTParseFunctions[groupName] or VTParseFunctions[""];
        fun = vtFuns[self.valueType];
    end

    if fun == nil then
        if self.isArray then
            local arrayParser = ArrayParser[groupName];
            parseFun = function(recIdx, parseArray, userData)
                local value = fieldGetValue(field, recIdx);
                return parseArray and arrayParser(value) or value;
            end
        else
            parseFun = function(recIdx)
                return fieldGetValue(field, recIdx);
            end
        end
    elseif self.isArray then
        local arrayParser = ArrayParser[groupName];
        if (groupName == "J") or (groupName == "CS") then
            -- java数组是 new 类型[]
            local typeStr = self:GetTypeStr(groupName);
            parseFun = function(recIdx, parseArray, userData)
                local value = fieldGetValue(field, recIdx);
                for subIdx = 1, #value do
                    value[subIdx] = fun(value[subIdx], recIdx, field, subIdx, userData);
                end
                return parseArray and arrayParser(value, typeStr) or value;
            end
        else
            parseFun = function(recIdx, parseArray, userData)
                local value = fieldGetValue(field, recIdx);
                for subIdx = 1, #value do
                    value[subIdx] = fun(value[subIdx], recIdx, field, subIdx, userData);
                end
                return parseArray and arrayParser(value) or value;
            end
        end
    else
        parseFun = function(recIdx, parseArray, userData)
            local value = fieldGetValue(field, recIdx);
            -- if value == nil then
            --     print("key: ", field.type, field.type, field.customTypeName, field.valueType, recIdx)
            -- end
            return fun(value, recIdx, field, 1, userData);
        end
    end
    self.__parseFunctions[groupName] = parseFun;
    return parseFun;
end

---数据类型转类型文本
local VALUE_TYPE_2_TYPE_STR = {
    C = {
        "number",
        "number",
        "string",
        "boolean",
        "any"
    };
    J = {
        "long",
        "double",
        "String",
        "boolean",
        "Object"
    };
    JBOXED = {
        "Long",
        "Double",
        "String",
        "Boolean",
        "Object"
    };
    PB = {
        "int32",
        "float",
        "string",
        "bool"
    };
};

---数据类型转类型文本
local VALUE_TYPE_2_DEFAULT_VALUE = {
    C = {
        "0",
        "0",
        "\"\"",
        "false",
        "nil"
    };
    J = {
        "0L",
        "0.0",
        "\"\"",
        "false",
        "null"
    };
};

---@param groupName string @表组名
---@return string
function Sheet.CField:GetTypeStr(groupName)
    if self.__typeStr ~= nil and self.__typeStr[groupName] ~= nil then
        return self.__typeStr[groupName];
    end

    if self.__typeStr == nil then
        self.__typeStr = {};
    end
    -- 自定义类型从各类型的 TypeStr 进行获取，如果没有再使用默认的进行处理
    if self.customTypeName ~= nil then
        local typeStrMap = CustomType[self.customTypeName].TypeStr;
        local typeStr = typeStrMap and typeStrMap[groupName];
        if type(typeStr) == "function" then
            typeStr = typeStr(self);
        end
        if typeStr ~= nil then
            self.__typeStr[groupName] = typeStr;
            return typeStr;
        end
    end

    local strMap = VALUE_TYPE_2_TYPE_STR[groupName];
    local ret = strMap ~= nil and strMap[self.valueType] or "any";
    self.__typeStr[groupName] = ret;
    return ret;
end

---@param groupName string @表组名
---@return string
function Sheet.CField:GetDefaultValue(groupName)
    if self.__defaultValue ~= nil and self.__defaultValue[groupName] ~= nil then
        return self.__defaultValue[groupName];
    end

    if self.__defaultValue == nil then
        self.__defaultValue = {};
    end
    if self.customTypeName ~= nil then
        local defaultValueMap = CustomType[self.customTypeName].DefaultValue;
        local defaultValue = defaultValueMap and defaultValueMap[groupName];
        if type(defaultValue) == "function" then
            defaultValue = defaultValue(self);
        end
        if defaultValue ~= nil then
            self.__defaultValue[groupName] = defaultValue;
            return defaultValue;
        end
    end

    local strMap = VALUE_TYPE_2_DEFAULT_VALUE[groupName];
    local ret = strMap ~= nil and strMap[self.valueType] or "any";
    self.__defaultValue[groupName] = ret;
    return ret;
end

---自定义类型允许定制一系列的 Action 用于执行
---每个自定义类型
---@return *
function Sheet.CField:RunCustomAction(actionName, ...)
    if self.customTypeName == nil then
        return nil;
    end

    local actionMap = CustomType[self.customTypeName].Action;
    local actionFunc = actionMap and actionMap[actionName];
    if actionFunc == nil then
        return nil;
    end

    return actionFunc(self, ...);
end

---递归标记被导出列所引用的列
---@param field Sheet.CField
local function tickFieldRef(field, groupName)
    if field.__exportRef == nil then
        ---标记指定列是否在导表组中被引用
        ---@type table<string, boolean>
        field.__exportRef = {};
    end
    if field.__exportRef[groupName] == nil then
        field.__exportRef[groupName] = true;
        if field.__exportRefFields then
            for _, f in ipairs(field.__exportRefFields) do
                tickFieldRef(f, groupName);
            end
        end
    end
end

---标记表里被导出列引用的列标记
---@param sheet Sheet.CSheet
---@param groupName string 分组名
---@return Sheet.CField[]
local function tickFieldRefBySheet(sheet, groupName)
    local tickRef = sheet.__tickRef;
    if tickRef == nil then
        tickRef = {};
        ---标记该表是否记算过指定组的标记关系
        ---@type table<string, boolean>
        sheet.__tickRef = tickRef;
    end
    if tickRef[groupName] ~= nil then
        return;
    end
    tickRef[groupName] = true;
    for _, field in ipairs(sheet.fields) do
        if field:HasGroup(groupName) then
            tickFieldRef(field, groupName)
        end
    end
end

---追加关联导出列
---如果自定义列导表出，使用了其他列的数据用于导出
---需要通过这个接口建立关联
function Sheet.CField:AddExportRef(field)
    local selfField = self;
    if selfField.__exportRefFields == nil then
        ---记录指定列，引用了哪些其他列，方便后面计算导出引用列时使用
        ---@type Sheet.CField[]
        selfField.__exportRefFields = { field };
    else
        table.insert(selfField.__exportRefFields, field);
    end
end

---检查列是否被导出列引用
---对于一些列，虽然没有标记导出，但由于自定义类型里会引用其他列
---生成一些额外信息如枚举时，会需要这些没有被导出，但有被导出列引用的列
function Sheet.CField:HasExportRef(groupName)
    if self.sheet.__tickRef == nil or self.sheet.__tickRef[groupName] == nil then
        tickFieldRefBySheet(self.sheet, groupName);
    end
    return self.__exportRef and self.__exportRef[groupName] ~= nil;
end

---获取指定表中需要导出数据的列
---@param groupName string 分组名
---@return Sheet.CField[]
function Sheet.CSheet:GetExportFields(groupName, exportNames)
    if groupName == nil then
        return self.fields;
    end
    ---@type Sheet.CField[]
    local fields = {};
    for _, field in ipairs(self.fields) do
        local ret = field:HasGroup(groupName)
        if field.isName then
            ret = ret and exportNames
        else
            ret = ret and (not (field.isCodeName or field._Ext))
        end
        if ret then
            fields[#fields + 1] = field;
        end
    end
    return fields;
end

---获取指定表中所有被导出列引用的枚举列（包括导出列本身）
---@param groupName string 分组名
---@return Sheet.CField[]
function Sheet.CSheet:GetExportRefEnumFields(groupName)
    ---@type Sheet.CField[]
    local fields = {};
    for _, field in ipairs(self.fields) do
        if field.enums ~= nil and field:HasExportRef(groupName) then
            table.insert(fields, field);
        end
    end
    return fields;
end

---获取指定表中所有被导出列引用的自定义列（包括导出列本身）
---@param groupName string 分组名
---@return Sheet.CField[]
function Sheet.CSheet:GetExportRefCustomFields(groupName)
    ---@type Sheet.CField[]
    local fields = {};
    for _, field in ipairs(self.fields) do
        if field.customTypeName ~= nil and field:HasExportRef(groupName) then
            table.insert(fields, field);
        end
    end
    return fields;
end

---@return Sheet.CSheetCollector[] | nil
function Sheet.CSheet:GetCollectors(groupName)
    if self.collectors == nil then
        return;
    end
    ---@type Sheet.CSheetCollector[]
    local collectors = {};
    -- 收集导出给客户端的聚合器
    for _, collector in ipairs(self.collectors) do
        if collector:HasGroup(groupName) then
            collectors[#collectors +1] = collector;
        end
    end
    return collectors[1] ~= nil and collectors or nil;
end

---@return Sheet.CSheetIndex[] | nil
function Sheet.CSheet:GetIndices(groupName)
    if self.indices == nil then
        return;
    end
    ---@type Sheet.CSheetIndex[]
    local indices = {};
    -- 收集导出给客户端的聚合器
    for _, index in ipairs(self.indices) do
        if index:HasGroup(groupName) then
            indices[#indices +1] = index;
        end
    end
    return indices[1] and indices or nil;
end

---取表中的ID列表
---@return number[]
function Sheet.CSheet:GetIdList()
    if self.__idList ~= nil then
        return self.__idList;
    end
    self.__idList, self.__maxId = self:_GetIDListAndMaxId();
    return self.__idList;
end

---取表中的最大ID
---@return number
function Sheet.CSheet:GetMaxId()
    if self.__maxId == nil then
        self:GetIdList();
    end
    return self.__maxId;
end

---取表中记录ID对应的名字
---@overload fun(name:string):nil|number
---@param recID number @记录ID
---@return nil | string
function Sheet.CSheet:GetNameById(recID)
    if self.nameField then
        return self:GetRecName(self:GetRecIdx(recID));
    end
    return;
end

---取表中记录名对应的ID
---如果只是导表脚本中取值用于检查，而不是做为其他列的依赖，请只使用1参的调用
---@overload fun(name:string):nil|number
---@param name string @名字
---@param fromField Sheet.CField | LuaField @哪个表引用了这个名字，自定义类型为了建议好引用关系，必须传入这两个参数
---@param fromRecIdx number @该表中哪条记录引用了这个名字
---@param fromSubIdx number @该列若是数组，哪个下标引用了这个对象
---@return nil | number
function Sheet.CSheet:GetIdByName(name, fromField, fromRecIdx, fromSubIdx)
    if fromField and fromField.isLuaField then
        fromSubIdx = fromField:GetSubIdxInField(fromRecIdx);
        fromField = fromField.field;
    end
    if self.__name2id == nil then
        if self.nameField == nil then
            return nil;
        end
        self.__name2id = self:_GetName2Id();
    end
    local id =  self.__name2id[name];
    if id ~= nil and REF_MGR ~= nil and fromField ~= nil and fromRecIdx ~= nil then
        REF_MGR.AddLink(self, id, fromField, fromField.sheet:GetRecID(fromRecIdx), fromSubIdx);
    end
    return id;
end

---去表中ID到记录名的映射表
---@return nil | table<number, string>
function Sheet.CSheet:GetId2Name()
    if self.__id2name == nil then
        if self.nameField == nil then
            return nil;
        end
        self.__id2name = {};
        for recIdx = 1, self.recCount do
            self.__id2name[self:GetRecID(recIdx)] = self:GetRecName(recIdx)
        end
    end
    return self.__id2name;
end

---@param recIdx number @记录索引
---@param fields Sheet.CField[] @要取值的数组
---@param values any[]|nil  @用来放值的数组，不传的话临时创建一个，外部传入的话可以少一点GC
---@return any[] @与fields等长的数组
function Sheet.CSheetMgr:GetValue(recIdx, fields, values)
    local v = values ~= nil and values or {};
    for i = 1, #fields do
        local field = fields[i];
        if field ~= nil then
            v[i] = field:GetValue(recIdx);
        else
            v[i] = nil;
        end
    end
    return v;
end

---@param recIdx number @记录索引
---@param fields Sheet.CField[] @要取值的数组
---@param groupName string @组名
---@param values any[]|nil  @用来放值的数组，不传的话临时创建一个，外部传入的话可以少一点GC
---@return any[] @与fields等长的数组
function Sheet.CSheetMgr:GetParsedValue(recIdx, fields, groupName, values)
    local v = values ~= nil and values or {};
    for i, field in ipairs(fields) do
        v[i] = field:GetParsedValue(recIdx, groupName);
    end
    return v;
end

---@overload fun():void
---@param tbOrList Sheet.CSheet|Sheet.CSheet[] @导出来源
function Sheet.COutFile:OutLuaHeader(tbOrList)
    self:Out("-- file generator by Sheet tool\r\n");
    self:OutLuaSource(tbOrList);
end
---@param tbOrList Sheet.CSheet|Sheet.CSheet[] @导出来源
function Sheet.COutFile:OutLuaSource(tbOrList)
    self:OutFileSource(tbOrList, "--")
end
---@overload fun():void
---@param tbOrList Sheet.CSheet|Sheet.CSheet[] @导出来源
function Sheet.COutFile:OutErlHeader(tbOrList)
    self:Out("%% file generator by Sheet tool\r\n");
    self:OutErlSource(tbOrList);
end
---@param tbOrList Sheet.CSheet|Sheet.CSheet[]@导出来源
function Sheet.COutFile:OutErlSource(tbOrList)
    self:OutFileSource(tbOrList, "%%")
end
---@overload fun():void
---@param tbOrList Sheet.CSheet|Sheet.CSheet[] @导出来源
function Sheet.COutFile:OutJavaHeader(tbOrList)
    self:Out("// file generator by Sheet tool\r\n");
    self:OutJavaSource(tbOrList);
end
---@param tbOrList Sheet.CSheet|Sheet.CSheet[] @导出来源
function Sheet.COutFile:OutJavaSource(tbOrList)
    self:OutFileSource(tbOrList, "//")
end
---@param tbOrList Sheet.CSheet|Sheet.CSheet[]@导出来源
---@param commentSign string @注释的符号
function Sheet.COutFile:OutFileSource(tbOrList, commentSign)
    if (tbOrList == nil) then return; end;
    if (tbOrList.fileNames ~= nil) then tbOrList = {tbOrList}; end
    for _, tb in ipairs(tbOrList) do
        for _, fileName in ipairs(tb.fileNames) do
            self:Out(commentSign," export from： table\\", fileName:sub(4,-1):gsub("/","\\"), " [", tb.filePages[fileName], "][","]\r\n");
        end
    end
end

local oldCreateOutFile = Sheet.CSheetMgr.CreateOutFile;
local oldCloseOutFile = Sheet.CSheetMgr.CloseOutFile;

function Sheet.CSheetMgr:CreateOutFile(file)
    local f = oldCreateOutFile(self, file);
    if f ~= nil then
        f._file = file;
    end
    return f;
end

function Sheet.CSheetMgr:CloseOutFile(f, save)
    if save == nil then save = true end

    if (oldCloseOutFile(self, f, save)) then
        if save and f._file then
            FileTick.RemoveFile(f._file);
        end
        return true;
    end
    ToolLog("写出失败：[%s], %s", f._file, debug.traceback());
    return false;
end
