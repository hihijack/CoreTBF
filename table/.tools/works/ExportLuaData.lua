--- Lua数据脚出脚本

local GROUP_NAME = "C";
local SPLIT_SIZE = 1000;---分割子表大小
local DEFAULT_SPLIT_REC_COUNT = 1000; ---默认分割行数，表格行数超过即默认分表，
local SplitGroup = "Split";
local ExportNameGroup = "EXPORT_NAME";

--- 字段导出客服端，判断表格是否为空格
---@param field Sheet.CField
---@param value string
---@param recIdx number
---@return boolean
local function FieldExportLuaIsEmpty(field, value, recIdx)
    if value == nil then
        return true;
        --数组
    elseif value == "" then
        return field.isArray or field.type == Sheet.EFT_Custom or field.IsEmpty(field, recIdx);
        --自定义格式
    elseif value == "[]" then
        return field.isArray;
    elseif field.type == Sheet.EFT_Custom and field.customTypeName == "Fun" and value == "nil" then
        return true;
    else
        return field.IsEmpty(field, recIdx)
    end
end

--- 计算默认值数组
---@param tb Sheet.CSheet
---@param fields Sheet.CField[]
---@return table<number, string>
local function CalculateDefaultsArray(tb, fields)
    local defaults = {}
    for fIdx, field in ipairs(fields) do
        -- 直接使用类型的默认值
        if field.isArray then
            defaults[fIdx] = "{}"
        elseif field.type == Sheet.EFT_Int or field.type == Sheet.EFT_Float or field.type == Sheet.EFT_Hex or field.type == Sheet.EFT_RelID then
            defaults[fIdx] = "0"
        elseif field.type == Sheet.EFT_String then
            defaults[fIdx] = '""'
        elseif field.type == Sheet.EFT_Bool then
            defaults[fIdx] = "false"
        elseif field.type == Sheet.EFT_Enum or field.type == Sheet.EFT_EnumBit then
            defaults[fIdx] = "0"
        elseif field.type == Sheet.EFT_Custom then
            local defaultV = CustomType[field.customTypeName].DefaultValue;
            if defaultV ~= nil and defaultV.C ~= nil then
                defaults[fIdx] = defaultV.C;
            else
                defaults[fIdx] = "nil"
            end
        else
            defaults[fIdx] = "nil"
        end
    end
    return defaults
end

