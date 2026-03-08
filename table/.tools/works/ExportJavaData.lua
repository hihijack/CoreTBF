local GROUP_NAME_J = "J";
local GROUP_NAME_JBOXED = "JBOXED"; -- 在获取一些类型的装箱声明时要用

---复用的文本拼接
local reuse = LTC.CreateStrBuilder();

local fIsEmpty = Sheet.CField.IsEmpty;
local fOut = Sheet.COutFile.Out;

--- 字段导出服务端Erl，判断表格是否为空格
---@param field Sheet.CField
---@param value string
---@param recIdx number
---@return boolean
local function ValueIsEmpty(field, value, recIdx)
    if value == nil then
        return true;
        --数组
    elseif value == "" then
        return field.isArray or field.type == Sheet.EFT_Custom or fIsEmpty(field, recIdx);
        --自定义格式
    elseif value == "{}" then
        return field.isArray or field._TupleList;
    else
        return fIsEmpty(field, recIdx)
    end
end

---@param tb Sheet.CSheet
---@param fields (Sheet.CField|LuaField)[]
---@param extFields LuaField[]
---@param collectors Sheet.CSheetCollector[]
---@param indices Sheet.CSheetIndex[]
local function ExportTableSrc(tb, fields, extFields, collectors, indices)
    ---@type (Sheet.CField|LuaField)[]
    local allFields = {}; -- 把 luaFields 和 extFields 拼一起

    local typeStrs = {};
    local parseFuns = {};
    local fieldDefValues = {};
    for _, f in ipairs(fields) do
        table.insert(allFields, f);
    end
    if extFields then
        for _, f in ipairs(extFields) do
            table.insert(allFields, f);
        end
    end

    ---@type (Sheet.CField|LuaField)[]
    local allEnumFields = {}; -- 把 luaFields 和 extFields 拼一起

    for _, f in ipairs(tb:GetExportRefEnumFields(GROUP_NAME_J)) do
        table.insert(allEnumFields, f);
    end
    local extEnumFields = tb:GetExtEnumFields(GROUP_NAME_J);
    if extEnumFields then
        for _, f in ipairs(extEnumFields) do
            table.insert(allEnumFields, f);
        end
    end

    for fIdx, field in ipairs(allFields) do
        -- 名字列和代码名的类不导出
        local typeStr = field:GetTypeStr(GROUP_NAME_J);
        if field.isArray then
            typeStr = typeStr .. "[]";
        end
        typeStrs[fIdx] = typeStr;
        parseFuns[fIdx] = field:GetValueParseFun(GROUP_NAME_J);
        fieldDefValues[fIdx] = field:GetDefaultValue(GROUP_NAME_J);
    end

    --- 创建文件
    local GroupCode = tb:GetGroupCode(GROUP_NAME_J);
    local ClassName = GroupCode:upperFirst() .. "Table";
    local file = mgr:CreateOutFile(PATH.DIR_JAVA_TABLE .. ClassName .. ".java");

    -- 有多列索引就要引入多Key的包
    local hasMultiKeyMap = (indices ~= nil and indices[1] ~= nil) or (collectors ~= nil and collectors[1] ~= nil)

    --- 写出文件头
    file:OutJavaHeader(tb);
    fOut(file, "package generate.tb;\r\n",
            "import java.util.HashMap;\r\n",
            "import java.util.Map;\r\n",
            hasMultiKeyMap and "import org.apache.commons.collections4.map.MultiKeyMap;\r\n" or "",
            "import lombok.Builder;\r\n",
            "@Builder\r\n",
            "public class ", ClassName, " implements Cloneable {\r\n",
            "// 字段的hash，确保重载的代码和数据的结构是一致的\r\n",
            "\tprivate static final long fieldHash = 65798L;\r\n"
    );

    fOut(file, "\t//=========================================================\r\n",
            "\t// 属性\r\n"
    );
    for fIdx, f in ipairs(allFields) do
        fOut(file, "\t/** ", f.name, " */\r\n");
        if not f.isArray and fieldDefValues[fIdx] ~= nil then
            fOut(file, "\t@Builder.Default\r\n",
                    "\tpublic ", typeStrs[fIdx], " ", f.code, " = ", fieldDefValues[fIdx], ";\r\n");
            -- 导出方法描述
            --- TODO:[输出函数体]
            if (f._Func) then
                fOut(file, "\t@Builder.Default\r\n",
                        "\tpublic ", "String", " ", "_", f.code, " = ", "\"\"", ";\r\n");
            end

        else
            fOut(file, "\tpublic ", typeStrs[fIdx], " ", f.code, ";\r\n");
        end
    end

    -- 克隆方法
    fOut(file, "\t/** 克隆方法 */\r\n",
            "\tpublic ", ClassName, " clone() {\r\n",
            "\t\ttry {\r\n",
            "\t\t\treturn (", ClassName, ") super.clone();\r\n",
            "\t\t} catch (CloneNotSupportedException e) {\r\n",
            "\t\t\tthrow new AssertionError();\r\n",
            "\t\t}\r\n",
            "\t}\r\n")

    -- 枚举
    do

        local pos = file:TickPos(); -- 记录下写之前的位置，如果没有实际生成枚举，则回退到这个位置
        fOut(file, "\t//=========================================================\r\n",
                "\t// 枚举区\r\n");

        local tickPos = file:TickPos(); -- 记录下这个位置，用于确定后续是否实际产生内容
        for _, field in ipairs(allEnumFields) do
            local lastName;
            for _, enum in ipairs(field.enums) do
                if enum.code ~= "" then
                    if field.name ~= lastName then
                        fOut(file, "\t/** ", field.name, " */\r\n");
                        lastName = field.name;
                    end
                    if enum.name ~= "" then
                        fOut(file, "\tpublic final static int ENM_", enum.code:upper(), " = ", enum.value, "; // ", enum.name, "\r\n");
                    else
                        fOut(file, "\tpublic final static int ENM_", enum.code:upper(), " = ", enum.value, ";\r\n");
                    end
                end
            end
        end

        if file:TickPos() == tickPos then -- 没有实际产生数据，这里把头信息回退掉
            file:BackTo(pos)
        end
    end

    if tb.codeNameField ~= nil and tb.codeNameField:HasGroup(GROUP_NAME_J) and #tb.codeNameField._CodeName.list > 0 then
        fOut(file, "\t//=========================================================\r\n",
                "\t// CodeName区\r\n");

        local hasName = tb.nameField ~= nil;
        for _, obj in ipairs(tb.codeNameField._CodeName.list) do
            local code = obj.code:upper();
            if hasName then
                fOut(file, "\tpublic final static long CODE_", code, " = ", obj.id, "L; // ", obj.name,"\r\n");
            else
                fOut(file, "\tpublic final static long CODE_", code, " = ", obj.id, "L;\r\n");
            end
        end
    end

    local posStart = file:TickPos();
    fOut(file, "\t//=========================================================\r\n",
            "\t// 表数据结构区\r\n");
    local dataStart = file:TickPos();
    -- 这里需要找出所有被导出列引用的自定义列，通知他们生成JAVA类
    for _, field in ipairs(tb:GetExportRefCustomFields(GROUP_NAME_J)) do
        field:RunCustomAction("OutJavaClass", file);
    end
    -- 如果没有产生数据，回退到posStart
    if dataStart == file:TickPos() then
        file:BackTo(posStart);
    end

    if collectors ~= nil and collectors[1] ~= nil then
        fOut(file, "\t//=========================================================\r\n",
                "\t// 聚合区\r\n"
        );
        for collectorIdx, collector in ipairs(collectors) do
            local fieldCodes = {};
            local fieldTypeStrs = {};
            reuse.Reset();
            for idx, field in ipairs(collector.fields) do
                fieldCodes[idx] = field.code:upperFirst();
                fieldTypeStrs[idx] = field:GetTypeStr(GROUP_NAME_J);
                reuse.Push(fieldTypeStrs[idx], " ", fieldCodes[idx], ",");
            end
            reuse.PopEq(",");
            local param = reuse.Str();

            fOut(file, "\tprotected static MultiKeyMap<Long, long[]> _cidx", collectorIdx, "", ";\r\n",
                    "\tpublic static long[] getIdListBy", fieldCodes, "And","(", param, ") { return _cidx", collectorIdx, "", ".get(", fieldCodes, ",", "); }\r\n"
            );
        end
    end

    if indices ~= nil and indices[1] ~= nil then
        fOut(file, "\t//=========================================================\r\n",
            "\t// 聚合区\r\n"
        );
        for indexIdx, index in ipairs(indices) do
            local fieldCodes = {};
            local fieldTypeStrs = {};
            reuse.Reset();
            for idx, field in ipairs(index.fields) do
                fieldCodes[idx] = field.code:upperFirst();
                fieldTypeStrs[idx] = field:GetTypeStr(GROUP_NAME_J);
                reuse.Push(fieldTypeStrs[idx], " ", fieldCodes[idx], ",");
            end
            reuse.PopEq(",");
            local param = reuse.Str();

            fOut(file, "\tprotected static MultiKeyMap<Long, Long> _idx", indexIdx, "", ";\r\n",
                "\tpublic static long getIdBy", fieldCodes, "And","(", param, ") { return _idx", indexIdx, "", ".get(", fieldCodes, ",", "); }\r\n"
            );
        end
    end

    fOut(file, "\t//=========================================================\r\n",
            "\t// 静态数据区\r\n",
            "\tprotected static HashMap<Long, ", ClassName, "> _hashMap;\r\n",
            "\tpublic static ", ClassName, " get(long ", tb.idField.code, ") { return _hashMap.get(", tb.idField.code, "); }\r\n"
    );
    if tb:HasGroup("IDList") then
        fOut(file, "\tprotected static long[] _idList;\r\n",
                "\tpublic static long[] getIdList() { return _idList; }\r\n"
        );
    end
    if tb:HasGroup("MaxID") then
        fOut(file, "\tprotected static long _maxId;\r\n",
                "\tpublic static long getMaxId() { return _maxId; }\r\n"
        );
    end
    fOut(file, "}\r\n");

    return mgr:CloseOutFile(file);
