--- proto结构脚出脚本
local GROUP_NAME = "CS";


local protobuf = require('works/protobuf')
local pb = require('pb')

---加载所有proto结构数据到pb中
local function loadProtoData()
    local protoc = protobuf.getProtoc()
    ---允许在proto3中使用optional（为某些特殊表格导出的字段可以判断null）
    -- protoc.experimental_allow_proto3_optional = true
    ---添加可执行路径    
    protoc:addpath(PATH.DIR_PROTO)
    if not protoc:loadfile("table.proto") then
        ToolLog("加载表结构proto失败！")
        return false;
    end
    if not protoc:loadfile("ext.proto") then
        ToolLog("加载表结构proto失败！")
        return false;
    end
    return true;
end

--------------------------------------------------------
--------------------------------------------------------
--
--[[
    message all_table_info
    {
        map<string, uint32> table_offset = 1;
    }

    ---------------------------
    --- table header zone

    int table_header_len 
    message table_header
    {
        map<int32, int32> record_offset = 2;    ---id - offset
    }

    ---------------------------
    --- table data zone

    int table_data_len
    message xxx
    {
        xxxxx
    }

    ---------------------------
]]
--所有表的表头偏移索引
---@type table<string, number> <table_name, table_header_offset>
local all_table_offset = {}
--所有表bin的汇总
---@type table<number, tableBinData> <table_name, tableBinData>
local tableBinDataCollect = {}
--单条记录信息
---@class recordBinInfo
---@field len number
---@field id number
---@field bin string
--单个表数据汇总
---@class tableBinData
---@field recordOffset table<number, number>
---@field records table<number, recordBinInfo>
---@field headerBin string
---@field headerLen number
---@field idSequence array<number>
--表格遍历收集时的偏移游标
local tableCollectCursor = 0