--- 写出到文件
---@param tb Sheet.CSheet
---@param path string
local function WriteDataFile(tb, path)
    ---@type Sheet.CField[]
    local fields = tb:GetExportFields(GROUP_NAME, tb.nameField and tb:HasGroup(ExportNameGroup));
    ---@type Sheet.CField[]
    local funcFields = tb:GetExportRefFuncFields(GROUP_NAME);
    ---@type LuaField[]
    local extFields = tb:GetExtFields(GROUP_NAME);
    ---@type table<LuaField, number>
    local extIndex2Fields = {};
    if extFields and #extFields > 0 then
        for i,v in ipairs(extFields) do
            extIndex2Fields[v] = i
        end
    end

    local code = tb:GetGroupCode(GROUP_NAME);
    -- 有收集到数据就写到文件里
    local file = mgr:CreateOutFile(path);
    local hasData = false;
    
    -- 始终按照分表逻辑处理（即使只有一张表）
    local splitSize = SPLIT_SIZE
    if tb:HasGroup(SplitGroup) then
        local s = tonumber(tb:GetGroupCode(SplitGroup))
        if s and s > 0 then splitSize = s end
    end
    -- 如果没有强制分表且数量少，则视作单张分表
    local isExplicitSplit = tb:HasGroup(SplitGroup) or tb.recCount > DEFAULT_SPLIT_REC_COUNT
    if not isExplicitSplit then
        splitSize = tb.recCount + 1
    end

    -- 写出文件头
    file:OutLuaHeader(tb);

    -- 计算默认值
    local defaults = CalculateDefaultsArray(tb, fields)

    -- 1. 写出类定义
    if #fields > 0 then
        file:Out("---@class Tb.", code, "\r\n");
        for _, field in ipairs(fields) do
            local typeStr = field:GetTypeStr(GROUP_NAME);
            if field.isArray then typeStr = typeStr .. "[]" end
            file:Out("---@field public ", field.code, " ", typeStr, "  @", field.name:gsub("\n", ""), "\r\n");
        end
        -- 扩展字段定义
        for _, luaField in ipairs(extFields) do
            file:Out("---@field public ", luaField.code, " any @", luaField.name:gsub("\n", ""), "\r\n");
        end
        file:Out("\r\n");
    end

    -- 2. 定义主表
    file:Out("---@type table<number, Tb." .. code .. ">\r\n",
            'Tb.' .. code .. 'Table = {};\r\n');
    file:Out("\r\n");

    local totalChunks = math.ceil(tb.recCount / splitSize)
    if totalChunks < 1 then totalChunks = 1 end

    -- 6. keyList（无需排序了） (提前计算供预检查使用)
    local sortedRecList = {}
    --local allIdsAreNumber = true
    for i = 1, tb.recCount do
        local id = tb:GetRecID(i)
        --if type(id) ~= 'number' then allIdsAreNumber = false end
        sortedRecList[i] = {id = id, idx = i}
    end

    -- 预计算哪些分表是全空的
    local chunkEmptyMap = {}
    for chunkIdx = 1, totalChunks do
        local startIdx = 1 + splitSize * (chunkIdx - 1);
        local endIdx = math.min(splitSize * chunkIdx, tb.recCount)
        local isChunkEmpty = true
        
        for i = startIdx, endIdx do
            local recIdx = sortedRecList[i].idx
            local hasNonDefault = false
            
            for fIdx, field in ipairs(fields) do
                if fIdx > 1 then
                    local fieldV = field:GetParsedValue(recIdx, GROUP_NAME, true);
                    
                    if not FieldExportLuaIsEmpty(field, fieldV, recIdx) then
                        local defV = defaults[fIdx]
                        local isDefault = false
                        if defV ~= nil and fieldV == defV then isDefault = true end
                        if defV == nil and (fieldV == nil or fieldV == "nil") then isDefault = true end
                        if defV == "{}" and (fieldV == nil or fieldV == "" or fieldV == "[]" or fieldV == "{}") then isDefault = true end
                        if defV == '""' and (fieldV == nil or fieldV == "nil") then isDefault = true end
                        if field.type == Sheet.EFT_Custom and field.customTypeName == "LocString" and (fieldV == "0" or fieldV == 0) then isDefault = true end
                        
                        if not isDefault then
                            hasNonDefault = true
                            break
                        end
                    end
                end
            end

            --处理扩展字段
            if not hasNonDefault and extFields and #extFields > 0 then
                for _, luaField in ipairs(tb:GetRecExtFields(recIdx)) do
                    local fieldV = luaField:GetParsedValue(recIdx, GROUP_NAME, true);
                    if fieldV ~= nil and fieldV ~= "" then
                        hasNonDefault = true
                        break
                    end
                end
            end
            
            if hasNonDefault then
                isChunkEmpty = false
                break
            end
        end
        chunkEmptyMap[chunkIdx] = isChunkEmpty
    end

    -- 3. tbFuncMap
    file:Out("local tbFuncMap = {\r\n");
    for i = 1, totalChunks do
        if chunkEmptyMap[i] then
            local startIdx = 1 + splitSize * (i - 1);
            local endIdx = math.min(splitSize * i, tb.recCount)
            local count = endIdx - startIdx + 1
            if count < 0 then count = 0 end
            file:Out(string.format("\t[%d] = function() local t={}; for i=1,%d do t[i]={} end return t end,\r\n", i, count))
        else
            file:Out(string.format("\t[%d] = function() return Tb.%sTable_%d end,\r\n", i, code, i))
        end
    end
    file:Out("};\r\n\r\n");

    file:Out("local _m = setmetatable;\r\n");
    
    -- 4. defaults 数组
    file:Out("local defaults = {\r\n\t");
    for i, field in ipairs(fields) do
        local val = defaults[i]
        if val == nil then val = "nil" end
        file:Out(val, ", ")
    end
    -- 扩展字段定义
    for _, luaField in ipairs(extFields) do
        file:Out("nil", ", ")
    end
    file:Out("\r\n}\r\n");

    -- 5. keyName 映射
    file:Out("local keyName = {\r\n");
    local keyNameIndex = 1;
    for _, field in ipairs(fields) do
        file:Out(string.format("\t%s = %d,\r\n", field.code, keyNameIndex))
        keyNameIndex = keyNameIndex + 1;
    end
    -- 扩展字段定义
    for _, luaField in ipairs(extFields) do
        file:Out(string.format("\t%s = %d,\r\n", luaField.code, keyNameIndex))
        keyNameIndex = keyNameIndex + 1;
    end
    -- 暂不支持动态扩展字段的 keyName 映射，除非在这里预先分配
    file:Out("}\r\n\r\n");
    
    -- 函数定义
    if funcFields and #funcFields > 0 then
        for _, field in ipairs(funcFields) do
            local fIdx = tb._Func.funFieldIdx[field]
            local funcs = field._Func.getParsedFunctions(GROUP_NAME)
            if funcs then
                file:Out("Tb.", code, "Table_F", fIdx, " = {\r\n");
                for k, v in ipairs(funcs) do
                    file:Out("\t", v, ",\r\n");
                end
                file:Out("};\r\n\r\n");
            end
        end
    end

    -- 6. keyList（无需排序了）
    -- sortedRecList already calculated above
    --local sortedRecList = {}
    --local allIdsAreNumber = true
    --for i = 1, tb.recCount do
    --    local id = tb:GetRecID(i)
    --    --if type(id) ~= 'number' then allIdsAreNumber = false end
    --    sortedRecList[i] = {id = id, idx = i}
    --end
    -- if allIdsAreNumber and tb.recCount > 0 then
    --     table.sort(sortedRecList, function(a, b) return a.id < b.id end)
    -- end

    file:Out("---@private\r\n");
    file:Out("local keyList = {\r\n");
    for chunkIdx = 1, totalChunks do
        file:Out("\t{");
        local startIdx = 1 + splitSize * (chunkIdx - 1);
        local endIdx = math.min(splitSize * chunkIdx, tb.recCount)
        if tb.recCount == 0 then endIdx = 0 end 

        local isFirstId = true
        for i = startIdx, endIdx do
            local recInfo = sortedRecList[i]
            if not isFirstId then
                file:Out(",")
            end
            file:Out(recInfo.id)
            isFirstId = false
        end
        
        if chunkIdx < totalChunks then
            file:Out("},\r\n");
        else
            file:Out("}\r\n");
        end
    end
    file:Out("};\r\n\r\n");

    -- 7. 核心元表逻辑
    file:Out("local SplitTable = {};\r\n");
    file:Out("local mt = {\r\n");
    file:Out("\t---这个key是具体某个配置的key\r\n");
    file:Out("\t__index = function(tb, key)\r\n");
    file:Out("\t\t--如果是拿主key，直接在主表找不用找分表\r\n");
    file:Out("\t\tlocal keyIndex = tb[1]\r\n");
    file:Out("\t\tlocal tbIndex = tb[2]\r\n");
    file:Out("\t\tlocal tbKeyIndex = keyName[key]\r\n");
    file:Out("\t\tif tbKeyIndex == nil then\r\n");
    file:Out("\t\t\treturn nil\r\n");
    file:Out("\t\tend\r\n");
    file:Out("\t\tif tbKeyIndex == 1 then\r\n");
    file:Out("\t\t\treturn keyList[keyIndex][tbIndex]\r\n");
    file:Out("\t\tend\r\n");
    file:Out("\t\t--先看看是哪个分表\r\n");
    file:Out("\t\tlocal vs = rawget(SplitTable,keyIndex)\r\n");
    file:Out("\t\tif vs == nil then\r\n");
    file:Out("\t\t\tvs = tbFuncMap[keyIndex]()\r\n");
    file:Out("\t\t\trawset(SplitTable, keyIndex, vs)\r\n");
    file:Out("\t\tend\r\n");
    file:Out("\t\tlocal v1 = rawget(vs, tbIndex)\r\n");
    file:Out("\t\tlocal v = rawget(v1, tbKeyIndex)\r\n");
    file:Out("\t\tif v == nil then\r\n");
    file:Out("\t\t\tv = defaults[tbKeyIndex]\r\n");
    file:Out("\t\tend\r\n");
    file:Out("\t\treturn v\r\n");
    file:Out("\tend,\r\n");
    file:Out("\t__keyName = keyName\r\n");
    file:Out("}\r\n\r\n");

    -- 8. 初始化循环
    file:Out("for i, v in ipairs(keyList) do\r\n");
    file:Out("\tfor j, k in ipairs(v) do\r\n");
    file:Out("\t\t--i是第几个分表，j是对应分表的第几个下标索引\r\n");
    file:Out(string.format("\t\tTb.%sTable[k] = _m({i,j},mt)\r\n", code));
    file:Out("\tend\r\n");
    file:Out("end\r\n");

    -- 9. 生成分表文件
    for tableIdx = 1, totalChunks do
        if not chunkEmptyMap[tableIdx] then
            local startIdx = 1 + splitSize * (tableIdx - 1);
            local endIdx = math.min(splitSize * tableIdx, tb.recCount)

            -- 预处理：收集数据以提取公共值
            local chunkRows = {}
            local valueCounts = {}
            local hasLocText = false
            
            for i = startIdx, endIdx do
                local recIdx = sortedRecList[i].idx
                local rowData = { idx = i, fields = {} }
                local vIndex = 1
                
                for fIdx, field in ipairs(fields) do
                    vIndex = fIdx
                    if fIdx > 1 then
                        local fieldV = field:GetParsedValue(recIdx, GROUP_NAME, true);

                        -- optimization: replace Localize.Text with fn
                        if fieldV and string.find(fieldV, "Localize.Text") then
                            hasLocText = true
                            fieldV = string.gsub(fieldV, "Localize%.Text", "fn")
                        end
                        
                        if not FieldExportLuaIsEmpty(field, fieldV, recIdx) then
                            local defV = defaults[fIdx]
                            local isDefault = false
                            if defV ~= nil and fieldV == defV then isDefault = true end
                            if defV == nil and (fieldV == nil or fieldV == "nil") then isDefault = true end
                            if defV == "{}" and (fieldV == nil or fieldV == "" or fieldV == "[]" or fieldV == "{}") then isDefault = true end
                            if defV == '""' and (fieldV == nil or fieldV == "nil") then isDefault = true end
                            if field.type == Sheet.EFT_Custom and field.customTypeName == "LocString" and (fieldV == "0" or fieldV == 0) then isDefault = true end
                            if (field.type == Sheet.EFT_Float or field.type == Sheet.EFT_Int) and ((fieldV == "0" or fieldV == 0)) then isDefault = true end

                            if not isDefault then
                                rowData.fields[vIndex] = fieldV
                                valueCounts[fieldV] = (valueCounts[fieldV] or 0) + 1
                            end
                        end
                    end
                end

                --处理扩展字段
                if extFields and #extFields > 0 then
                    for _, luaField in ipairs(tb:GetRecExtFields(recIdx)) do
                        local fieldV = luaField:GetParsedValue(recIdx, GROUP_NAME, true);

                        -- optimization: replace Localize.Text with fn
                        if fieldV and string.find(fieldV, "Localize.Text") then
                            hasLocText = true
                            fieldV = string.gsub(fieldV, "Localize%.Text", "fn")
                        end

                        if fieldV ~= nil and fieldV ~= "" then
                            local extIndex = extIndex2Fields[luaField]
                            local finalIndex = vIndex + extIndex
                            rowData.fields[finalIndex] = fieldV
                            valueCounts[fieldV] = (valueCounts[fieldV] or 0) + 1
                        end
                    end
                end
                
                table.insert(chunkRows, rowData)
            end

            local splitTableFile = mgr:CreateOutFile(PATH.DIR_LUA_TBD_CODE .. code .. 'Table_' .. tableIdx .. '.lua.txt');
            splitTableFile:Out("-- from ", tb.fileName, " [", tb.filePages[tb.fileName], "][","]\r\n");

            if hasLocText then
                splitTableFile:Out("local fn = Localize.Text\r\n");
            end
            
            -- 函数表映射

            if funcFields and #funcFields > 0 then
                for _, f in ipairs(funcFields) do
                    local funcs = f._Func.getParsedFunctions(GROUP_NAME)
                    if funcs then
                        splitTableFile:Out("local f", tb._Func.funFieldIdx[f], " = ","Tb." .. code .. "Table_F", tb._Func.funFieldIdx[f],";\r\n");
                    end
                end
            end

            -- 分析并提取公共值 (分类处理)
            local extractedMap = {}
            local typeGroups = {
                s = { prefix = "_s", list = {} }, -- Strings
                t = { prefix = "_t", list = {} }, -- Tables
                o = { prefix = "_o", list = {} }, -- Others
            }
            
            for val, count in pairs(valueCounts) do
                if count > 1 then
                    -- 确保 val 是字符串类型，以便计算长度和截取字符
                    -- 这里的 val 本身就是准备写入 Lua 文件的源码字符串（如 '"abc"', '{1,2}', '123' 等）
                    -- 但 valueCounts 的 key 可能是数字类型（如果 GetParsedValue 返回了数字）
                    local valStr = tostring(val)
                    local valLen = #valStr
                    
                    local usageCost = 6 
                    local saved = count * valLen - (valLen + 1 + count * usageCost)
                    
                    if saved > 0 then
                        local firstChar = string.sub(valStr, 1, 1)
                        local target = typeGroups.o.list
                        if firstChar == '"' or firstChar == "'" then
                            target = typeGroups.s.list
                        elseif firstChar == '{' then
                            target = typeGroups.t.list
                        end
                        table.insert(target, {val = val, count = count, saved = saved})
                    end
                end
            end
            
            -- 按类型分别生成定义
            local orderedTypes = {'s', 't', 'o'}
            local hasAnyExtract = false
            
            for _, key in ipairs(orderedTypes) do
                local group = typeGroups[key]
                local list = group.list
                local prefix = group.prefix
                
                if #list > 0 then
                    hasAnyExtract = true
                    -- 按收益排序
                    table.sort(list, function(a,b) return a.saved > b.saved end)
                    
                    splitTableFile:Out("local ", prefix, "={")
                    local currentLineLen = 10 + #prefix
                    
                    for i, item in ipairs(list) do
                        extractedMap[item.val] = string.format("%s[%d]", prefix, i)
                        
                        local str = item.val .. ","
                        if currentLineLen + #str > 1000 then 
                            splitTableFile:Out("\r\n")
                            currentLineLen = 0
                        end
                        
                        splitTableFile:Out(str)
                        currentLineLen = currentLineLen + #str
                    end
                    splitTableFile:Out("};\r\n") 
                end
            end
            
            if hasAnyExtract then splitTableFile:Out("\r\n") end
            
            splitTableFile:Out("---@private\r\n");
            splitTableFile:Out("Tb.", code, "Table_" .. tableIdx .. " = {\r\n");
            
            for _, row in ipairs(chunkRows) do
                splitTableFile:Out("\t{");
                
                local sortedKeys = {}
                for k, _ in pairs(row.fields) do table.insert(sortedKeys, k) end
                table.sort(sortedKeys)
                
                local isFirst = true
                for _, k in ipairs(sortedKeys) do
                    if not isFirst then splitTableFile:Out(",") end
                    local val = row.fields[k]
                    local outVal = extractedMap[val] or val
                    splitTableFile:Out(string.format("[%d]=%s", k, outVal))
                    isFirst = false
                end
                
                if row.idx < endIdx then
                    splitTableFile:Out("},\r\n");
                else
                    splitTableFile:Out("}\r\n");
                end
            end
            
            splitTableFile:Out("};\r\n");
            mgr:CloseOutFile(splitTableFile);
        end
    end

    hasData = true;
    return mgr:CloseOutFile(file, hasData);