end

---收集表格函数集合
---@param fields (Sheet.CField|LuaField)[]
---@param file Sheet.COutFile
local function WriteFunctionFields(fields, file)
    if fields == nil then return; end

    for _, field in ipairs(fields) do
        local funIdxInSheet = field:GetFuncIdxInSheet();
        local funcList = field:GetFuncParsedBodyList(GROUP_NAME_J);
        if funcList then
            local typeName = "I" .. field.code:upperFirst();
            fOut(file, "public static ", typeName,"[] f", funIdxInSheet, "= {\r\n",
                    "\tnull,\r\n",
                    "\t", funcList, ",\r\n\t", "\r\n", -- funcList是数组，它下一个字符串是分隔符 用法
                    "};\r\n");
        end
        -- TODO:[输出函数体]
        local bodyList = field:GetFuncBodyList();
        if bodyList then
            fOut(file, "public static String[] sf", funIdxInSheet, "= {\r\n",
                    "\tnull,\r\n",
                    "\t\"", bodyList, "\",\r\n\t\"", "\"\r\n", -- funcList是数组，它下一个字符串是分隔符 用法
                    "};\r\n");
        end
    end
end

---@param tb Sheet.CSheet
---@param fields Sheet.CField[]
---@param extFields LuaField[]
---@param collectors Sheet.CSheetCollector[]
---@param indices Sheet.CSheetIndex[]
local function ExportTableData(tb, fields, extFields, collectors, indices)
    --TODO: 对于【常量过多】的处理方案，可以考虑分文件，但目前没有找到比较合适的划分指标（文件大小？统计所有字符串数量?）

    --TODO:这里是每个数据函数生成120行数据，但实际使用 file:TickPos 来查询已写长度，能更好的控制每个函数的长度
    local DATA_PART_LEN = 120; -- 为了避免数据函数过大，每120条记录生成一个独立的函数

    local typeStrs = {};
    local parseFuns = {};
    local fieldDefValues = {};
    for fIdx, field in ipairs(fields) do
        -- 名字列和代码名的类不导出
        local typeStr = field:GetTypeStr(GROUP_NAME_J);
        if field.isArray then
            typeStr = typeStr .. "[]";
        end
        typeStrs[fIdx] = typeStr;
        parseFuns[fIdx] = field:GetValueParseFun(GROUP_NAME_J);
        fieldDefValues[fIdx] = field:GetDefaultValue(GROUP_NAME_J);
    end

    --- 创建文件
    local GroupCode = tb:GetGroupCode(GROUP_NAME_J);
    local ClassName = GroupCode:upperFirst() .. "Table";


    local file = mgr:CreateOutFile(PATH.DIR_JAVA_TABLE .. ClassName .. "Data.java");

    -- 有多列索引就要引入多Key的包
    local hasMultiKeyMap = (indices ~= nil and indices[1] ~= nil) or (collectors ~= nil and collectors[1] ~= nil)

    --- 写出文件头
    file:OutJavaHeader(tb);
    fOut(file, "package generate.tb;\r\n",
            "import java.util.HashMap;\r\n",
            "import java.util.Map;\r\n",
            hasMultiKeyMap and "import org.apache.commons.collections4.map.MultiKeyMap;\r\n" or ""
    );

    -- 遍历本表中被JAVA导表列引用的所有函数列
    for _,field in ipairs(tb:GetExportRefFuncFields(GROUP_NAME_J)) do
        fOut(file, "import generate.tb.", ClassName, ".I", field.code:upperFirst(), ";\r\n");
    end

    fOut(file, "class ", ClassName, "Data {\r\n",
            "// 字段的hash，确保重载的代码和数据的结构是一致的\r\n",
            "private static final long fieldHash = 65798L;\r\n", -- TODO:算表定义头的hash
            "public static boolean loadData(long hash) {\r\n",
            "\tif (hash != fieldHash) { return false; }\r\n"
    );

    local idList = tb:GetIdList();
    local recCount = tb.recCount;
    fOut(file, "\t", ClassName, "._hashMap = new HashMap<>();\r\n");
    for recIdx = 1, recCount, DATA_PART_LEN do
        fOut(file, "\t_data",recIdx,"();\r\n");
    end

    if tb:HasGroup("IDList") then
        fOut(file, "\t_idList();\r\n");
    end

    if tb:HasGroup("MaxID") then
        fOut(file, "\t", ClassName, "._maxId = ", tb:GetMaxId(), ";\r\n");
    end

    if collectors ~= nil and collectors[1] ~= nil then
        fOut(file, "\t//=========================================================\r\n",
                "\t// 聚合区\r\n"
        );
        for collectorIdx, _ in ipairs(collectors) do
            fOut(file, "\t", ClassName, "._cidx", collectorIdx, " = new MultiKeyMap<>();\r\n",
                    "\t_cidx", collectorIdx, "();\r\n");
        end
    end

    if indices ~= nil and indices[1] ~= nil then
        fOut(file, "\t//=========================================================\r\n",
            "\t// 索引区\r\n"
        );
        for indexIdx, _ in ipairs(indices) do
            fOut(file, "\t", ClassName, "._idx", indexIdx, " = new MultiKeyMap<>();\r\n",
                "\t_idx", indexIdx, "();\r\n");
        end
    end

    fOut(file, "\treturn true;\r\n",
            "}\r\n"
    );

    -- 生成接口函数静态定义
    WriteFunctionFields(tb:GetExportRefFuncFields(GROUP_NAME_J), file);
    WriteFunctionFields(tb:GetExtExportRefFuncFields(GROUP_NAME_J), file);

    -- 一个个数据函数
    for recIdxStart = 1, recCount, DATA_PART_LEN do
        fOut(file, "private static void _data", recIdxStart, "() {\r\n",
                "\tvar map = ", ClassName, "._hashMap;\r\n");
        local recIdxEnd = math.min(recCount, recIdxStart + DATA_PART_LEN)
        for recIdx = recIdxStart, recIdxEnd do
            fOut(file, "\tmap.put(", idList[recIdx], "L, ", ClassName, ".builder()");
            for fIdx, field in ipairs(fields) do
                local v = parseFuns[fIdx](recIdx, true);
                if not ValueIsEmpty(field, v, recIdx) then
                    if field.isArray then
                        fOut(file, ".", field.code, "(", v, ")");
                    elseif fieldDefValues[fIdx] ~= v then
                        fOut(file, ".", field.code, "(", v, ")");
                        -- TODO:[输出函数体]
                        if(field._Func) then
                            fOut(file, "._", field.code, "(s", v, ")");
                        end
                    end
                end
            end
            for _, luaField in ipairs(tb:GetRecExtFields(recIdx)) do
                if luaField:HasGroup(GROUP_NAME_J) then
                    local v = luaField:GetParsedValue(recIdx, GROUP_NAME_J, true);
                    if luaField.isArray then
                        fOut(file, ".", luaField.code, "(", v, ")");
                    elseif luaField:GetDefaultValue(GROUP_NAME_J) ~= v then
                        fOut(file, ".", luaField.code, "(", v, ")");
                        -- TODO:[输出函数体]
                        if(luaField._Func) then
                            fOut(file, "._", luaField.code, "(s", v, ")");
                        end
                    end
                end
            end
            fOut(file, ".build());\r\n");
        end
        fOut(file, "}\r\n");
    end

    -- idlist 函数
    if tb:HasGroup("IDList") then
        fOut(file, "private static void _idList() {\r\n");
        if idList[1] ~= nil then
            fOut(file, "\t", ClassName, "._idList = new long[]{", idList, "L,", "L};\r\n");
        else
            fOut(file, "\t", ClassName, "._idList = new long[]{ };\r\n");
        end
        fOut(file, "}\r\n");
    end

    if collectors ~= nil and collectors[1] ~= nil then
        fOut(file, "//=========================================================\r\n",
                "// 聚合区\r\n"
        );
        for collectorIdx, collector in ipairs(collectors) do
            local fields = collector.fields;
            local values = {};

            local subIdx = 1;
            fOut(file, "private static void _cidx", collectorIdx, "_", subIdx, "() {\r\n",
                    "\tvar idx = ",ClassName, "._cidx", collectorIdx, ";\r\n")

            local idCount = 0;
            for _, data in ipairs(collector.list) do
                mgr:GetValue(data.recIdx, fields, values);

                fOut(file, "\tidx.put(", values, "L, ", "L, new long[] { ", data.ids, "L,", "L });\r\n");
                idCount = idCount + #data.ids;
                if idCount > 1000 then
                    subIdx = subIdx + 1;
                    fOut(file, "}\r\n",
                            "private static void _cidx", collectorIdx, "_", subIdx, "() {\r\n",
                            "\tvar idx = ",ClassName, "._cidx", collectorIdx, ";\r\n");
                    idCount = 0;
                end
            end
            fOut(file, "}\r\n");

            fOut(file, "private static void _cidx", collectorIdx, "() {\r\n");
            for i = 1, subIdx do
                fOut(file, "\t_cidx", collectorIdx, "_", i, "();\r\n");
            end
            fOut(file, "}\r\n");
        end
    end

    if indices ~= nil and indices[1] ~= nil then
        fOut(file, "//=========================================================\r\n",
            "// 索引区\r\n"
        );
        local idList = tb:GetIdList();
        for indexIdx, index in ipairs(indices) do
            local fields = index.fields;
            local values = {};

            local subIdx = 1;
            fOut(file, "private static void _cidx", indexIdx, "_", subIdx, "() {\r\n",
                "\tvar idx = ",ClassName, "._cidx", indexIdx, ";\r\n")

            local idCount = 0;
            for recIdx = 1, tb.recCount do
                mgr:GetValue(data.recIdx, fields, values);
                fOut(file, "\tidx.put(", values, "L, ", "L, ", idList[recIdx], "L,", "L });\r\n");
                idCount = idCount + 1;
                if idCount > 800 then
                    subIdx = subIdx + 1;
                    fOut(file, "}\r\n",
                        "private static void _cidx", indexIdx, "_", subIdx, "() {\r\n",
                        "\tvar idx = ",ClassName, "._cidx", indexIdx, ";\r\n");
                    idCount = 0;
                end
            end
            for _, data in ipairs(index.list) do
                mgr:GetValue(data.recIdx, fields, values);

                fOut(file, "\tidx.put(", values, "L, ", "L, ", data.ids, "L,", "L });\r\n");
                idCount = idCount + #data.ids;
                if idCount > 1000 then
                    subIdx = subIdx + 1;
                    fOut(file, "}\r\n",
                        "private static void _cidx", indexIdx, "_", subIdx, "() {\r\n",
                        "\tvar idx = ",ClassName, "._cidx", indexIdx, ";\r\n");
                    idCount = 0;
                end
            end
            fOut(file, "}\r\n");

            fOut(file, "private static void _cidx", indexIdx, "() {\r\n");
            for i = 1, subIdx do
                fOut(file, "\t_cidx", indexIdx, "_", i, "();\r\n");
            end
            fOut(file, "}\r\n");
        end
    end
    fOut(file, "}\r\n");

    return mgr:CloseOutFile(file);
