--- 检查引用主脚本
---@author shanggjm
--- 使用命令：
--- MgTool $findRef.lua 表名 ID

--==============================================================
-- 加载基础配置
--==============================================================
require("path")
require("base")
require("TempRefMgr"); -- 临时用的引用模块
requireDir("common/"); -- 通用支持

--==============================================================
-- 工作流集合(通过导表过程收集自定义类型导出期而非检查期的引用处理）
--==============================================================
Works = {};
requireDir("works/"); -- 各工作流


local dataRef = {}
---指令解析
---@param str string 命令，格式如下：
---更新引用记录     from:表名,表名,表名
---展示当前记录引用  ref:表名,表名,表名
---展示当前记录     list
function dataRef:parseCmd(str)
    if str == "list" then
        self:print();
        return true;
    elseif str == "ref" then
        self:printRef();
        return true;
    elseif str:sub(1,4) == "ref:" then
        self:printRef(str:sub(5));
        return true;
    elseif str:sub(1,5) == "from:" then
        local strPart = str:sub(6);
        if strPart == "" then
            ToolLog("命令格式错误:[%s]", str);
            return false;
        end
        return self:transFrom(strPart:split(","));
    else
        ToolLog("无效命令:[%s]", str);
        return false;
    end
end
---重置数据项
function dataRef:reset()
    ---@type {sheet:Sheet.CSheet, recIdx:number, id:number}[]
    self._list = {};
    self._cnt = 0;
end
---增加一个记录项到数据中
---@param sheet Sheet.CSheet
function dataRef:add(sheet, id)
    self._cnt =  self._cnt + 1;
    self._list[self._cnt] = {sheet = sheet, id = id};
end
function dataRef:parseTableStr(tbStr)
    do
        local r, _, tb,code,value = tbStr:find("^([^.]+)%.([^=]+)=([^$]+)");
        if r then
            return self:addWithSheetCodeValue(tb, code, value);
        end
    end
    do
        local r, _, tb,name = tbStr:find("^([^=]+)=([^$]+)");
        if r then
            return self:addWithSheetAndName(tb, name);
        end
    end
    return self:addWithSheet(tbStr);
end
---将表中指定列的值满足指定条件的记录加到数据中
function dataRef:addWithSheetCodeValue(sheetName, code, value)
    local sheet = mgr.name2sheet[sheetName];
    if sheet == nil then
        ToolLog("无效表名：%s", sheetName)
        return false;
    end

    local field = sheet.code2field[code] or sheet.name2field[code];
    if field == nil then
        ToolLog("表[%s]中不有列名或列代码为[%s]的列!", sheetName, code);
        return false;
    end

    if field.type == Sheet.EFVT_Int then
        local v = tonumber(value);
        if v == nil then
            ToolLog("表[%s]列[%s]中，[%s]不是整数！", sheetName, code, value);
            return false;
        end
        local iv = math.floor(v + 0.0001);
        if iv ~= v then
            ToolLog("表[%s]列[%s]中，[%s]不是整数！", sheetName, code, value);
            return false;
        end
        value = iv;
    elseif field.type == Sheet.EFVT_Float then
        local v = tonumber(value);
        if v == nil then
            ToolLog("表[%s]列[%s]中，[%s]不是数值！", sheetName, code, value);
            return false;
        end
        value = v;
    elseif field.type == Sheet.EFT_RelID then
        local v = mgr.name2sheet[field.relationName]:GetIdByName(value);
        if v == nil then
            ToolLog("表[%s]列[%s]关联的表[%s]没有名为[%s]的记录！", sheetName, code, field.relationName, value);
            return false;
        end
        value = v;
    elseif field.type == Sheet.EFT_Bool then
        if value == "true" then
            value = true;
        elseif value == "false" then
            value = false;
        else
            ToolLog("表[%s]列[%s]中，[%s]为无效值，请使用 true 或 false", sheetName, code, value);
            return false;
        end
    elseif field.type == Sheet.EFT_Enum then
        local v;
        for _, enumObj in ipairs(field.enums) do
            if enumObj.name == value then
                v = enumObj.value;
            end
        end
        if v == nil then
            ToolLog("表[%s]列[%s]的枚举值中[%s]为无效值", sheetName, code, value);
            return false;
        end
    elseif field.type == Sheet.EFT_Custom then
        ToolLog("表[%s]列[%s]是自定义列，暂不支持用来筛选记录，请联系程序同学处理", sheetName, code);
        return false;
    end

    local idList = sheet:GetIdList();
    if field.isArray then
        for recIdx = 1, sheet.recCount do
            local values = field:GetValue(recIdx);
            for _, v in ipairs(values) do
                if v == value then
                    self:add(sheet, idList[recIdx]);
                    break;
                end
            end
        end
    else
        for recIdx = 1, sheet.recCount do
            local v = field:GetValue(recIdx);
            if v == value then
                self:add(sheet, idList[recIdx]);
            end
        end
    end

    return true;
end
---将表中指定名字的列加到记录中
function dataRef:addWithSheetAndName(sheetName, recName)
    local sheet = mgr.name2sheet[sheetName];
    if sheet == nil then
        ToolLog("无效表名：%s", sheetName)
        return false;
    end

    local id = sheet:GetIdByName(recName);
    if id == nil then
        ToolLog("表[%s]中没有名字为[%s]的记录", sheetName, recName)
        return false;
    end

    self:add(sheet,id);
    return true;
end
---将整个表的记录加到数据中
function dataRef:addWithSheet(sheetName)
    local sheet = mgr.name2sheet[sheetName];
    if sheet == nil then
        ToolLog("无效表名：%s", sheetName)
        return false;
    end
    if sheet.nameField == nil and sheet.idField.relationRootName == nil then
        ToolLog("表[%s]无法被关联，不能查引用", sheetName)
        return false;
    end
    local idList = sheet:GetIdList();
    for _, id in ipairs(idList) do
        self:add(sheet, id);
    end
    return true;
end
---找出当前记录在指定表中的引用记录
function dataRef:transFrom(tbNames)
    local sheetMap = {};
    for _, tbName in ipairs(tbNames) do
        local sheet = mgr.name2sheet[tbName];
        if sheet == nil then
            ToolLog("无效表名：%s", tbName)
            return false;
        end
        sheetMap[sheet] = true;
    end

    local list = self._list;
    local count = self._cnt;
    self:reset();
    local checkCache = {}; -- checkCache[源表][源id]=true用于去重
    for i = 1, count do
        local obj = list[i];
        local linkListMap = REF_MGR.GetRefDetail(obj.sheet);
        if linkListMap ~= nil and linkListMap[obj.id] ~= nil then
            for _, linkedNode in ipairs(linkListMap[obj.id]) do
                local srcSheet = linkedNode.srcField.sheet;
                if sheetMap[srcSheet] then -- 检查是否在缓存中
                    local srcId = linkedNode.srcId;
                    local exist = false;
                    if checkCache[srcSheet] ~= nil then
                        exist = checkCache[srcSheet][srcId];
                    else
                        checkCache[srcSheet] = {};
                    end
                    if exist ~= true then
                        self:add(linkedNode.srcField.sheet, linkedNode.srcId);
                        checkCache[srcSheet][srcId] = true;
                    end
                end
            end
        end
    end
    return true;
end
function dataRef:print()
    for i = 1, self._cnt do
        local obj = self._list[i];
        ToolLog("表[%s](%s)%s", obj.sheet.name, obj.id, obj.sheet:GetNameById(obj.id) or "");
    end
end

---查看当前数据的所有引用
function dataRef:printRef(sheetNameStr)
    ---@type table<Sheet.CSheet, boolean>
    local argSheets;
    if sheetNameStr ~= nil then
        local sheetNames = sheetNameStr:split(",");
        argSheets = {};
        for _, sheetName in ipairs(sheetNames) do
            local sheet = mgr.name2sheet[sheetName];
            if sheet == nil then
                ToolLog("无效表名：%s", sheetName)
                return false;
            end
            argSheets[sheet] = true;
        end
    end
    ---实际有引用到的表和分页名
    ---@type table<string,string[]>
    local allRefFileAndPage = {};
    ---@type table<string,boolean>
    local repeatCheck = {};
    for i = 1, self._cnt do
        local obj = self._list[i];
        ToolLog("表[%s](%s)%s：", obj.sheet.name, obj.id, obj.sheet:GetNameById(obj.id));
        local linkListMap = REF_MGR.GetRefDetail(obj.sheet);
        if linkListMap == nil then
            ToolLog(" - 未被引用");
        elseif linkListMap[obj.id] then
            local cnt = 0;
            for _, linkedNode in ipairs(linkListMap[obj.id]) do
                local field = linkedNode.srcField;
                if argSheets == nil or argSheets[field.sheet] then
                    cnt = cnt + 1;
                    local recId = linkedNode.srcId;
                    local srcSubIdx = linkedNode.srcSubIdx;
                    local recIdx = field.sheet:GetRecIdx(recId);
                    local addr, page, file = field.sheet:GetCellAddr(recIdx, field.code, srcSubIdx);
                    local subIdxStr = field.isArray and "["..srcSubIdx.."]" or "";
                    ToolLog(" - (%s)表[%s]位置[%s] ID[%s].%s(%s)%s", file:sub(4), page, addr, recId, field.code, field.name, subIdxStr);
                    local repeatKey = file.."!"..page;
                    if allRefFileAndPage[file] then
                        if not repeatCheck[repeatKey] then
                            table.insert(allRefFileAndPage[file], page)
                            repeatCheck[repeatKey] = true;
                        end
                    else
                        allRefFileAndPage[file] = { page };
                        repeatCheck[repeatKey] = true;
                    end
                end
            end
            if cnt == 0 then
                ToolLog(" - 未在指定表中引用");
            end
        else
            ToolLog(" - 未被引用");
        end
    end
    repeatCheck = nil;
    ToolLog("---------------------------------------");
    ToolLog("汇总信息：涉及的引用表");
    ToolLog("---------------------------------------");
    for fileName,pages in pairs(allRefFileAndPage) do
        ToolLog("%s [%s]", fileName:sub(4), table.concat(pages, "]["));
    end
end

--==============================================================
-- 检查的主函数
--==============================================================
local function Work()
    local args = App.GetArgs();
    if #args < 2 then
        ToolLog("参数太少!");
        return false;
    end

    REF_MGR.EnableLinkedDetail();
    --加载表
    if not Works.LoadCustomType() or not Works.LoadTables() then
        return false;
    end

    REF_MGR.CollectBaseRef(true);

    -- 先解析初始参数，主要是原始数据，比如某个表所有记录，某个表中指定记录，某个表中某列特定值的记录
    dataRef:reset();
    local tbStrList = args[2]:split(",");
    for _, tbStr in ipairs(tbStrList) do
        if not dataRef:parseTableStr(tbStr) then
            return false;
        end
    end

    for i=3, #args do
        if not dataRef:parseCmd(args[i]) then
            ToolLog("处理参数失败：%s", args[i]);
            return false;
        end
    end

    return true;
end

--- 执行检查
return runWork(Work, "检查引用项", "db", false, false);