end

local COLLECTOR_TABS = { "\t", "\t\t", "\t\t\t", "\t\t\t\t", "\t\t\t\t\t", "\t\t\t\t\t" }

--- 写出聚合信息
---@param file Sheet.COutFile
---@param collector Sheet.CSheetCollector
local function WriteCollector(file, collector)
    local fields = collector.fields;
    local fieldCount = #fields;
    local datas = collector.list;
    local values = {};

    if datas[1] == nil then
        return ;
    end

    -- 为了递进式写出数据
    local firstRun = false;
    for _, data in ipairs(datas) do
        for fIdx = 1, fieldCount - 1 do
            local value = fields[fIdx]:GetParsedValue(data.recIdx, GROUP_NAME);
            -- 遇到不一样的就开始收纳，写出新的key
            if value ~= values[fIdx] then
                if firstRun then
                    -- 第一次比较不收回
                    for toFIdx = fieldCount, fIdx + 1, -1 do
                        file:Out(COLLECTOR_TABS[toFIdx - 1], "},\r\n");
                    end
                else
                    firstRun = true;
                end

                values[fIdx] = value;
                file:Out(COLLECTOR_TABS[fIdx], "[", value, "] = {\r\n");
                for toFIdx = fIdx + 1, fieldCount - 1 do
                    value = fields[toFIdx]:GetParsedValue(data.recIdx, GROUP_NAME);
                    values[toFIdx] = value;
                    file:Out(COLLECTOR_TABS[toFIdx], "[", value, "] = {\r\n");
                end
                break ;
            end
        end
        file:Out(COLLECTOR_TABS[fieldCount], "[", fields[fieldCount]:GetParsedValue(data.recIdx, GROUP_NAME), "] = {",
                data.ids, ","
        , "},\r\n");
    end
    if firstRun then
        for fIdx = fieldCount - 1, 1, -1 do
            file:Out(COLLECTOR_TABS[fIdx], "},\r\n");
        end
    end