---特殊表格判断
---@param tb Sheet.CSheet
---@return boolean
local function CheckSpecial(tb, recIdx)
    local groupName = tb:GetGroupCode(GROUP_NAME)
    local name = tb:GetRecordPageName(recIdx)
    if groupName == "HomeThingDisplay" then
        if name =="家园物件形态表__战斗" then
            return true
        else
            return false
        end
    elseif groupName == "HomePointGroup" then
        local ending = '_C'
        if name:sub(-#ending) == ending then
            return true
        else
            return false
        end
    elseif groupName == "HomePoint" then
        local ending = '_C'
        if name:sub(-#ending) == ending then
            return true
        else
            return false
        end
    elseif groupName == "ThingEffectCfg" then
        if name =="物件特效配置__战斗" then
            return true
        else
            return false
        end
    end
    
    return true
end

local function WriteAllTableHeader(f)
    print("写表格二进制数据头")
    local bin = protobuf.encode("all_table_info", { table_offset = all_table_offset });   -- 所有表的偏移量索引
    f:OutInt(string.len(bin));  -- 表头长度
    f:Out(bin);          -- 所有表的增量偏移
    return true;
end

---@param tableBinData tableBinData
local function WriteOneTableData(tableBinData, f)
    f:OutInt(tableBinData.headerLen)
    f:Out(tableBinData.headerBin)
    for i=1,#tableBinData.idSequence do
        local id = tableBinData.idSequence[i]
        local record = tableBinData.records[id]
        f:OutInt(record.len)
        f:Out(record.bin)
    end
    return true;
end

local function WriteAllTableData(f)
    print("写表格二进制数据主体")
    for i=1,#tableBinDataCollect do
        local tableBinData = tableBinDataCollect[i]
        WriteOneTableData(tableBinData, f)
    end
    return true;
end

local function WriteAllTableIdxData(file)
    print("写表格索引二进制数据主体")
    if Works.id2IdxBinCache == nil then
        return false
    end
    --排序一下，保证顺序稳定
    table.sort(Works.id2IdxBinCache)
    ---记录文件头长度 与 id顺序
    local headerOffset = {}
    local accumOffset = 0
    local idSequence = {}
    for id, bin in pairs(Works.id2IdxBinCache) do
        local len = string.len(bin)
        headerOffset[id] = accumOffset
        accumOffset = accumOffset + len + 4
        idSequence[#idSequence+1] = id
    end
    ---写入文件头长度
    local headerBin = protobuf.encode("table_idx_header", { idx_offset = headerOffset });
    local headerLen = string.len(headerBin)
    file:OutInt(headerLen)
    file:Out(headerBin)
    ---写入Idx内容
    for _, id in ipairs(idSequence) do
        local bin = Works.id2IdxBinCache[id]
        local len = string.len(bin)
        file:OutInt(len)
        file:Out(bin)
    end
    return true;
end

local function WriteTableBin()
    local path = PATH.DIR_PB_BIN_OUTPUT .. "table.bytes"
    print("表格二进制存储位置：", path)
    local f = mgr:CreateOutFile(path);
    if not WriteAllTableHeader(f) then
        return false;
    end
    if not WriteAllTableData(f) then
        return false;
    end
    if not mgr:CloseOutFile(f, true) then
        return false;
    end
    return true;
end

local function WriteTableIdxBin()
    local path = PATH.DIR_PB_BIN_OUTPUT .. "tableIdx.bytes"
    print("表格索引二进制存储位置：", path)
    local f = mgr:CreateOutFile(path);
    if not WriteAllTableIdxData(f) then
        return false;
    end
    if not mgr:CloseOutFile(f, true) then
        return false;
    end
    return true;
end

local function CopyBinToAssetDirForPackage()
    local source = PATH.DIR_PB_BIN_OUTPUT .. "table.bytes"
    local destination = PATH.DIR_PB_BIN_OUTPUT_FOR_PACKAGE .. "table.bytes"
    print("拷贝文件到打包目录："..source.." -> "..destination)
    local file = io.open(destination, "r") -- Open the file in read mode
    if file then
        file:close()
        os.remove(destination)
    end
    local input = io.open(source, "rb")
    local output = io.open(destination, "wb")
    local content = input:read("*a") -- Read the whole file
    output:write(content) -- Write the whole file
    input:close()
    output:close()
end


---函数收集
---@type table<id, FunCollect>
local funCollect = {}
---@type table<id, FunRecord>
local funCsUse = {}
---@type table<id, FunRecord>
local funCSUse_FightLogic = {}      ---TODO 临时存储战斗逻辑的函数，由于战斗逻辑层的CS函数单独存放一个程序集，所以要单独导出成为一个文件
local funGlobalCollectIndex = 1

---泛型函数导出声明 TableFun.Def.cs
---@param funCollects table<number, FunCollect> 所有配置表函数的类型信息收集
local function WriteGenericFunTableDeclare(genericPath, funCollects)
    local file = mgr:CreateOutFile(genericPath);
    file:Out(
        [[
// 配置表自定义函数汇总
// file generator by Sheet tool
// -----------------------------
using System;
using System.Collections.Generic;
using Table.Data;

namespace Project
{
    /// <summary>
    /// TableFun的泛型实现
    /// </summary>
    public partial class TableFun
    {
        public static Dictionary<int, IGenericFun> _funDict = new Dictionary<int, IGenericFun>();
        
        public interface IGenericFun
        {
        }

]])        

    ---按函数是否有返回值，有几个参数，进行分类
    ---@type table<number, boolean> key: (retType ? 1 : 0) * 10000 + #params, value: 是否已经输出过定义
    local funDefCollects = {}
    for id, funCollect  in pairs(funCollects) do
        local funObj = funCollect.funObj
        local hasRet = funObj.retType ~= "void"
        local id = (hasRet and 1 or 0) * 10000 + funObj.paramCount
        if funDefCollects[id] == nil then
            funDefCollects[id] = true
            local typeDef = hasRet and "<RT" or ""     ---<RT, T1, T2, T3>
            local paramTypeDef = ""                     ---T1 arg1, T2 arg2, T3  arg3
            local paramDef = ""                         ---arg1, arg2, arg3
            local className = hasRet and "GenericFunRet" or "GenericFun"
            if funObj.paramCount == 0 then
                typeDef = typeDef .. (hasRet and ">" or "") 
            else
                typeDef = typeDef .. (hasRet and ", " or "<") 
                for i=1, funObj.paramCount do
                    typeDef = typeDef .. "T" .. i .. (i == funObj.paramCount and ">" or ", ")
                    paramTypeDef = paramTypeDef .. "T" .. i .. " arg" .. i .. (i == funObj.paramCount and "" or ", ")
                    paramDef = paramDef .. "arg" .. i .. (i == funObj.paramCount and "" or ", ")
                end
            end
            file:Out([[
        public class ]])
            file:Out(className..typeDef)
            file:Out([[ : IGenericFun
        {
            public FunDelegate _fun;]])
            if hasRet then
                file:Out([[            
            public delegate RT FunDelegate(]])
            else
                file:Out([[            
            public delegate void FunDelegate(]])
            end
            file:Out(paramTypeDef)
            file:Out([[);
            public ]])
            file:Out(className)
            file:Out([[(FunDelegate fun)
            {
                _fun = fun;
            }
            public static ]])
            file:Out((hasRet and "RT" or "void").." Invoke(int id")
            file:Out(paramTypeDef ~= "" and ", "..paramTypeDef or "")
            file:Out([[)
            {
                var funClass = _funDict[id] as ]])
            file:Out(className..typeDef)
            file:Out([[;
                ]]);
            file:Out((hasRet and "return" or "").." funClass._fun(")
            file:Out(paramDef)
            file:Out([[);
            }
        }

]])
        end        
    end
    
    ---自动生成泛型函数类声明


    file:Out([[
    }
}
        ]]
    )

    if not mgr:CloseOutFile(file, true) then
        return false;
    end
    return true;
end

---@class FunCollect 单种类型的函数内容和信息收集记录
---@field allFunStr table<number, string>  生成的一堆函数内容文本
---@field funObj FunObject  函数信息对象

---@class FunRecord 单个函数的内容和信息记录
---@field funStr string 一个函数内容
---@field comment string 注释
---@field funObj FunObject  一个函数所属的函数信息对象

---具体函数导出 TableFun.cs
---@param funUse table<number, FunRecord> 全局函数表的索引
local function WriteGlobalFuncTable(genPath, funUse)
    local file = mgr:CreateOutFile(genPath);
    file:Out([[// -----------------------------
// 配置表自定义函数汇总
// file generator by Sheet tool
// -----------------------------
using System;
using System.Collections.Generic;
using Table.Data;


namespace Project
{
    public partial class TableFun
    {
        public static void Clear()
        {
            _funDict.Clear();
        }

        public static void Init()
	    {
            _funDict.Clear();
]]);

    for id, funRecord in pairs(funUse) do
        ---@type FunObject
        local funObj = funRecord.funObj
        local hasRet = funObj.retType ~= "void"
        local GenericTypeDef = hasRet and ("<"..funObj.retType) or ""     ---<RT, T1, T2, T3>
        local className = hasRet and "GenericFunRet" or "GenericFun"
        if funObj.paramCount == 0 then
            GenericTypeDef = GenericTypeDef .. (hasRet and ">" or "") 
        else
            GenericTypeDef = GenericTypeDef .. (hasRet and ", " or "<") 
            local index = 1
            for _, paramKV in pairs(funObj.params) do
                local paramType = paramKV.type
                GenericTypeDef = GenericTypeDef .. paramType .. (index == funObj.paramCount and ">" or ", ")
                index = index + 1
            end
        end
        ---补充注释，方便查找
        file:Out('\t\t\t', "// ", "\n")
        file:Out('\t\t\t', "_funDict.Add(", id, ", new ", className, GenericTypeDef, "(");
        file:Out(funRecord.funStr, "));\n")
    end

    file:Out("\t\t}\n")
    file:Out("\t}\n")
    file:Out("}\n")

    if not mgr:CloseOutFile(file, true) then
        return false;
    end
    return true;
end

local indent = ", "
---打印表格
function printTable(t)
    for key, value in pairs(t) do
        if type(value) == "table" then
            ToolLog(indent .. key .. " =")
            printTable(value, indent .. "  ")
        elseif type(key) ~= "userdata" and type(value) ~= "userdata" then
            ToolLog(indent .. key .. " = " .. tostring(value))
        end
    end
end

---格式化函数内容字符串，方便查看
---@param oriStrFun string 原始函数内容字符串
---@param funObj FunObject 函数信息对象
local function FormatFunStr(oriStrFun, funObj)
    ---分号;后加换行并缩进4个\t
    local strFun = string.gsub(oriStrFun, ";", ";\n\t\t\t\t")
    ---在{和}后加换行并缩进4个\t
    strFun = string.gsub(strFun, "{", "{\n\t\t\t\t")
    ---在匹配return，再之前加\T
    strFun = string.gsub(strFun, "return", "\treturn")
    return strFun
end

---收集函数导出体(cs函数脚本文本)
local function CollectCSFunc(field, funcMap, recIdx, isDebug, rec, HasCsharp, HasFightLogicExport)
    local funIndex = funcMap[field]
    ---数组
    if field.isArray == false then
        -- C#那边生成函数需要用
        if funCollect[funIndex] ~= nil then
            local oneCollect = funCollect[funIndex]
            if oneCollect.allFunStr ~= nil then
                local strFun = oneCollect.allFunStr[field:GetValue(recIdx)]
                if strFun ~= nil then
                    local globalFunIdx = funIndex * 100000 + field:GetValue(recIdx)-- funIndex  --获取上面收集好的全局函数表中的索引
                    rec[field.code] = globalFunIdx
                    ---@type FunRecord
                    local funRecord = {}
                    funRecord.funStr = FormatFunStr(strFun, oneCollect.funObj)
                    funRecord.funObj = oneCollect.funObj
                    if HasCsharp then
                        local funIndex = funIndex * 100000 + field:GetValue(recIdx)
                        if HasFightLogicExport == true then
                            funCSUse_FightLogic[funIndex] = funRecord
                        else
                            funCsUse[funIndex] = funRecord
                        end
                    end
                end
            end
        end
        return
    end
    ---单函数
    local arrValue  = field:GetValue(recIdx);
    for i=1, #arrValue do
        local v = arrValue[i]
        if funCollect[funIndex] ~= nil then
            local oneCollect = funCollect[funIndex]
            if oneCollect.allFunStr ~= nil then
                local strFun = oneCollect.allFunStr[v]
                if strFun ~= nil then
                    if rec[field.code] == nil then
                        rec[field.code] = {}
                    end
                    local globalFunIdx = funIndex * 100000 + v
                    table.insert(rec[field.code], globalFunIdx)  -- funIndex  --获取上面收集好的全局函数表中的索引
                    ---@type FunRecord
                    local funRecord = {}
                    funRecord.funStr = strFun
                    funRecord.funObj = oneCollect.funObj
                    if HasCsharp then
                        if HasFightLogicExport == true then
                            funCSUse_FightLogic[globalFunIdx] = funRecord
                        else
                            funCsUse[globalFunIdx] = funRecord
                        end
                    end
                end
            end
        end
    end
end

local function CollectFuncField(funcFields, funcMap, field2FunList)
    if funcFields == nil then
        return
    end
    -- 写出表函数，如果有的话
    for _, f in ipairs(funcFields) do
        ---@type FunObject
        local funObj = f._Func
        ---@type FunCollect
        local oneCollect = {}
        oneCollect.allFunStr = funObj.getParsedFunctions("C");
        oneCollect.funObj = funObj
        funCollect[funGlobalCollectIndex] = oneCollect
        funcMap[f] = funGlobalCollectIndex -- 这边的f 是 CField
        field2FunList[f] = {}
        funGlobalCollectIndex = funGlobalCollectIndex + 1
    end
end

--------------------------------------------------------
--------------------------------------------------------
---先收集表格数据
---@param tb Sheet.CSheet
local function CollectTableData(tb)
    local GROUP_NAME = "CS"
    local funcMap = {} --用于临时查找该表中的自定义函数与全局函数表的索引关系（先直接用field字段做key，映射全局函数表）
    local field2FunList = {}
    ---收集函数
    CollectFuncField(tb:GetExportRefFuncFields(GROUP_NAME), funcMap, field2FunList)
    CollectFuncField(tb:GetExtExportRefFuncFields(GROUP_NAME), funcMap, field2FunList)
    ---收集表格数据
    ---@type Sheet.CField[]
    local fields = tb:GetExportFields(GROUP_NAME, tb.nameField and tb:HasGroup("EXPORT_NAME"));
    local isDebug = false;

    local tbName = tb:GetGroupCode(GROUP_NAME)
    if tbName == nil then
        return true;
    end
    local protoName = Works.CamelFormat(tbName)
    local fieldCount = #fields;
    if fieldCount <= 0 then
        return true;
    end
    ---@type tableBinData
    local tableBinData = {}
    local recordCursorOffset = 0;
    ---@type table<number, number> 这里key是tid
    local recordOffset = {}
    local idSequence = {}       --记录遍历顺序，使得写入顺序与遍历顺序一致，确保偏移有效
    ---@type table<number, recordBinInfo> 这里key是tid
    local records = {}
    local incIndex = 1
    ---Ext相关
    local tbExtName = tb.name.."_Ext";
    local tbExt = mgr.name2sheet[tbExtName];
    ---@type Sheet.CField
    local extRefField = nil
    if tbExt and tbExt.recCount > 0 then
        ---有Ext结尾的表格，则做一些Ext相关的初始化
        local nameField = tbExt.code2field["_name"];
        -- Ext表的第二列，要么Name列，要么关联列
        -- 如果是关联列，则获取原表中关联列的字段，以便下方加载原表列中的数据时，知晓Ext字段属于哪种ExtPb类型
        if tbExt.fields[2] ~= nameField then
            local extRefFieldName = tbExt.fields[2].code
            extRefField = tb.code2field[extRefFieldName]
        end
    end
    -- tb.recCount 表示有几条记录数据
    for recIdx = 1, tb.recCount do
        local rec = {}
        local id = tb:GetRecID(recIdx)
        -- print("output record id:", id)

        local HasFightLogicExport = tb:GetGroupCode("FL") ~= nil
        local HasCsharp = tb:GetGroupCode("CS") ~= nil
        local isSpecial = CheckSpecial(tb, recIdx)
        if HasCsharp and isSpecial then
            -- 表格的列数据fields
            for _, field in ipairs(fields) do
                if not field.isID then
                    ---自定义类型：函数
                    if field.customTypeName ~= nil and field.customTypeName == "Fun" then
                        CollectCSFunc(field, funcMap, recIdx, isDebug, rec, HasCsharp, HasFightLogicExport)
                    else
                        local fieldV = field:GetParsedValue(recIdx, "C", false);
                        if field.type == Sheet.EFT_Bool then
                            if Works.ExportPbFlag then
                                ---以下为cs的bool导出逻辑
                                ---直接用解析后的值，不再转换成字符串
                            else
                                ---以下为lua的bool导出逻辑，先不动
                                if type(fieldV) == "table" then
                                    local tmp = {}
                                    for _, v in ipairs(fieldV) do
                                        if v == "true" then
                                            table.insert(tmp, true)
                                        else
                                            table.insert(tmp, false)
                                        end
                                    end
                                    fieldV = tmp--]]
                                else
                                    fieldV = fieldV == "true" and true or false;
                                end
                            end
                        end
                        rec[field.code] = fieldV
                    end
                else
                    local fieldV = field:GetParsedValue(recIdx, GROUP_NAME, false);
                    rec[field.code] = fieldV
                end
            end

            --处理扩展字段
            local recExt = {}   ---扩展字段收集到这个表中，编码成二进制，写入其专有的 ext_data 字段中
            local recExtHasData = false
            for _, field in ipairs(tb:GetRecExtFields(recIdx)) do
                ---Ext中的Fun类型字段的处理
                if field.customTypeName == "Fun" then
                    CollectCSFunc(field, funcMap, recIdx, isDebug, recExt, HasCsharp, HasFightLogicExport)
                    recExtHasData = true
                    ---print("after write: ", recExt[field.code], ", ", field.code)
                else
                    ---一般的Ext字段处理
                    local fieldV = field:GetParsedValue(recIdx, "C", false);
                    --空字段检查
                    if fieldV ~= nil and fieldV ~= "" then
                        recExt[field.code] = fieldV
                        recExtHasData = true
                    end
                end
            end
            
            if recExtHasData then
                local extPbName = Works.CamelFormat(tb:GetGroupCode(GROUP_NAME) .. "Ext")
                ---如果Ext定义了关联字段，那么要以关联字段的类型来命名Ext，如Ext1、Ext2、Ext3
                if extRefField then
                    local relValue = extRefField:GetValue(recIdx);
                    extPbName = extPbName .. relValue
                end
                local recExtBinary = protobuf.encode(extPbName, recExt)
                if recExtBinary then
                    rec.ext_data = recExtBinary
                else
                    print("Error: ", tb.name, "Ext encode failed")
                end
            end

            local rec_bytes = nil
            local no_error, error_msg = pcall( function()
                rec_bytes = protobuf.encode(protoName, rec);
            end )

            if no_error == false or rec_bytes == nil then
                local strErr = string.format("表格[%s] 导出出错， err：%s", tb.name, error_msg)
                print(strErr)
                printTable(rec)
                return false
            end

            local rec_len = string.len(rec_bytes)
            --@type recordBinInfo
            local recordCollect = {
                len = rec_len,
                id = id,
                bin = rec_bytes
            }
            records[id] = recordCollect
            recordOffset[id] = recordCursorOffset
            idSequence[#idSequence + 1] = id
            recordCursorOffset = recordCursorOffset + rec_len + 4
        end
    end
    tableBinData.records = records
    tableBinData.recordOffset = recordOffset
    tableBinData.idSequence = idSequence
    tableBinData.headerBin = protobuf.encode("table_header", { record_offset = recordOffset });
    tableBinData.headerLen = string.len(tableBinData.headerBin)
    --tableBinData.table_name = protoName
    tableBinDataCollect[#tableBinDataCollect + 1] = tableBinData

    all_table_offset[protoName] = tableCollectCursor
    tableCollectCursor = tableCollectCursor + tableBinData.headerLen + 4 + recordCursorOffset
    return true;
end

---region 生成表格索引二进制文件
---索引二进制文件自增ID
local idxAutoIndex = 0

local TABLE_ID_ARRAY = 1;
local TABLE_STRING_ID_ARRAY = 2;
local TABLE_COMPLEX_ID_MAP = 3; 
local TABLE_SINGLE_ID_MAP = 4;
local TABLE_COLLECT_ID_INT_MAP = 5;
local TABLE_COLLECT_ID_INT_MAP_NEST1 = 6;
local TABLE_COLLECT_ID_INT_MAP_NEST2 = 7;
local TABLE_COLLECT_ID_STR_MAP = 8;
local TABLE_COLLECT_ID_STR_MAP_NEST1 = 9;
local TABLE_COLLECT_ID_STR_MAP_NEST2 = 10;

local table_idx_type_str = {
    "TableIdArray",
    "TableStringIdArray",
    "TableComplexIdMap",
    "TableSingleIdMap",
    "TableCollectIdIntMap",
    "TableCollectIdIntMapNest1",
    "TableCollectIdIntMapNest2",
    "TableCollectIdStrMap",
    "TableCollectIdStrMapNest1",
    "TableCollectIdStrMapNest2",
}

local table_idx_type_nest_count = {
    "",
    "",
    "Map",
    "Map",
    "Map",
    "Map.Map",
    "Map.Map.Map",
    "Map",
    "Map.Map",
    "Map.Map.Map",
}

Works.id2IdxBinCache = {}
Works.id2IdxAccessInfo = {}      ---辅助生成访问代码

local function GenIdxDataID(type)
    local id = math.floor(idxAutoIndex + type * 10000)
    idxAutoIndex = idxAutoIndex + 1
    return id
end

local function EncodeIdxData(type, data)
    if type == TABLE_ID_ARRAY then
        return protobuf.encode("table_id_array", data)
    elseif type == TABLE_STRING_ID_ARRAY then
        return protobuf.encode("table_string_id_array", data)
    elseif type == TABLE_COMPLEX_ID_MAP then
        return protobuf.encode("table_complex_id_map", data)
    elseif type == TABLE_SINGLE_ID_MAP then
        return protobuf.encode("table_single_id_map", data)
    elseif type == TABLE_COLLECT_ID_INT_MAP then
        return protobuf.encode("table_collect_id_int_map", data)
    elseif type == TABLE_COLLECT_ID_INT_MAP_NEST1 then
        return protobuf.encode("table_collect_id_int_map_nest1", data)
    elseif type == TABLE_COLLECT_ID_INT_MAP_NEST2 then
        return protobuf.encode("table_collect_id_int_map_nest2", data)
    elseif type == TABLE_COLLECT_ID_STR_MAP then
        return protobuf.encode("table_collect_id_str_map", data)
    elseif type == TABLE_COLLECT_ID_STR_MAP_NEST1 then
        return protobuf.encode("table_collect_id_str_map_nest1", data)
    elseif type == TABLE_COLLECT_ID_STR_MAP_NEST2 then
        return protobuf.encode("table_collect_id_str_map_nest2", data)
    end
end

local function EncodeAndRecordIdxData(type, data, info)
    local id = GenIdxDataID(type)
    local bin = EncodeIdxData(type, data)
    Works.id2IdxBinCache[id] = bin
    if info ~= nil then
        Works.id2IdxAccessInfo[id] = info
    end
    return id
end
----endregion

local IdxWriteCSharpCode = false
local COLLECTOR_TABS = { "\t\t\t", "\t\t\t\t", "\t\t\t\t\t", "\t\t\t\t\t\t", "\t\t\t\t\t\t\t", "\t\t\t\t\t\t\t" }

--- 写出聚合信息
---@param file Sheet.COutFile
---@param collector Sheet.CSheetCollector
---@param KeyIsIntOrString string @索引表的Idx的Key基础类型是否是int，或者是string
local function WriteCollectorAndRecordBin(file, collector, KeyIsIntOrString)
    local fields = collector.fields;
    local fieldCount = #fields;
    local datas = collector.list;

    --region 组织记录嵌套table
    ---目前导出二进制数据块最多支持3层嵌套，再多就裂了，另外超过3层也过于离谱，需要表格设计者审视下表格结构的设计  by linh
    if fieldCount > 3 then
        ToolLog("表格[%s]的聚合字段层级超过3层，需要表格设计者审视下表格结构的设计", file.name)
        return;
    end
    --endregion

    local values = {};
    if datas[1] == nil then
        return ;
    end

	-- 为了递进式写出数据
    local firstRun = false;

    --region 组织记录嵌套table
    local rootNestMap = {}
    rootNestMap.map = {}
    local curNestmap = rootNestMap.map      ---当前要记录的数据块所在的嵌套层
    --endregion

    for _, data in ipairs(datas) do
        for fIdx = 1, fieldCount - 1 do
            local value = fields[fIdx]:GetParsedValue(data.recIdx, GROUP_NAME);
            -- 遇到不一样的就开始收纳，写出新的key
            if value ~= values[fIdx] then
                --region 输出CSharp代码
                if IdxWriteCSharpCode then
                    if firstRun then
                        -- 第一次比较不收回
                        for toFIdx = fieldCount, fIdx + 1, -1 do
                            file:Out(COLLECTOR_TABS[toFIdx - 1], "},\r\n");
                        end
                    else
                        firstRun = true;
                    end
                end
                --endregion

                values[fIdx] = value;

                --region 输出CSharp代码
                ---输出内容：—— 第一层嵌套
                --- [x] = new Dictionary<int, new Dictionary<int, .... List<int>...>{
                if IdxWriteCSharpCode then
                    file:Out(COLLECTOR_TABS[fIdx], "[", value, "] = new "); -- 旧
                    for dIdx = fIdx, fieldCount - 1 do
                        file:Out("Dictionary<int, ");
                        if dIdx == fieldCount - 1 then
                            file:Out("List<int>");
                            for dIdx = fIdx, fieldCount - 1 do
                                file:Out(">");
                            end
                            file:Out("\r\n", COLLECTOR_TABS[fIdx], "{\r\n");
                        end
                    end
                end
                --endregion

                --region 组织记录嵌套table
                local nestMap1 = {}
                curNestmap[value] = {map = nestMap1}
                curNestmap = nestMap1
                local circleNestMap = nestMap1
                --endregion

                for toFIdx = fIdx + 1, fieldCount - 1 do
                    value = fields[toFIdx]:GetParsedValue(data.recIdx, GROUP_NAME);
                    values[toFIdx] = value;

                    --region 组织记录嵌套table
                    local nestMapX = {}
                    circleNestMap[value] = {map = nestMapX}
                    circleNestMap = nestMapX
                    curNestmap = nestMapX
                    --endregion

                    --region 输出CSharp代码
                    ---输出内容：—— 第二层到第N层嵌套
                    --- [x] = new Dictionary<int, new Dictionary<int, ..(比上面的少一层嵌套).. List<int>>{
                    ---     [x] = new Dictionary<int, new Dictionary<int, ..(比上面的再少一层嵌套).. List<int>>{
                    --- ····
                    if IdxWriteCSharpCode then
                        file:Out(COLLECTOR_TABS[toFIdx], "[", value, "] = new ");
                        for dIdx = toFIdx, fieldCount - 1 do
                            file:Out("Dictionary<int, ");
                            if dIdx == fieldCount - 1 then
                                file:Out("List<int>");
                                for dIdx = toFIdx, fieldCount - 1 do
                                    file:Out(">");
                                end
                            end
                        end
                        file:Out("\r\n", COLLECTOR_TABS[toFIdx], "{\r\n");
                    end
                    --endregion
                end
                break;
            end
        end
        local v = fields[fieldCount]:GetParsedValue(data.recIdx, GROUP_NAME);

        --region 输出CSharp代码
        ---输出内容： —— 最后一层嵌套
        --- {x, new List<int>(){1,2,3,4,5,46,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20}},
        if IdxWriteCSharpCode then
            if type(v) == "string" and v:sub(1,1) ~= "\"" then
                v = "\"" .. v .. "\"";
            end
            file:Out(COLLECTOR_TABS[fieldCount], "{", v, ", new List<int>(){ ",
                    data.ids, ","
            , "}},\r\n");
        end
        --endregion

        --region 组织记录嵌套table
        curNestmap[v] = {array = data.ids}
        -- if data.ids == nil then
        --     print("Error: ", v, " , Value is nil")
        -- end
        -- for k,v in pairs(data.ids) do
        --     if v == nil then
        --         print("Error: ", k, " , Value is nil")
        --     end
        -- end

        --endregion
    end

    --region 输出CSharp代码
    if IdxWriteCSharpCode then
        if firstRun then
            for fIdx = fieldCount - 1, 1, -1 do
                file:Out(COLLECTOR_TABS[fIdx], "},\r\n");
            end
        end
    end
    --endregion

    --region 组织记录嵌套table
    local targetPBType = -1
    if KeyIsIntOrString == "int" then
        if fieldCount == 1 then
            targetPBType = TABLE_COLLECT_ID_INT_MAP
        elseif fieldCount == 2 then
            targetPBType = TABLE_COLLECT_ID_INT_MAP_NEST1
        elseif fieldCount == 3 then
            targetPBType = TABLE_COLLECT_ID_INT_MAP_NEST2
        end
    elseif KeyIsIntOrString == "string" then
        if fieldCount == 1 then
            targetPBType = TABLE_COLLECT_ID_STR_MAP
        elseif fieldCount == 2 then
            targetPBType = TABLE_COLLECT_ID_STR_MAP_NEST1
        elseif fieldCount == 3 then
            targetPBType = TABLE_COLLECT_ID_STR_MAP_NEST2
        end
    end
    if targetPBType ~= -1 then
        -- print("-------------------- ", table_idx_type_str[targetPBStruct])
        -- ----- 测试打印
        -- local layer = 1
        -- for k,v in pairs(rootNestMap) do
        --     if v.map ~= nil then
        --         print("Layer: ", layer, "Key: ", k)
        --         layer = layer + 1
        --         for k1,v1 in pairs(v.map) do
        --             if v1.map ~= nil then
        --                 print(">> Layer: ", layer, "Key: ", k1)
        --                 layer = layer + 1
        --                 for k2,v2 in pairs(v1.map) do
        --                     local array = v2.array
        --                     print(">> >> Layer: ", layer, "Key: ", k2, "array: ", array and #array or 0)
        --                 end
        --             else
        --                 local array = v1.array
        --                 print(">> Layer: ", layer, "Key: ", k1, "array: ", array and #array or 0)
        --             end
        --         end
        --     else
        --         local array = v.array
        --         print("Layer: ", layer, "Key: ", k, "array: ", array and #array or 0)
        --     end
        -- end

        local id = EncodeAndRecordIdxData(targetPBType, rootNestMap)
        return id, targetPBType
    end
    --endregion
end

---检查表格并收集表格数据
local function CheckAndCollect()
    local checker = LTC.CreateCheckSet();
    tableCollectCursor = 0
    -- 遍历所有表
    local sheets = mgr:GetSheets(GROUP_NAME);
    for _, tb in ipairs(sheets) do
        ---check table
        ---@type Sheet.CSheet
        local failTb = checker.Add(tb:GetGroupCode(GROUP_NAME), tb);
        if failTb then
            ToolLog("%s: 表[%s]配置的客户端导出名[%s]与\n%s: 表[%s]重复", tb.fileName, tb.name, tb:GetGroupCode(GROUP_NAME), failTb.fileName, failTb.name);
            return false;
        end
        ---collect table data
        local no_err, message = pcall( function()
            if not CollectTableData(tb) then
                ToolLog("收集表格[%s]的数据失败！", tb.fileName)
                return false;
            end
        end )

        if no_err == false then
            ToolLog("收集表格[%s]:[%s]的数据失败！错误信息:[%s] ", tb.fileName, tb.name,message)
            return false;
        end
    end
    return true;
end

local function WriteExtTable()
    local GROUP_NAME = "CS"
    -- 遍历所有表
    local sheets = mgr:GetSheets(GROUP_NAME);
    --ID相关
    local tidPath = PATH.DIR_CSHARP_OUTPUT .. "TbExt.cs";
    local tidFile = mgr:CreateOutFile(tidPath);
    -- 写出文件头
    tidFile:Out("// file generator by Sheet tool\r\n");
    tidFile:Out("using System.Collections.Generic;\r\n");
    tidFile:Out("namespace Table.Data \r\n{\r\n");
    tidFile:Out("\tpublic partial class TbExt\r\n\t{\r\n");
    for _, tb in ipairs(sheets) do
        local HasCsharp = tb:GetGroupCode("CS") ~= nil
        if HasCsharp then
            local protoName = Works.CamelFormat(tb:GetGroupCode(GROUP_NAME));
            tidFile:Out("\t\tpublic static Dictionary<int, Dictionary<string, object>> ", protoName, " = new Dictionary<int, Dictionary<string, object>>()\r\n\t\t{\r\n");
            for recIdx = 1, tb.recCount do
                local isWrite = false
                
                ---@type Sheet.CField[]
                local ext = tb:GetRecExtFields(recIdx)
                --处理扩展字段
                for _, field in ipairs(ext) do
                    -- if fieldV == nil then
                        -- print("nil: ",field.name, field.type, field.typeName, field.valueType, field.customTypeName)
                    -- end
                    local fieldV = field:GetParsedValue(recIdx, GROUP_NAME, false);
                    if fieldV ~= nil and fieldV ~= "" then
                        if not isWrite then
                            isWrite = true
                            local id = tb:GetRecID(recIdx)
                            tidFile:Out("\t\t\t[", id, "] = new Dictionary<string, object>()\r\n\t\t\t{\r\n");
                        end
                        tidFile:Out("\t\t\t\t[\"", field.code, "\"] = ", fieldV, ",\r\n");
                    end
                end
                if isWrite then
                    tidFile:Out("\t\t\t},\r\n");
                end
            end
            tidFile:Out("\t\t};\r\n");
        end
    end

    tidFile:Out("\t}\r\n");
    tidFile:Out("}");
    -- 关闭文件
    if not mgr:CloseOutFile(tidFile, true) then
        return false;
    end
    return true
end

--- 写出到索引文件
---@param file Sheet.COutFile
---@param tb Sheet.CSheet
local function WriteToIdxCodeFile(file, tb)
    --ToolLog("WriteToIdxCodeFile"..tb.name)
    -- 收集要用的列号，名字列不收集，如果有key则id列也不收集,CodeName列也不收集
    ---@type (Sheet.CField|LuaField)[]
    local allEnumFields = {};
    for _, f in ipairs(tb:GetExportRefEnumFields(GROUP_NAME)) do
        table.insert(allEnumFields, f);
    end
    for _, f in ipairs(tb:GetExtEnumFields(GROUP_NAME)) do
        table.insert(allEnumFields, f);
    end

    local idList = tb:HasGroup("IDList") and tb:GetIdList() or nil;
    local maxId = tb:HasGroup("MaxID") and tb:GetMaxId() or nil;
    local hasCodeName = tb.codeNameField ~= nil and tb.codeNameField:HasGroup(GROUP_NAME) and #tb.codeNameField._CodeName.list > 0;
    local groupCollectors = tb:GetCollectors(GROUP_NAME);
    local groupIndices = tb:GetIndices(GROUP_NAME);

    local hasEnum = false;
    for _, field in ipairs(allEnumFields) do
        for _, enum in ipairs(field.enums) do
            if enum.code ~= "" then  -- 有code才要导出
                hasEnum = true;
                break;
            end
        end
        if hasEnum then break; end
    end

    -- 没有可以写出的数据，不进行写出
    if not (idList or maxId or hasCodeName or groupCollectors or groupIndices or hasEnum) then
        return true;
    end

    --写出头
    file:Out("\t\t// from ", tb.fileName, "\r\n")
    local code = tb:GetGroupCode(GROUP_NAME);

    --region idx_导出ID列表
    if idList ~= nil then
        local id = EncodeAndRecordIdxData(TABLE_ID_ARRAY, {array = idList}, {name = code})
        file:Out("\t\tpublic static int[] Get", code, "IDList()\r\n\t\t{\r\n");
        file:Out("\t\t\tvar data = _idxCache.GetTableIdArray(", id, ");\n");
        file:Out("\t\t\tif (data != null) return data.Array;\n");
        file:Out("\t\t\t", "return null", ";");
        file:Out("\r\n\t\t}\r\n\r\n");
    end
    --最大ID还是有必要输出到CSharp
    if maxId ~= nil then
        file:Out("\t\tpublic const int ", code, "MaxId = ", maxId, ";\r\n")
    end
    --endregion

    --region idx_聚合相关
    if groupCollectors then
        --ToolLog("groupCollectors start")
        for _, collector in ipairs(groupCollectors) do
            local codesUpper = {};
            local codes = {};
            local names = {};
            local fieldCount = #collector.fields;
            for i, field in ipairs(collector.fields) do
                codesUpper[i] = field.code:upperFirst();
                codes[i] = field.code;
                names[i] = field.name;
            end

            -- local tbName = "Tb.".. code .. "IDListBy".. table.concat(codesUpper, "");
            local tbName = code .. "IDListBy".. table.concat(codesUpper, "");

            -- 需要判断key 是不是 string
            local keyTypeName = "int"
            local tableIdxDataType = TABLE_ID_ARRAY
            if fieldCount > 0 then
                if collector.fields[1].type == Sheet.EFT_String
                    or collector.fields[1].type == Sheet.EFT_Custom then
                    keyTypeName = "string"
                    tableIdxDataType = TABLE_STRING_ID_ARRAY
                end
            end

            -- file:Out("\t\t// ", tb.name, " 聚合信息：" , names, "+", "\r\n");
            local datas = collector.list;
            local fields = collector.fields;

            local tempArray = {}
            for _, data in ipairs(datas) do
                local v = fields[fieldCount]:GetParsedValue(data.recIdx, GROUP_NAME);
                tempArray[#tempArray+1] = v
            end
            local id = EncodeAndRecordIdxData(tableIdxDataType, {array = tempArray}, {name = tbName})

            -- 生成一下类型列表
            --ToolLog(" %s fieldCount:%d", tb.name, fieldCount);
            if fieldCount == 1 then
                if keyTypeName == "int" then
                    file:Out(string.format("\t\tpublic static %s[] Get%sKeyListIn%s()\r\n\t\t{\r\n",
                        keyTypeName, table.concat(codesUpper, ""), code, keyTypeName));
                    file:Out("\t\t\tvar data = _idxCache.GetTableIdArray(", id, ");\n");
                elseif keyTypeName == "string" then
                    file:Out(string.format("\t\tpublic static List<%s> Get%sKeyListIn%s()\r\n\t\t{\r\n",
                    keyTypeName, table.concat(codesUpper, ""), code, keyTypeName));
                    file:Out("\t\t\tvar data = _idxCache.GetTableStringIdArray(", id, ");\n");
                end
                file:Out("\t\t\tif (data != null) return data.Array;\n");
                file:Out("\t\t\t", "return null", ";");
                file:Out("\r\n\t\t}\r\n")
            else
                --ToolLog("生成数组定义啦");
            end

            local id, pbType = WriteCollectorAndRecordBin(file, collector, keyTypeName)
            
            -- -- if IdxWriteCSharpCode then
            --     --- C# 依然定义一个内部类
            --     local className = code.."IDListBy"..table.concat(codesUpper, "")
            --     if fieldCount == 1 then
            --         file:Out("\t\tpublic static Dictionary<"..keyTypeName..", List<int>> Get"..className..'()\r\n\t\t{\r\n')
            --         -- file:Out("\t\t"
            --     elseif fieldCount == 2 then
            --         -- 临时支持2个
            --         local strTypeDef = string.format("Dictionary<%s, Dictionary<%s, List<int>>>", keyTypeName, keyTypeName);
            --         local strDef = string.format("\t\tpublic static %s Get%s()  {\r\n", strTypeDef, className, strTypeDef)
            --         file:Out(strDef)
            --     elseif fieldCount == 3 then
            --         -- 临时支持3个
            --         local strTypeDef = string.format("Dictionary<%s, Dictionary<%s, Dictionary<%s, List<int>>>>", keyTypeName, keyTypeName, keyTypeName);
            --         local strDef = string.format("\t\tpublic static %s Get%s()  {\r\n", strTypeDef, className, strTypeDef)
            --         file:Out(strDef)
            --     end
            -- -- end
            
            -- file:Out("\t\t\treturn null;\n");
            -- file:Out("\t\t}\r\n");

            ---生成CSharp访问函数
            -- file:Out("\t\t// 通过 ",names, "+" ," 获取", tb.name, "的ID列表\r\n");
            -- for fIdx = 1, fieldCount do
            --     file:Out("\t\t// @param ", codesUpper[fIdx], " ", collector.fields[fIdx]:GetTypeStr(GROUP_NAME), " @", names[fIdx], "\r\n");
            -- end
            -- file:Out("\t\t// @return number[] | nil\r\n");
            --file:Out("function Tb.Get", code, "IDListBy", codesUpper, "", "(", codesUpper, ", ",")\r\n");
            -- ↓ 这一步有问题

            if fieldCount == 1 then
                --file:Out("\treturn ", tbName, "[", codesUpper[1], "];\r\n");
                file:Out("\t\tpublic static int[] Get", code, "IDListBy", codesUpper, "", "("..keyTypeName.." ", codesUpper, ", ",")\r\n\t\t{\r\n");
                -- local strFun = string.format("\t\t\treturn %s.TryGetValue(%s, out var result) ? result : null ; ", tbName, codesUpper[1])
                -- file:Out(strFun) 
                if id ~= nil then       --有可能出现旧表无任何内容可导出
                    file:Out("\t\t\tvar data = _idxCache.Get", table_idx_type_str[pbType], "(", id, ");\n");
                    file:Out("\t\t\tif (data != null) return data.", table_idx_type_nest_count[pbType], "[", codesUpper[1], "].Array;\n");
                end
                file:Out("\t\t\t", "return null", ";");
            else
                local byWhat = ""
                local paramList = ""
                for w=1,#codesUpper do
                    byWhat = byWhat..codesUpper[w]
                    if w > 1  then
                        paramList = paramList..", "
                    end
                    paramList = paramList..keyTypeName.." "..codesUpper[w]
                end
                paramList = "("..paramList..")"

                file:Out("\t\tpublic static int[] Get", code, "IDListBy", byWhat,paramList,"{\r\n");

                if id ~= nil then       --有可能出现旧表无任何内容可导出
                    file:Out("\t\t\tvar data = _idxCache.Get", table_idx_type_str[pbType], "(", id, ");\n");
                    file:Out("\t\t\tif(data == null) return null;\r\n");
                    -- 这边需要处理数组
                    for innerIndex = 1, fieldCount do
                        local findContainerName;
                        local outValue = ""
                        if innerIndex == 1 then
                            findContainerName = "data"
                            outValue = "data1"
                        else
                            findContainerName = "data"..(innerIndex-1)
                            outValue = "data"..innerIndex
                        end
                        local strCodeifBlock = string.format("\t\t\tif(%s.Map.TryGetValue(%s, out var %s) == false) return null;\r\n",findContainerName, codesUpper[innerIndex], outValue)
                        file:Out(strCodeifBlock);    
                        -- local strCodeifBlock = string.format("\t\t\tif(%s.TryGetValue(%s, out var %s) == false) { return null; }\r\n",findContainerName, codesUpper[innerIndex], outValue)
                        -- file:Out(strCodeifBlock);
                    end
                    file:Out("\t\t\treturn data"..fieldCount..".Array;")
                else
                    file:Out("\t\t\t", "return null", ";");
                end
            end
            
            file:Out("\r\n\t\t}\r\n\r\n");
        end
        --ToolLog("groupCollectors end")
    end
    --endregion

    --region idx_索引（复合索引和单一索引）
    if groupIndices then
        --ToolLog("groupIndices start")
        for _, index in ipairs(groupIndices) do
            local codesUpper = {};
            local codes = {};
            local names = {};
            local fieldCount = #index.fields;
            for i, field in ipairs(index.fields) do
                codesUpper[i] = field.code:upperFirst();
                codes[i] = field.code;
                names[i] = field.name;
            end

            local tbName = code .. "IDBy".. table.concat(codesUpper, "");

            -- file:Out("\t\t// ", tb.name, " 索引信息：" , names, "+", "\r\n");
            -- file:Out(tbName, " = {\r\n");

            -- 一个私有对象 这个对象可能是 Dictionary<int, int>  或者 Dictionary<string, int>
            local typeName = "int"
            local tableIdxDataType = TABLE_SINGLE_ID_MAP
            if fieldCount > 1 then
                typeName = "string"
                tableIdxDataType = TABLE_COMPLEX_ID_MAP
            end

            -- local sf = string.format
            -- file:Out(sf("\t\tprivate static Dictionary<%s, int> %s = new Dictionary<%s, int>()\r\n\t\t{\r\n", typeName, tbName, typeName))

            local values = {};
            local map = {};
            for recIdx = 1, tb.recCount do
                mgr:GetValue(recIdx, index.fields, values);
                if fieldCount > 1 then
                    local tempValue = table.concat(values, "-")
                    map[tempValue] = tb:GetRecID(recIdx)
                    -- file:Out("\t\t\t[\"", values, "-", "\"] = ", tb:GetRecID(recIdx),  ",\r\n");
                else
                    map[values[1]] = tb:GetRecID(recIdx)
                    -- file:Out("\t\t\t[", values[1], "] = ", tb:GetRecID(recIdx),  ",\r\n");
                end
            end
            -- file:Out("\t\t};\r\n");

            local id = EncodeAndRecordIdxData(tableIdxDataType, {map=map})
            
            file:Out("\t\t// 通过 ",names, "+" ," 获取", tb.name, "的ID， 不存在则返回0\r\n");
            for fIdx = 1, fieldCount do
                file:Out("\t\t// @param ", codesUpper[fIdx], " ", index.fields[fIdx]:GetTypeStr(GROUP_NAME), " @", names[fIdx], "\r\n");
            end
            file:Out("\t\t// @return number | 0 \r\n");
            file:Out("\t\tpublic static int Get", code, "IDBy", codesUpper, "", "(int ", codesUpper, ", int ",")\r\n\t\t{\r\n");
            file:Out("\t\t\tvar data = _idxCache.Get", table_idx_type_str[tableIdxDataType], "(", id, ");\n");
            file:Out("\t\t\tif (data != null)\n");
            if fieldCount > 1 then
                file:Out("\t\t\t\treturn data.Map.TryGetValue(", codesUpper, "+\"-\"+", ", out var result) == true ? result : 0;\r\n");
                -- file:Out("\t\t\treturn ", tbName, ".TryGetValue(");
                -- -- 这边需要因为是数组拼接字符串
                -- file:Out(codesUpper, "+\"-\"+", ", out var result) == true ? result : 0;\r\n");
            else
                file:Out("\t\t\t\treturn data.Map.TryGetValue(", codesUpper[1], ", out var result) == true ? result : 0;\r\n");
                -- file:Out("\t\t\treturn ", tbName, ".TryGetValue(", codesUpper[1], ", out var result) == true ? result : 0;\r\n");
            end
            file:Out("\t\t\treturn 0;\n");
            file:Out("\t\t}\r\n");
        end
        --ToolLog("groupIndices end")
    end
    --endregion

    -- 写出代码名
    if hasCodeName then
        --ToolLog("hasCodeName start")
        file:Out('\t\t// 代码名\r\n');
        --file:Out('---@class Tb.', code, 'Code\r\n');
        --file:Out('Tb.', code, 'Code = {\r\n');
        -- 定义一个内部类
        local className = code.."Code"
        file:Out("\t\tpublic class ", className, '\r\n\t\t{\r\n')

        -- 有名字导名字为注释
        if tb.nameField == nil then
            for _, obj in ipairs(tb.codeNameField._CodeName.list) do
                if(CheckSpecial(tb, obj.recIdx)) then
                    file:Out("\t\t\tpublic const int ", obj.code, " = ", obj.id, ";\r\n");
                end
            end
        else
            for _, obj in ipairs(tb.codeNameField._CodeName.list) do
                if(CheckSpecial(tb, obj.recIdx)) then
                    file:Out("\t\t\t// ", obj.name, "\r\n",
                    "\t\t\tpublic const int ", obj.code, " = ", obj.id, ";\r\n");
                end
            end
        end
        file:Out('\t\t};\r\n'); -- 内部类声明完, 准备给一个静态变量
        --ToolLog("hasCodeName end")
    end

    if hasEnum then
        --ToolLog("hasEnum start")
        -- file:Out("---@class Tb.", code, "Enum\r\n");
        --file:Out("Tb.", code, "Enum = {\r\n");
        -- 定义一个内部类
        local className = code.."Enum"
        file:Out("\t\tpublic class ", className, '\r\n\t\t{\r\n')
        for _, field in ipairs(allEnumFields) do
            for _, enum in ipairs(field.enums) do
                if enum.code ~= "" then
                    file:Out("\t\t\t// ", field.name, ":", enum.name, "\r\n")
                    file:Out("\t\t\tpublic const int ", enum.code, " = ", enum.value, ";\r\n")
                end
            end
        end
        file:Out("\t\t}\r\n\r\n"); -- 内部类声明完, 准备给一个静态变量

        --ToolLog("hasEnum end")
    end
    return true;
end

---导出IdxCodeTable
local function WriteIdxCodeTable()
    local GROUP_NAME = "CS"
    -- 遍历所有表
    local sheets = mgr:GetSheets(GROUP_NAME);
    --ID相关
    local tidPath = PATH.DIR_CSHARP_OUTPUT .. "IdxCodeTable.cs";
    local tidFile = mgr:CreateOutFile(tidPath);
    -- 写出文件头
    tidFile:Out("// file generator by Sheet tool\r\n");
    tidFile:Out("using System.Collections.Generic;\r\n");
    tidFile:Out("namespace Table.Data \r\n{\r\n");
    tidFile:Out("\tpublic partial class Tb\r\n\t{\r\n");

    tidFile:Out("\t\tstatic ITableIdxCache _idxCache;\n\n");
    tidFile:Out("\t\tpublic static void InitIdxCache(ITableIdxCache idxCache)\n\t\t{\n");
    tidFile:Out("\t\t\t_idxCache = idxCache;\n\t\t}\n");

    for _, tb in ipairs(sheets) do
        local HasCsharp = tb:GetGroupCode("CS") ~= nil
        if HasCsharp then
            if tb:HasGroup("LimitID") then
                local maxNumber = tb:GetGroupCode("LimitID")
                local tempMaxId = tb:GetMaxId() or 0
                if maxNumber ~= nil and maxNumber ~= "" and tempMaxId > tonumber(maxNumber) then
                    ToolLog("Error====>>配置超出最大Id, 表名<<==>>[%s]", tb.name)
                    return false;
                end
            end
            -- 写入Idx相关的文件
            if not WriteToIdxCodeFile(tidFile, tb) then
                return false;
            end
        end
    end

    tidFile:Out("}\r\n}");
    -- 关闭文件
    if not mgr:CloseOutFile(tidFile, true) then
        return false;
    end

    return true
end

--- 将表格数据导出成一个一个pb二进制文件
function Works.ExportProtobufBinary()
    ToolLog("========导出表格数据为pb二进制文件========");
    ---加载所有proto定义
    if not loadProtoData() then
        return false;
    end
    ToolLog("加载表结构proto成功...");

    if not CheckAndCollect() then
        return false;
    end
    ToolLog("检查并收集表格数据成功...")

    if not WriteTableBin() then
        return false;
    end
    ToolLog("导出表格二进制数据成功...")

    if not WriteGenericFunTableDeclare(PATH.PATH_CSHARP_TABLE_FUNC_DEF, funCollect) then
        return false;
    end
    ToolLog("导出全局自定义C#函数泛型声明成功...")

    if not WriteGlobalFuncTable(PATH.PATH_CSHARP_TABLE_FUNC_GEN, funCsUse) then
         return false;
     end
    ToolLog("导出全局自定义C#函数成功...")

    if not WriteIdxCodeTable() then
        return false;
    end
    ToolLog("导出表格索引文件成功...")

    if not WriteTableIdxBin() then
        return false;
    end
    ToolLog("导出表格索引二进制文件成功...")

    ToolLog("========导出表格数据为pb二进制文件完成========");
    return true;
end