end

---@param tb Sheet.CSheet
local function ExportTable(tb)
    ---@type Sheet.CField[]
    local fields = tb:GetExportFields(GROUP_NAME_J)
    ---@type Sheet.CSheetCollector[]
    local collectors = tb:GetCollectors(GROUP_NAME_J);
    ---@type Sheet.CSheetIndex[]
    local indices = tb:GetIndices(GROUP_NAME_J);
    ---@type LuaField[]
    local extFields = tb:GetExtFields(GROUP_NAME_J);

    return ExportTableSrc(tb, fields, extFields, collectors, indices)
            and ExportTableData(tb, fields, extFields, collectors, indices);

end

-- 导出管理器类
local function ExportJavaMgr()
    local file = mgr:CreateOutFile(PATH.DIR_JAVA_TABLE .. "TableMgr.java");

    --- 写出文件头
    file:OutJavaHeader();
    fOut(file, "package generate.tb;\r\n",
            "public class TableMgr {\r\n",
            "\tpublic static boolean reload() {\r\n"
    );

    for _, tb in ipairs(mgr:GetSheets(GROUP_NAME_J)) do
        local groupCode = tb:GetGroupCode(GROUP_NAME_J);
        fOut(file, "\t\tif (!", groupCode:upperFirst(), "TableData.loadData(65798L)) return false;\r\n");
    end
    fOut(file, "\t\treturn true;\r\n",
            "\t}\r\n",
            "}\r\n");
    return mgr:CloseOutFile(file);
end

function Works.ExportJavaData()
    ToolLog("生成服务端表格代码...")

    for _, tb in ipairs(mgr:GetSheets(GROUP_NAME_J)) do
        if not ExportTable(tb) then
            return false;
        end
    end

    return ExportJavaMgr();
end