end

--- 写出到索引文件
---@param tb Sheet.CSheet
local function WriteToIdxCodeFile(tb)

    local fileClosed = true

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
            if enum.code ~= "" then
                -- 有code才要导出
                hasEnum = true;
                break ;
            end
        end
        if hasEnum then
            break ;
        end
    end

    -- 没有可以写出的数据，不进行写出
    if not (idList or maxId or hasCodeName or groupCollectors or groupIndices or hasEnum) then
        return true;
    end

    --写出头
    local code = tb:GetGroupCode(GROUP_NAME);

    --导出IDList
    if idList ~= nil then
        local file = mgr:CreateOutFile(PATH.DIR_LUA_TBD_CODE .. string.format('%sIDList.lua.txt', code));

        file:Out("-- from ", tb.fileName, "\r\n")
        file:Out("Tb.", code, "IDList = {");
        file:Out(idList, ",", '};\r\n');

        --关闭文件
        fileClosed = mgr:CloseOutFile(file)
    end

    --导出MaxId
    if maxId ~= nil then
        local file = mgr:CreateOutFile(PATH.DIR_LUA_TBD_CODE .. string.format('%sMaxId.lua.txt', code));
        file:Out("Tb.", code, "MaxId = ", maxId, ";\r\n");
        --关闭文件
        fileClosed = mgr:CloseOutFile(file)
    end

    --导出Get[]IDListBy[]
    --聚合相关
    if groupCollectors then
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

            local concatedCodesUpper = table.concat(codesUpper, "")

            local file = mgr:CreateOutFile(PATH.DIR_LUA_TBD_CODE .. string.format('%sIDListBy%s.lua.txt', code, concatedCodesUpper));

            local tbName = "Tb." .. code .. "IDListBy" .. concatedCodesUpper;
            file:Out("--- ", tb.name, " 聚合信息：", names, "+", "\r\n");
            file:Out(tbName, " = {\r\n");
            WriteCollector(file, collector)
            file:Out("};\r\n");


            --关闭文件
            fileClosed = mgr:CloseOutFile(file)

            local file2 = mgr:CreateOutFile(PATH.DIR_LUA_TBD_CODE .. string.format('Get%sIDListBy%s.lua.txt', code, concatedCodesUpper));

            file2:Out("--- 通过 ", names, "+", " 获取", tb.name, "的ID列表\r\n");
            for fIdx = 1, fieldCount do
                file2:Out("---@param ", codesUpper[fIdx], " ", collector.fields[fIdx]:GetTypeStr(GROUP_NAME), " @", names[fIdx], "\r\n");
            end
            file2:Out("---@return number[] | nil\r\n");
            file2:Out("function Tb.Get", code, "IDListBy", codesUpper, "", "(", codesUpper, ", ", ")\r\n");
            if fieldCount == 1 then
                file2:Out("\treturn ", tbName, "[", codesUpper[1], "];\r\n");
            else
                file2:Out("\tlocal r = ", tbName, "[", codesUpper[1], "];\r\n");
                for i = 2, fieldCount - 1 do
                    file2:Out("\tif not r then return end\r\n",
                            "\tr = r[", codesUpper[i], "];\r\n");
                end
                file2:Out("\tif not r then return end\r\n",
                        "\treturn r[", codesUpper[fieldCount], "];\r\n");
            end
            file2:Out("end\r\n");

            --关闭文件
            fileClosed = mgr:CloseOutFile(file2)
        end
    end

    --索引相关
    if groupIndices then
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

            local concatedCodesUpper = table.concat(codesUpper, "")
            local tbName = "Tb." .. code .. "IDBy" .. concatedCodesUpper;

            local file = mgr:CreateOutFile(PATH.DIR_LUA_TBD_CODE .. string.format('%sIDBy%s.lua.txt', code, concatedCodesUpper));
            file:Out("--- ", tb.name, " 索引信息：", names, "+", "\r\n");
            file:Out(tbName, " = {\r\n");

            local values = {};
            for recIdx = 1, tb.recCount do
                mgr:GetValue(recIdx, index.fields, values);
                if fieldCount > 1 then
                    file:Out("\t['", values, "-", "'] = ", tb:GetRecID(recIdx), ",\r\n");
                else
                    file:Out("\t[", values[1], "] = ", tb:GetRecID(recIdx), ",\r\n");
                end
            end

            file:Out("};\r\n");

            --关闭文件
            fileClosed = mgr:CloseOutFile(file)

            local file2 = mgr:CreateOutFile(PATH.DIR_LUA_TBD_CODE .. string.format('Get%sIDBy%s.lua.txt', code, concatedCodesUpper));

            file2:Out("--- 通过 ", names, "+", " 获取", tb.name, "的ID\r\n");
            for fIdx = 1, fieldCount do
                file2:Out("---@param ", codesUpper[fIdx], " ", index.fields[fIdx]:GetTypeStr(GROUP_NAME), " @", names[fIdx], "\r\n");
            end
            file2:Out("---@return number | nil\r\n");
            file2:Out("function Tb.Get", code, "IDBy", codesUpper, "", "(", codesUpper, ", ", ")\r\n");
            if fieldCount > 1 then
                file2:Out("\treturn ", tbName, "[", codesUpper, "..'-'..", "];\r\n");
            else
                file2:Out("\treturn ", tbName, "[", codesUpper[1], "];\r\n");
            end
            file2:Out("end\r\n");
            --关闭文件
            fileClosed = mgr:CloseOutFile(file2)
        end
    end

    -- 写出代码名
    if hasCodeName then
        local file = mgr:CreateOutFile(PATH.DIR_LUA_TBD_CODE .. string.format('%sCode.lua.txt', code));
        file:Out("-- from ", tb.fileName, "\r\n")
        file:Out('---代码名\r\n');
        file:Out('---@class Tb.', code, 'Code\r\n');
        file:Out('Tb.', code, 'Code = {\r\n');
        -- 有名字导名字为注释
        if tb.nameField == nil then
            for _, obj in ipairs(tb.codeNameField._CodeName.list) do
                file:Out("\t", obj.code, " = ", obj.id, ",\r\n");
            end
        else
            for _, obj in ipairs(tb.codeNameField._CodeName.list) do
                file:Out("\t--- ", obj.name, "\r\n",
                        "\t", obj.code, " = ", obj.id, ",\r\n");
            end
        end
        file:Out('};\r\n');
        --关闭文件
        fileClosed = mgr:CloseOutFile(file)
    end

    if hasEnum then
        local file = mgr:CreateOutFile(PATH.DIR_LUA_TBD_CODE .. string.format('%sEnum.lua.txt', code));
        file:Out("---@class Tb.", code, "Enum\r\n");
        file:Out("Tb.", code, "Enum = {\r\n");
        for _, field in ipairs(allEnumFields) do
            for _, enum in ipairs(field.enums) do
                if enum.code ~= "" then
                    file:Out("\t--- ", field.name, ":", enum.name, "\r\n")
                    file:Out("\t", enum.code, " = ", enum.value, ";\r\n")
                end
            end
        end
        file:Out("}\r\n\r\n");
        --关闭文件
        fileClosed = mgr:CloseOutFile(file)
    end
    return fileClosed
