--- proto结构脚出脚本
local GROUP_NAME = "CS";

---字段类型转C#类型
local csTypeTransfer = {
    [Sheet.EFVT_Int] = "int";
    [Sheet.EFVT_Float] = "float";
    [Sheet.EFVT_String] = "string";
    [Sheet.EFVT_Bool] = "bool";
    -- [Sheet.EFVT_LuaData] = "";,
}

local function get_cs_type_str(f)
    local csTypeStr = ""
    local isExport = true
    if f.customTypeName ~= nil then
        ---自定义类型
        local custom = CustomType[f.customTypeName];
        local customPBType = custom.ResultValueType
        if custom.Exporter == nil then
            isExport = false
        else
            local bp = custom.TypeStr["PB"] -- 指定pb类型
            if bp ~= nil then
                if type(bp) == "function" then
                    bp = bp(f)
                end
                csTypeStr = Works.CamelFormat(bp)
            else
                if customPBType == Sheet.EFVT_LuaData then
                    local TypeStr = custom.TypeStr.C
                    if type(TypeStr) == "function" then
                        csTypeStr = TypeStr();
                    else
                        csTypeStr = TypeStr;
                    end
                end
            end
        end
    end
    if f.relationName ~= nil then
        ---关联表类型，直接使用 int32 作为最终类型
        csTypeStr = "int";
    else
        -- 如果指定了pb ， 则以pb为准
        if csTypeStr == "" or csTypeStr == nil then
            csTypeStr = csTypeTransfer[f.valueType];
            local innerTypeName = f:GetTypeStr(GROUP_NAME);
            if innerTypeName == "LocId" then
                csTypeStr = csTypeTransfer[Sheet.EFVT_Int] -- 这边是textID
            end
        end
    end

    if csTypeStr ~= nil and isExport then
        --是否是数组
        if f.isArray then
            csTypeStr = csTypeStr .."[]";
        end
    end

    return csTypeStr, isExport
end

