--- proto结构脚出脚本
local GROUP_NAME = "CS";

---字段类型转proto类型
local protoValueTypeTransfer = {    
    [Sheet.EFVT_Int] = "int32";
    [Sheet.EFVT_Float] = "float";
    [Sheet.EFVT_String] = "string";
    [Sheet.EFVT_Bool] = "bool";
    -- [Sheet.EFVT_LuaData] = "";,
}

local protoTypeTransfer = {    
    [Sheet.EFT_RelID] = "int32",
    [Sheet.EFT_Int] = "int32",
    [Sheet.EFT_Hex] = "int32",
    [Sheet.EFT_Float] = "float",
    [Sheet.EFT_String] = "string",
    [Sheet.EFT_Enum] = "error", -- 未兼容
    [Sheet.EFT_EnumBit] = "error", -- 未兼容
    [Sheet.EFT_Bool] = "bool",
    [Sheet.EFT_Custom] = "error", -- 未兼容
    [Sheet.EFT_IDCollector] = "error", -- 未兼容
}

--proto字段类型转C#字段类型
function Works.protoType2CSharpType(pbType)
    local typeMap = {
        ["double"] = "double",
        ["float"] = "float",
        ["int32"] = "int",
        ["int64"] = "long",
        ["uint32"] = "uint",
        ["uint64"] = "ulong",
        ["sint32"] = "int",
        ["sint64"] = "long",
        ["fixed32"] = "uint",
        ["fixed64"] = "ulong",
        ["sfixed32"] = "int",
        ["sfixed64"] = "long",
        ["bool"] = "bool",
        ["string"] = "string",
        ["bytes"] = "byte[]"
    }

    if pbType:sub(1, 9) == "repeated " then
        local elementType = pbType:sub(10)
        if elementType == "string" then
            return "List<string>"
        end
        return (typeMap[elementType] or Works.CamelFormat(elementType)) .. "[]"
    else
        return typeMap[pbType] or Works.CamelFormat(pbType)
    end
end

function Works.CamelToUnderscore(str)
    local result = str:gsub("(%a)(%u)", function(a, b) return a .. "_" .. b:lower() end)
    result = string.lower(result)
    return result
end

function Works.CamelFormat(str)
    local result = ""
    for word in string.gmatch(str, '([^_]+)') do
        local capitalized = string.upper(string.sub(word, 1, 1)) .. string.sub(word, 2)
        result = result .. capitalized
    end
    return result
end