end

--- 导lua数据
function Works.ExportLuaData()
    ToolLog("生成客户端表格...");

    local checker = LTC.CreateCheckSet();

    -- 遍历所有表
    local sheets = mgr:GetSheets(GROUP_NAME);
    for _, tb in ipairs(sheets) do
        ---@type Sheet.CSheet
        local failTb = checker.Add(tb:GetGroupCode(GROUP_NAME), tb);
        if failTb then
            ToolLog("%s: 表[%s]配置的客户端导出名[%s]与\n%s: 表[%s]重复", tb.fileName, tb.name, tb:GetGroupCode(GROUP_NAME), failTb.fileName, failTb.name);
            return false;
        end

        local path = PATH.DIR_LUA_TBD .. tb:GetGroupCode(GROUP_NAME) .. "Table.lua.txt"
        if not WriteDataFile(tb, path) then
            return false;
        end
    end
    --ID相关
    for _, tb in ipairs(sheets) do
        if tb:HasGroup("LimitID") then
            local maxNumber = tb:GetGroupCode("LimitID")
            local tempMaxId = tb:GetMaxId() or 0
            if maxNumber ~= nil and maxNumber ~= "" and tempMaxId > tonumber(maxNumber) then
                ToolLog("Error====>>配置超出最大Id, 表名<<==>>[%s]", tb.name)
                return false
            end
        end

        -- 写入Tid相关的文件
        if not WriteToIdxCodeFile(tb) then
            return false
        end

    end
    return true
end

--- 导lua数据
function Works.ExportSLuaData()
    ToolLog("生成FightLua表格...");

    -- 遍历所有表
    local sheets = mgr:GetSheets("Slua");
    CustomType.LocString.Disable();
    for _, tb in ipairs(sheets) do
        local path = PATH.DIR_FIGHT_LUA_TB .. tb:GetGroupCode(GROUP_NAME) .. "Table.lua"
        if not WriteDataFile(tb, path) then
            return false;
        end
    end
    CustomType.LocString.Enable();
    --ID相关
    local tidPath = PATH.DIR_FIGHT_LUA_TB .. "IdxCodeTable.lua";
    local tidFile = mgr:CreateOutFile(tidPath);
    -- 写出文件头
    tidFile:Out("-- file generator by Sheet tool\r\n");
    for _, tb in ipairs(sheets) do
        -- 写入Tid相关的文件
        --WriteToIdxCodeFile(tidFile, tb)
    end
    -- 关闭文件
    if not mgr:CloseOutFile(tidFile) then
        return false;
    end
    return true
end