--导出C#层配置表访问类
function Works.ExportCSharpTableAccess()
    local GROUP_NAME = "CS"
    ToolLog("导出C#层配置表访问类...");
    local accessCodePath = PATH.PATH_CSHARP_TABLE_ACCESS
    os.remove(accessCodePath);
    local file = mgr:CreateOutFile(accessCodePath);
    file:Out([[
using System;
using System.Collections.Generic;

namespace Table.Data
{
    public partial class Tb
    {
        static ITableCache _cache;
        public static void InitCache(ITableCache cache)
        {
            _cache = cache;
        }
]]);
    file:Out('\n');
    local sheets = mgr:GetSheets(GROUP_NAME);
    local messageWritedFlag = {};   ---用于标记已经写入的结构类，避免重复写入
    local tbNameCollect = {}
    for _, tb in ipairs(sheets) do
        local HasCsharp = tb:GetGroupCode(GROUP_NAME) ~= nil
        local tbName = tb:GetGroupCode(GROUP_NAME)
        local protoName = Works.CamelFormat(tbName)
        if HasCsharp and not messageWritedFlag[protoName] then
            --要先判断是否有字段可以导出，如果没有，则无需生成访问代码了
            local fields = tb:GetExportFields(GROUP_NAME, tb.nameField and tb:HasGroup("EXPORT_NAME"));
            local fieldCount = #fields;
            if fieldCount > 0 then
                file:Out("\t\t//", tb.name, '\n');
                file:Out("\t\tpublic class ", tbName, "Accessor : IAccessor\n")
                file:Out("\t\t{\n");
                -- file:Out("\t\t\tprivate Dictionary<int, ITableData> _data = new();\n");
                file:Out("\t\t\tpublic ", protoName, " this[int id]\n", "\t\t\t{\n", 
                    "\t\t\t\tget{\n",
                    "\t\t\t\t\tif(!_data.TryGetValue(id, out var data)){\n",
                    "\t\t\t\t\t\tdata = _cache.ReadTableByIDAndCache<" .. protoName .. ">(\""..tbName.."\", _data, id);\n",
                    "\t\t\t\t\t}\n",
                    "\t\t\t\t\treturn (" .. protoName .. ")data;\n\t\t\t\t}\n\t\t\t}\n\t\t}\n");
                file:Out("\t\tstatic ", tbName.."Accessor ", "_"..tbName.."Accessor = new ", tbName.."Accessor();\n");
                file:Out("\t\tpublic static ", tbName.."Accessor ", tbName.."Table { get{ return ", "_"..tbName.."Accessor; } }\n\n");
                tbNameCollect[#tbNameCollect+1] = tbName
            end
            messageWritedFlag[protoName] = true;
        end
    end
    ---输出一个映射表，用于遍历所有表做批量预热（给战斗服用）
    file:Out("\t\tpublic static Dictionary<string, Type> TbTypeMap = new Dictionary<string, Type>()\n\t\t{\n")
    for _, tbName in ipairs(tbNameCollect) do
        file:Out("\t\t\t{\"", tbName, '\", typeof(', tbName, ')},\n');
    end
    file:Out("\t\t};\n")
    file:Out("\t}\n}\n");

    local ret = mgr:CloseOutFile(file, true);
    if not ret then
        return false;
    end
    return true;
end

--导出C#层配置表类型映射
function Works.ExportCSharpTypeMap()
    ToolLog("导出C#层配置表类型映射...");
    local typeCodePath = PATH.PATH_CSHARP_TABLE_TYPE_MAP
    os.remove(typeCodePath);
    local file = mgr:CreateOutFile(typeCodePath);
    file:Out([[
using System;
using System.Collections.Generic;

namespace Table.Data
{
    public partial class Tb
    {
        public static Dictionary<string, Type> TbType = new Dictionary<string, Type>()
        {]]);
    file:Out('\n');
    local sheets = mgr:GetSheets(GROUP_NAME);
    local messageWritedFlag = {};   ---用于标记已经写入的结构类，避免重复写入
    for _, tb in ipairs(sheets) do
        local HasCsharp = tb:GetGroupCode("CS") ~= nil
        local tbName = tb:GetGroupCode(GROUP_NAME)
        local protoName = Works.CamelFormat(tbName)
        if HasCsharp and not messageWritedFlag[protoName] then
            --要先判断是否有字段可以导出，如果没有，则无需生成访问代码了
            local fields = tb:GetExportFields(GROUP_NAME, tb.nameField and tb:HasGroup("EXPORT_NAME"));
            local fieldCount = #fields;
            if fieldCount > 0 then
                file:Out("\t\t\t//", tb.name, '\n');
                file:Out("\t\t\t{\"", tbName, '\", typeof(', tbName, ')},\n');
            end
            messageWritedFlag[protoName] = true;
        end
    end
    file:Out("        };\n");
    
    file:Out([[

        public static Dictionary<string, IAccessor> TbAccessors = new Dictionary<string, IAccessor>()
        {]]);
    file:Out('\n');
    local sheets = mgr:GetSheets(GROUP_NAME);
    local messageWritedFlag = {};   ---用于标记已经写入的结构类，避免重复写入
    for _, tb in ipairs(sheets) do
        local HasCsharp = tb:GetGroupCode("CS") ~= nil
        local tbName = tb:GetGroupCode(GROUP_NAME)
        local protoName = Works.CamelFormat(tbName)
        if HasCsharp and not messageWritedFlag[protoName] then
            --要先判断是否有字段可以导出，如果没有，则无需生成访问代码了
            local fields = tb:GetExportFields(GROUP_NAME, tb.nameField and tb:HasGroup("EXPORT_NAME"));
            local fieldCount = #fields;
            if fieldCount > 0 then
                file:Out("\t\t\t//", tb.name, '\n');
                file:Out("\t\t\t{\"", tbName, '\", ', tbName, 'Table},\n');
            end
            messageWritedFlag[protoName] = true;
        end
    end
    
    file:Out([[        };
    }
}
]]);
    local ret = mgr:CloseOutFile(file, true);
    if not ret then
        return false;
    end
    return true;
end

function Works.ExportCSharpExtValueAccess()
    ToolLog("导出C#层扩展字段访接口...");
    local accessCodePath = PATH.PATH_CSHARP_TABLE_EXT_VALUE_ACCESS
    os.remove(accessCodePath);
    local file = mgr:CreateOutFile(accessCodePath);
    file:Out([[
using System;
using System.Collections.Generic;

namespace Table.Data
{
    public static class TbExtAccess
    {
]]);
    file:Out('\n');

    --获取所有使用了Ext扩展字段的表
    --先按字段类型反向收集，以便生成对应的访问函数，规避装箱拆箱
    for i=1,#Works.useExtTable2Fields do
        local temp = Works.useExtTable2Fields[i]
        local extTableName = temp[1]
        ---@type Sheet.CField[]
        local extFieldInfos = temp[2]
        
        local type2Fields = {}
        local typeKeys = {}
        ---生成Ext字段的遍历接口
        file:Out("\t\tpublic static void ForeachExtValue(this ", extTableName, " cfg, Action<string, object> action)\n\t\t{\n")
        ---同时根据字段类型收集字段，以便后续导出不同类型的字段访问函数
        for j=1,#extFieldInfos do
            local extFieldInfo = extFieldInfos[j]
            local type = get_cs_type_str(extFieldInfo.field)
            if not type2Fields[type] then
                type2Fields[type] = {}
                table.insert(typeKeys, type)
            end
            table.insert(type2Fields[type], extFieldInfo)
            -- if extFieldInfo.field.isArray then
            --     file:Out("\t\t\tif(cfg.", extFieldInfo.codeField, " != null)\n\t\t\t{\n")
            --     file:Out("\t\t\t\taction(\"", extFieldInfo.key, "\", cfg.", extFieldInfo.codeField, ");\n")
            -- elseif type == "string" then
            --     file:Out("\t\t\tif(!string.IsNullOrEmpty(cfg.", extFieldInfo.codeField, "))\n\t\t\t{\n")
            --     file:Out("\t\t\t\taction(\"", extFieldInfo.key, "\", cfg.", extFieldInfo.codeField, ");\n")
            -- elseif extFieldInfo.field.customType ~= nil then
            --     file:Out("\t\t\tif(cfg.", extFieldInfo.codeField, "!=null)\n\t\t\t{\n")
            --     file:Out("\t\t\t\taction(\"", extFieldInfo.key, "\", cfg.", extFieldInfo.codeField, ");\n")
            -- else
            --     file:Out("\t\t\tif(cfg.", extFieldInfo.codeField, ".HasValue)\n\t\t\t{\n")
            --     file:Out("\t\t\t\taction(\"", extFieldInfo.key, "\", cfg.", extFieldInfo.codeField, ".Value);\n")
            -- end
            -- file:Out("\t\t\t}\n")

            ---TODO 还没有彻底优化，这里强制对int和float类的字段生成一个遍历函数，主要为了服务 CFightAbility 的导出，暂时无法达到预期
            if type == "int" or type == "float"then
                file:Out("\t\t\tif(cfg.", extFieldInfo.codeField, " != 0)\n\t\t\t{\n")
                file:Out("\t\t\t\taction(\"", extFieldInfo.key, "\", cfg.", extFieldInfo.codeField, ");\n")
                file:Out("\t\t\t}\n")
            end
            if type == "int[]" then
                file:Out("\t\t\tif(cfg.", extFieldInfo.codeField, " != null)\n\t\t\t{\n")
                file:Out("\t\t\t\taction(\"", extFieldInfo.key, "\", cfg.", extFieldInfo.codeField, ");\n")
                file:Out("\t\t\t}\n")
            end
        end
        file:Out("\t\t}\n")

        table.sort(typeKeys)

        ---生成不同类型Ext字段的访问接口
        for _, k in ipairs(typeKeys) do
            local type = k
            local extfield = type2Fields[type]
            --首字母大写
            local typeStr = (string.upper(string.sub(type, 1, 1)) .. string.sub(type, 2))
            --匹配[]，将其替换成Array
            typeStr = string.gsub(typeStr, "%[%]", "Array")
            --特殊处理
            if type == "string[]" then
                type = "List<string>"
                typeStr = "StringList"
            end
            file:Out("\t\tpublic static ", type, " GetVal", typeStr, "(this ", extTableName, " cfg, string key)\n\t\t{\n");
            file:Out("\t\t\tswitch(key)\n\t\t\t{\n");
            --进而获取表对应的扩展字段定义，生成字符串key到PB字段的访问函数
            for _, extFieldInfo in ipairs(extfield) do
                file:Out("\t\t\tcase \"", extFieldInfo.key, "\":\n");
                -- if extFieldInfo.field.isArray then
                --     file:Out("\t\t\t\treturn cfg.", extFieldInfo.codeField, ";\n");
                -- elseif type == "string" then
                --     file:Out("\t\t\t\treturn cfg.", extFieldInfo.codeField, ";\n");
                -- elseif extFieldInfo.field.customType ~= nil then
                --     file:Out("\t\t\t\treturn cfg.", extFieldInfo.codeField, ";\n");
                -- else
                --     file:Out("\t\t\t\treturn cfg.", extFieldInfo.codeField, ".Value;\n");
                -- end
                file:Out("\t\t\t\treturn cfg.", extFieldInfo.codeField, ";\n");
            end
            file:Out("\t\t\tdefault:\n");
            file:Out("\t\t\t\tthrow new ArgumentOutOfRangeException();\n");
            file:Out("\t\t\t}\n");
            file:Out("\t\t}\n\n");
        end
    end

    file:Out("\t}\n}\n");

    local ret = mgr:CloseOutFile(file, true);
    if not ret then
        return false;
    end
    return true;
end