local function get_property_type_str(f, enumDefines, enumSequence, protoName)
    local protoTypeStr = ""
    local isExport = true
    if f.customTypeName ~= nil then
        ---自定义类型
        local custom = CustomType[f.customTypeName];
        local customPBType = custom.ResultValueType
        if custom.Exporter == nil then
            isExport = false
        else
            local bp = custom.TypeStr.PB -- 指定pb类型
            if bp ~= nil then
                if type(bp) == "function" then
                    bp = bp(f)
                end
                protoTypeStr = bp
            else
                if customPBType == Sheet.EFVT_LuaData then
                    local TypeStr = custom.TypeStr.C
                    if type(TypeStr) == "function" then
                        protoTypeStr = TypeStr();
                    else
                        protoTypeStr = TypeStr;
                    end
                end
            end
        end
    end
    if f.relationName ~= nil then
        ---关联表类型，直接使用 int32 作为最终类型
        protoTypeStr = "int32";
        -- print("关联表类型: ", f.relationName, f.relationRootName);
    elseif f.enums ~= nil then
        ---枚举类型 统一以 PBEnum_ 开头，以防重名
        local enumType = "PBEnum_"..protoName.."_"..f.code
        if enumDefines[enumType] == nil then
            local enumDefineStr = "";
            for _, enum in pairs(f.enums) do
                enumDefineStr = enumDefineStr .. "  "..enum.code.." = "..enum.value.."; //"..enum.name.."\n";
            end
            enumDefines[enumType] = enumDefineStr;
            enumSequence[#enumSequence + 1] = enumType
            -- print("枚举类型", enumType, enumDefineStr);
        end
        protoTypeStr = enumType;
    else
        -- 如果指定了pb ， 则以pb为准
        if protoTypeStr == "" or protoTypeStr == nil then
            protoTypeStr = protoValueTypeTransfer[f.valueType];

            if f.GetTypeStr ~= nil then
                local innerTypeName = f:GetTypeStr(GROUP_NAME);
                if innerTypeName == "LocId" then
                    protoTypeStr = protoValueTypeTransfer[Sheet.EFVT_Int] -- 这边是textID
                end
            end

        end
    end

    if protoTypeStr ~= nil and isExport then
        --是否是数组
        if f.isArray then
            protoTypeStr = "repeated " .. protoTypeStr;
        end
        --- P36特殊逻辑，如果类型后面加了:Opt，则表示是可选字段，则导出的proto也要加上optional  by linh
        if f.typeName == "Opt" 
            --- TODO Func由于类型特殊，本来想用typeComment的修饰符做判断，但其类型描述复杂，会引发冲突，只能将名称改为_Opt，实为无奈之举!
            or (f.customTypeName == "Fun" and string.find(f.name, "Opt") ~= nil) 
            then
            local nullableFields = Works.nullableFields[protoName] or {}
            if not Works.nullableFields[protoName] then
                Works.nullableFields[protoName] = nullableFields
            end
            local UpperCamelCode = Works.CamelFormat(f.code)
            nullableFields[#nullableFields + 1] = UpperCamelCode;
            -- print(UpperCamelCode)
            -- protoTypeStr = "optional " .. protoTypeStr;
        end
    end

    return protoTypeStr, isExport
end

--- 导出 table.proto
local function export_table_proto()
    local GROUP_NAME = "CS"
    local protoPath = PATH.DIR_PROTO .. "table.proto"
    os.remove(protoPath);
    local file = mgr:CreateOutFile(protoPath);
    file:Out("syntax = \"proto3\";\n");
    file:Out('\n\nimport "enum.proto";')
    file:Out('\nimport "custom.proto";\n\n')
    --file:Out('\nimport "ext.proto";\n\n')
    -- 遍历所有表，写出message
    local sheets = mgr:GetSheets(GROUP_NAME);
    local messageWritedFlag = {};   ---用于标记已经写入的message，避免重复写入
    local enumDefines = {};     ---枚举定义
    local enumSequence = {};
    Works.nullableFields = {}
    Works.useExtSheet = {}      ---使用了扩展字段的表
    ---@type table<string, {protoName:string, extTypes:table<int, string>, extTypeField:string}>
    Works.extSheetInfo = {}     ---使用了扩展字段的表对应的基本信息
    ---@type table<string, table<int, {key:string, field:Sheet.CField, codeField:string}>>
    Works.useExtTable2Fields = {} -- 使用了扩展字段的表格，与对应的扩展字段集合
    for _, tb in ipairs(sheets) do
        local HasCsharp = tb:GetGroupCode("CS") ~= nil
        ---export proto
        local protoName = Works.CamelFormat(tb:GetGroupCode(GROUP_NAME))
        if HasCsharp and not messageWritedFlag[protoName] then
            ---@type Sheet.CField[]
            local fields = tb:GetExportFields(GROUP_NAME, tb.nameField and tb:HasGroup("EXPORT_NAME")); 
            -- 有可导的数据
            local fieldCount = #fields;
            if fieldCount > 0 then

                ---先导出其中自定义类型引发的新增的新PB子类型
                ---如TupleList，就需要导出一个对应的PB子类型
                for _, f in ipairs(fields) do
                    if f.customTypeName ~= nil then
                        local custom = CustomType[f.customTypeName];
                        if custom.Exporter ~= nil then
                            local PBSubTypeDefine = custom.TypeStr.PBSubTypeDefine -- 指定pb类型
                            if PBSubTypeDefine ~= nil then
                                local subPbDefine = PBSubTypeDefine(f)
                                file:Out(subPbDefine)
                            end
                        end
                    end
                end

                ---导出表格本体对应的PB类型
                file:Out("\n//表格[", tb.name, "]")
                file:Out("\nmessage ", protoName, "\n{\n");
                local index = 1;
                for _, f in ipairs(fields) do
                    local protoTypeStr = ""
                    local isExport = true
                    ---只可能导出非ID的字段
                    if not f.isID then
                        protoTypeStr, isExport = get_property_type_str(f, enumDefines, enumSequence, protoName);
                        if protoTypeStr ~= nil and isExport then
                            local desc = f.name:gsub("\n", " ");          --解释文本中可能有换行符，转换一下
                            if f.code ~= string.match(f.code, "^%l[_%l%d]*$") then
                                print( string.format("表格[%s] 的字段[%s] 不符合蛇形命名法", tb.name, f.code))
                                return false
                            end
                            local name = Works.CamelToUnderscore(f.code);               --属性名字规范，必须是蛇形命名法
                            file:Out("\t",  protoTypeStr, " ", name, " = ", index, ";// ", desc, "\n");
                            index = index + 1;
                        else
                            if isExport then
                                ToolLog("类型异常 === tb: %s, code: %s, name: %s, type: %s, typeName: %s, typeComment: %s, valueType: %s, linkArrayCode: %s", tb.name, f.code, f.name, f.type, f.typeName, f.typeComment, f.valueType, f.linkArrayCode);
                            end
                        end
                    else
                        local name = Works.CamelToUnderscore(f.code);   
                        file:Out("\t", "int32 ",name, "= ", index, ";// tid\n");
                        index = index + 1;
                    end
                end

                --如果有Ext字段，还需要处理扩展字段Ext
                local extFields = tb:GetExtFields(GROUP_NAME)
                if extFields ~= nil and #extFields > 0 then
                    Works.useExtSheet[#Works.useExtSheet + 1] = tb.name
                    Works.extSheetInfo[#Works.extSheetInfo + 1] = {
                        protoName = protoName,
                        extTypes = {}
                    }
                    file:Out("\t", "bytes", " ", "ext_data", " = ", index, ";// Ext数据块", "\n");
                    index = index + 1;
                    local useExtTable2Fields = {}
                    for _, f in ipairs(extFields) do
                        local name = Works.CamelToUnderscore(f.code);               --属性名字规范，必须是蛇形命名法
                        local codeField = Works.CamelFormat(name)
                        useExtTable2Fields[#useExtTable2Fields+1] = {key = name, field = f, codeField = codeField}
                    end
                    Works.useExtTable2Fields[#Works.useExtTable2Fields + 1] = {protoName, useExtTable2Fields}
                end

                messageWritedFlag[protoName] = true;
                file:Out("}\n");
            end
        end
    end
    local ret = mgr:CloseOutFile(file, true);
    if not ret then
        return false;
    end

    --- 导出 enum.proto
    local enumPath = PATH.DIR_PROTO .. "enum.proto"
    os.remove(enumPath);
    file = mgr:CreateOutFile(enumPath);
    file:Out("syntax = \"proto3\";\n");
    file:Out("\n//----------------//\n///枚举定义\n//----------------//\n\n");
    for _, enumType in ipairs(enumSequence) do
        local enums = enumDefines[enumType];
        if enums ~= nil then
            file:Out("enum ", enumType, "\n{\n");
            file:Out(enums);
            file:Out("}\n\n");
        end
    end
    ret = mgr:CloseOutFile(file, true);
    if not ret then
        return false;
    end
    return true;
end

local function fileOutExtProto(file, tbSrc, record)
    if record == nil or record.fields == 0 then
        return
    end
    file:Out("\n//表格[", tbSrc.name, "]的Ext字段组[", record.protoName, "]\n")
    file:Out("message ", record.protoName, "\n{\n");
    local index = 1
    for i=1,#record.fields do
        ---@type LuaField
        local luaField = record.fields[i]
        local protoTypeStr, _ = get_property_type_str(luaField, {}, {}, record.protoName)
        -- local protoTypeStr = protoValueTypeTransfer[luaField.valueType];
        if protoTypeStr ~= nil then
            local code = Works.CamelToUnderscore(luaField.code);               --属性名字规范，必须是蛇形命名法
            file:Out("\t",  protoTypeStr, " ", code, " = ", index, ";  // ", luaField.name, "\n");
            index = index + 1;
        else
            ToolLog("类型异常 === tb: %s, code: %s, name: %s, type: %s, typeName: %s, typeComment: %s, valueType: %s, linkArrayCode: %s", tbSrc.name, luaField.code, luaField.name, luaField.type, luaField.typeName, luaField.typeComment, luaField.valueType, luaField.linkArrayCode);
        end
    end
    file:Out("}\n");
end

--- 导出 ext.proto
local function export_ext_proto()
    if #Works.useExtSheet == 0 then
        return true;
    end
    local GROUP_NAME = "CS"
    local protoPath = PATH.DIR_PROTO .. "ext.proto"
    os.remove(protoPath);
    local file = mgr:CreateOutFile(protoPath);
    file:Out("syntax = \"proto3\";\n");
    --file:Out('\n\nimport "enum.proto";')
    --file:Out('\nimport "custom.proto";\n\n')

    ---@class ExtPbRecord
    ---@field protoName string
    ---@field fields table<int, LuaField>

    ---@type table<string, table<int, ExtPbRecord>>
    Works.extType2ExtFields = {} -- 扩展字段类型对应的字段集合
    -- 遍历所有包含Ext的表，收集Ext字段组
    for i=1, #Works.useExtSheet do
        local tbSrcName = Works.useExtSheet[i];
        local extInfo = Works.extSheetInfo[i]
        local tbSrc = mgr.name2sheet[tbSrcName];
        -- print("----LoadExt tbSrcName: ", tbSrcName, tbSrc)
        local ret, luaFields, code2LuaField, name2LuaField, recIdx2Group = Works.LoadExt(tbSrc);
        if ret then
            local tbExtName = tbSrcName.."_Ext";
            local tbExt = mgr.name2sheet[tbExtName];
            if tbExt and tbExt.recCount > 0 then
                local protoName = Works.CamelFormat(tbSrc:GetGroupCode(GROUP_NAME))
                -- print("protoName", protoName)
                local extPbRecords = {}
                local hasMoreExtType = false
                ---@type Sheet.CField
                local extRelField; -- 描述表中和源表进行值关联的列
                local nameField = tbExt.code2field["_name"];
                local codeField = tbExt.code2field["_code"];
                
                if tbExt.fields[2] ~= nameField then -- Ext表的第二列，要么Name列，要么关联列
                    -- print(protoName, tbExt.fields[2].code, nameField.code)
                    extRelField = tbExt.fields[2];
                    extInfo.extTypeField = Works.CamelFormat(extRelField.code)
                end
                -- print(extRelField.code, extInfo.extTypeField)

                local singlePbRecord = {}
                singlePbRecord.protoName = protoName.."Ext"
                singlePbRecord.fields = {}

                ---收集表中多个Ext字段组
                ---每个字段组，以 原表的表名_Ext_关联列值 作为proto的message名，如: CFightAbilityExt1
                for recIdx = 1, tbExt.recCount do
                    local code = codeField:GetValue(recIdx);
                    -- print(code)
                    local luaField = code2LuaField[code];
                    local extPbRecord
                    if extRelField then -- 有关联列，用关联列的值进行缓存
                        local relValue = extRelField:GetValue(recIdx);
                        extPbRecord = extPbRecords[relValue]
                        if not extPbRecord then
                            extPbRecord = {}
                            ------------------------------------------------
                            --TODO 需要想办法获取意义更加明确的字段名，这里是自增序列字段，不具备实际意义   by linh
                            ------------------------------------------------
                            extPbRecord.protoName = protoName.."Ext"..relValue
                            extInfo.extTypes[recIdx] = {protoName = extPbRecord.protoName, typeValue = relValue}
                            extPbRecord.fields = {}
                            extPbRecords[relValue] = extPbRecord
                            hasMoreExtType = true
                            -- print(protoName, extPbRecord.protoName)
                        end
                    else
                        extPbRecord = singlePbRecord
                        extPbRecords[0] = extPbRecord
                        -- print(singlePbRecord.protoName)
                    end
                    extPbRecord.fields[#extPbRecord.fields + 1] = luaField
                end
                Works.extType2ExtFields[protoName] = extPbRecords
                ---输出本表的Ext字段组
                if hasMoreExtType then
                    -- 写出ext字段组的message
                    for _,v in pairs(extPbRecords) do
                        local record = v
                        fileOutExtProto(file, tbSrc, record)
                    end
                else
                    fileOutExtProto(file, tbSrc, singlePbRecord)
                end
            end    
            -- for code, luaField in pairs(code2LuaField) do
            --     print("code 2 luaField: ", code, luaField.name, luaField.type)
            -- end
        end
    end

    local ret = mgr:CloseOutFile(file, true);
    if not ret then
        return false;
    end
    return true;
end

--- 导出表格对应的proto文件
function Works.ExportTableProto()
    ToolLog("生成表格结构对应proto...");
    return export_table_proto()
        and export_ext_proto()
        and true
end

Works.nullableFields = {} -- 可空字段

local function escape(s)
    return (s:gsub("([^%w])", "%%%1"))
end

local function unescape(s)
    return (s:gsub("%%(%W)", "%1"))
end

---简单的字符串替换操作，不开启正则匹配的替换
local function simpleReplace(content, oldStr, newStr)
    local startIndex = string.find(content, oldStr, 1, true)
    local endIndex = startIndex + string.len(oldStr)
    return string.sub(content, 1, startIndex - 1) .. newStr .. string.sub(content, endIndex + 1)
end

local function modifyFieldsToNullable(filePath, nullableFields)
    -- 打开文件
    local file = io.open(filePath, "r")
    if not file then
        print("Failed to open file: " .. filePath)
        return
    end

    -- 读取文件内容
    local content = file:read("*a")
    local newcontent = content
    local needReWriteFile = false
    -- print(content)
    file:close()

    -- 对每个类的每个字段进行检查和替换
    for protoName, fields in pairs(nullableFields) do
        -- 查找并修改指定类的指定属性
        local classNamePattern = "(public partial class%s+" .. protoName .. " :%s-.-%s-})(%s-%[global::ProtoBuf.ProtoContract)"
        local classContent, suffixContent = string.match(newcontent, classNamePattern)
        -- print(classContent)
        local newClassContent = classContent
        local needReplace = false
        if newClassContent then
            for _, field in ipairs(fields) do
                -- print("out protoName: ", protoName, "field: ", field)
                local fieldPattern = "(public%s+([^%s]+)%s+" .. field .. "%s+{)"
                -- print("---", fieldPattern)
                local fieldDeclaration, fieldType = string.match(newClassContent, fieldPattern)
                if fieldDeclaration and not string.find(fieldType, "?$") then
                    local oldFieldDeclaration = "public " .. fieldType
                    local modifiedFieldType = "public " .. fieldType .. "? "
                    local modifiedFieldDeclaration = simpleReplace(fieldDeclaration, oldFieldDeclaration, modifiedFieldType)
                    -- print("inner ", fieldDeclaration)
                    -- print(modifiedFieldDeclaration)
                    newClassContent = simpleReplace(newClassContent, fieldDeclaration, modifiedFieldDeclaration)
                    needReplace = true
                    needReWriteFile = true
                end
            end
            -- print(newClassContent)
            if needReplace then
                ---lua的字符串匹配真是垃圾中的垃圾，gsub默认模式匹配，我只想要一个简单的字符串替换，结果还要转义；转完还不能用
                ---无奈只能只用find和sub来替换  by linh
                newcontent = simpleReplace(newcontent, classContent, newClassContent)
            end
        end
    end

    if newcontent ~= nil then
        -- 将修改后的内容写回文件
        file = io.open(filePath, "w")
        if not file then
            print("Failed to open file: " .. filePath)
            return
        end
        file:write(newcontent)
        file:close()
    end
end

local function modifyBaseClass(filePath, protoNameList, fromBaseClass, targetBaseClass)
    -- 打开文件
    local file = io.open(filePath, "r")
    if not file then
        print("Failed to open file: " .. filePath)
        return
    end

    -- 读取文件内容
    local content = file:read("*a")    
    file:close()
    local newContent = content;
    local needReplace = false

    for i=1,#protoNameList do
        local proto = protoNameList[i]
        local fieldPattern = "public partial class "..proto.." : "..fromBaseClass
        local oldClassDeclare, suffixContent = string.match(content, fieldPattern)
        if oldClassDeclare then
            local newClassDeclare = "public partial class "..proto.." : "..targetBaseClass.."\n"
            newContent = simpleReplace(newContent, oldClassDeclare, newClassDeclare)
            needReplace = true
        end
    end

    -- 将修改后的内容写回文件
    if needReplace then
        file = io.open(filePath, "w")
        if not file then
            print("Failed to open file: " .. filePath)
            return
        end
        file:write(newContent)
        file:close()
    end
end

local function modifyAllBaseClass(filePath, fromBaseClass, targetBaseClass)
    -- 打开文件
    local file = io.open(filePath, "r")
    if not file then
        print("Failed to open file: " .. filePath)
        return
    end

    -- 读取文件内容
    local content = file:read("*a")    
    file:close()

    -- 查找并修改指定类的指定属性
    -- public partial class FightSkillBehavExt : ITableData
    -- public partial class FightSkillBehavExt : IExtParseData
    local newContent = string.gsub(content, fromBaseClass, targetBaseClass)

    -- 将修改后的内容写回文件
    file = io.open(filePath, "w")
    if not file then
        print("Failed to open file: " .. filePath)
        return
    end
    file:write(newContent)
    file:close()
end

local function exportExtAutoGenCSharp(filePath)
    local extSheetInfo = Works.extSheetInfo
    os.remove(filePath);
    local file = mgr:CreateOutFile(filePath);
    file:Out("using System;\nusing System.Collections.Generic;\nusing System.IO;\n\nnamespace Table.Data\n{\n");
    for i, extInfo in ipairs(extSheetInfo) do
        file:Out("\n")
        local proto = extInfo.protoName
        file:Out("\tpublic partial class "..proto.." : ITableData\n\t{\n")
        file:Out("\t\tpublic IExtParseData ParseExt { get; private set; }\n\n")

        --写入 [global::ProtoBuf.ProtoAfterDeserialization]
        local Type = extInfo.extTypeField
        if Type ~= nil then
            ---多种Ext类型
            file:Out("\t\t[global::ProtoBuf.ProtoAfterDeserialization]\n")
            file:Out("\t\tprivate void OnDeserialized()\n\t\t{\n")
            file:Out("\t\t\tif (ExtData == null || ExtData.Length == 0) return;\n");
            file:Out("\t\t\tusing (var stream = new MemoryStream(ExtData))\n\t\t\t{\n")
            file:Out("\t\t\t\tswitch (", Type, ")\n\t\t\t\t{\n")
            local extTypes = extInfo.extTypes
            for index, extTypeInfo in pairs(extTypes) do
                local extType = extTypeInfo.protoName
                local extTypeValue = extTypeInfo.typeValue
                file:Out("\t\t\t\t\tcase ", extTypeValue, ":\n")
                file:Out("\t\t\t\t\t\tParseExt = global::ProtoBuf.Serializer.Deserialize<", extType, ">(stream);\n")
                file:Out("\t\t\t\t\t\tbreak;\n")
            end
            file:Out("\t\t\t\t\tdefault:\n")
            file:Out("\t\t\t\t\t\tthrow new InvalidOperationException(\"Unknown type: \" + ", Type, ");\n")
            file:Out("\t\t\t\t}\n")
            file:Out("\t\t\t}\n")
            file:Out("\t\t}\n")
        else
            ---单一Ext类型
            file:Out("\t\t[global::ProtoBuf.ProtoAfterDeserialization]\n")
            file:Out("\t\tprivate void OnDeserialized()\n\t\t{\n")
            file:Out("\t\t\tif (ExtData == null || ExtData.Length == 0) return;\n");
            file:Out("\t\t\tusing (var stream = new MemoryStream(ExtData))\n\t\t\t{\n")
            file:Out("\t\t\t\tParseExt = global::ProtoBuf.Serializer.Deserialize<", proto, "Ext>(stream);\n")
            file:Out("\t\t\t}\n")
            file:Out("\t\t}\n")
        end

        --根据extType获取所有Ext字段
        local extType2Fields = Works.extType2ExtFields[proto]
        -- print("extType2Fields: ", proto, #extType2Fields)
        local extTypeGetters = {}
        for oriProto, extPbRecords in pairs(extType2Fields) do
            local extProto = extPbRecords.protoName
            local extFields = extPbRecords.fields
            -- print("extProto: ", extProto, "; extFields: ", #extFields)
            --每个Ext字段都生成一个get函数，方便外部访问
            for _, extField in ipairs(extFields) do
                -- print("-----", extProto, extField.code)
                local codeField = Works.CamelFormat(extField.code);
                local type = get_property_type_str(extField, {}, {}, proto)
                local csType = Works.protoType2CSharpType(type)
                if extTypeGetters[extField] == nil then
                    extTypeGetters[extField] = {}
                end
                --因可能出现不同的ExtType，内部字段重名的问题，所以先收集一波，再统一生成getter函数
                --重名字段的get实现，内部会多次进行不同的类型转换，尝试拿到字段结果，但不影响外部使用
                local getters = extTypeGetters[extField]
                getters[#getters + 1] = {
                    csType = csType,
                    codeField = codeField,
                    extProto = extProto
                }
            end
        end

        local orderList = {}
        for extField, getters in pairs(extTypeGetters) do
            orderList[#orderList + 1] = extField
        end
        table.sort(orderList, function(a, b)
            return a.code < b.code
        end)
        --[[
        public float ProjRadius
        {
            get
            {
                if(ParseExt != null && ParseExt is FightSkillBehavExt)
                {
                    return (ParseExt as FightSkillBehavExt).ProjRadius;
                }
                return default;
            }
        }
        ]]--
        for i, extField in ipairs(orderList) do
            local getters = extTypeGetters[extField]
            for i, getter in ipairs(getters) do
                local csType = getter.csType
                local codeField = getter.codeField
                local extProto = getter.extProto
                if i == 1 then
                    file:Out("\t\tpublic ", csType, " ", codeField, "\n\t\t{\n")
                    file:Out("\t\t\tget\n\t\t\t{\n")
                    file:Out("\t\t\t\tif(ParseExt == null)\n")
                    file:Out("\t\t\t\t\treturn default;\n")
                end
                file:Out("\t\t\t\tif(ParseExt is ", extProto,  " extData", i, ")\n")
                file:Out("\t\t\t\t{\n")
                file:Out("\t\t\t\t\treturn extData", i, ".", codeField, ";\n")
                file:Out("\t\t\t\t}\n")
                if i == #getters then
                    file:Out("\t\t\t\treturn default;\n")
                    file:Out("\t\t\t}\n")
                    file:Out("\t\t}\n")
                end
            end
        end

        file:Out("\t}\n")
    end
    file:Out("\n}")
    local ret = mgr:CloseOutFile(file, true);
    if not ret then
        return false;
    end
end

function is_macos()
    -- 检测是否为 Windows 系统（通过目录分隔符判断）
    local is_windows = package.config:sub(1, 1) == '\\'
    if is_windows then
        return false
    end

    local handle = io.popen("uname")
    local result = handle:read("*a")
    handle:close()

    return result:find("Darwin") ~= nil
end

-- 导出C#层的proto类（表结构类）
function Works.ExportCSharpProtoClass()
    ToolLog("生成表格结构对应C#类...");
    Works.ExportPbFlag = true
    
    --experimental_allow_proto3_optional
    local command = "protogen\\win-x64\\protogen.exe --package=Table.Data +disableallmap=true +custominherit=ITableData --proto_path=proto --csharp_out=" .. PATH.DIR_CSHARP_OUTPUT .. " *.proto +parserule=2"
    if is_macos() then
        command = "dotnet protogen/osx-arm64/protogen.dll --package=Table.Data +disableallmap=true +custominherit=ITableData --proto_path=proto --csharp_out=" .. PATH.DIR_CSHARP_OUTPUT .. " *.proto +parserule=2"
    end
    local ret = os.execute(command);
    if ret ~= 0 then
        return false;
    end
    --根据之前收集的信息，更改导出CS文件中的可nullable类型的字段
    local csPath = PATH.DIR_CSHARP_OUTPUT .. "table.cs";
    modifyFieldsToNullable(csPath, Works.nullableFields);
    local extPath = PATH.DIR_CSHARP_OUTPUT .. "ext.cs";
    modifyAllBaseClass(extPath, "ITableData", "IExtParseData")
    local extAutoGenPath = PATH.DIR_CSHARP_OUTPUT .. "extAutoGen.cs";
    exportExtAutoGenCSharp(extAutoGenPath);

    return true;
end

