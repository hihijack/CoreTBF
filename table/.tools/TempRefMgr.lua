--- 引用收集
--- 临时方案需要侵入各自定义类型

---临时的引用管理器
REF_MGR = {};
---表里有被其他表引用的记录ID及次数
---@type table<Sheet.CSheet, table<number,number>>
local LinkMeCount = {};

---表里每条记录引用了其他哪些表的哪些ID
---一级key是表
---二级key是记录ID
---值是列表，列表格式为：{表,id,表,id,表,id}
---@type table<Sheet.CSheet, table<number, any>>
local LinkToListMaps = {};

--- 是否收集被引用的细节
local LinkedDetail = false;
---表里每条记录被哪些列和ID引用
---一级key是表
---二级key是记录ID
---值是列表，列表格式为：{列,id,列,id,列,id}
---@type table<Sheet.CSheet, table<number,RefLinkedNode[]>>
local LinkedListMaps = {};

--- 加载引用白名单，下述这些表，在处理时递归时，所有记录视为被引用
function REF_MGR.LoadRefWhiteList()
    local f = io.open("../引用白名单.txt", "r");
    if not f then
        ToolLog("无法打开【引用白名单.txt】，请联系程序老哥");
        return false;
    end
    for line in f:lines() do
        line = string.trim(line);
        if line ~= "" and line:sub(1,1) ~= "#" then
            local sheet = mgr.name2sheet[line];
            if sheet ~= nil then
                for recIdx = 1, sheet.recCount do
                    REF_MGR.AddLink(sheet, sheet:GetRecID(recIdx));
                end
            else
                ToolLog("警告：[引用白名单]中配置的[%s]找不到对应的表", line);
            end
        end
    end
    io.close(f);
    return true;
end

---遍历所有表，收集基础引用信息，包括直接型引用表、CodeName两种。子表对父表ID的引用通过参数指定是否收集
---@param subIdAsRef boolean 子表ID列对父表的ID列的引用，是否视为引用
function REF_MGR.CollectBaseRef(subIdAsRef)
    for _, sheet in ipairs(mgr.sheets) do
        -- 遍历所有字段，检查自己对其他表的引用
        for _, field in ipairs(sheet.fields) do
            if field.isID and field.relationRootName ~= nil and subIdAsRef then -- subIdAsRef为true时，子表ID对父表ID才有引用关系
                -- 子表ID列也建议对父表的关联
                local refSheet = mgr.name2sheet[field.relationRootName];
                for recIdx = 1, sheet.recCount do
                    local id = sheet:GetRecID(recIdx);
                    REF_MGR.AddLink(refSheet, id, field, id, 1); -- 添加引用
                end
            elseif not field.isID and field.relationRootName ~= nil then -- 除ID列以外的引用列要算引用
                -- 是关联了某个表的关联列
                local refSheet = mgr.name2sheet[field.relationRootName];
                for recIdx = 1, sheet.recCount do
                    local fromId = sheet:GetRecID(recIdx);
                    if field.isArray then
                        for subIdx, id in ipairs(field:GetValue(recIdx)) do
                            REF_MGR.AddLink(refSheet, id, field, fromId, subIdx); -- 添加引用
                        end
                    else
                        REF_MGR.AddLink(refSheet, field:GetValue(recIdx), field, fromId, 1); -- 添加引用
                    end
                end
            elseif field._CodeName then -- 程序代码别名，算引用
                for _,obj in ipairs(field._CodeName.list) do
                    REF_MGR.AddLink(sheet, obj.id, field, obj.id, 1); -- 添加引用
                end
            end
        end
    end
end

--- 启动引用细节收集，可以知道所有表的收集问题
function REF_MGR.EnableLinkedDetail()
    LinkedDetail = true;
end

---@param sheet Sheet.CSheet 表
---@return table<number, RefLinkedNode[]>
function REF_MGR.GetRefDetail(sheet)
    if sheet.idField.relationRootName ~= nil then
        sheet = mgr.name2sheet[sheet.idField.relationRootName];
    end

    if not LinkedDetail then
        ToolLog("未启用被引用细节记录，该接口无法使用，请调用 EnableLinkedDetail");
        return nil;
    end

    return LinkedListMaps[sheet];
end

---增加引用
---@param targetSheet Sheet.CSheet
---@param targetId number
---@param srcField Sheet.CField|LuaField
---@param srcId number
---@param subIdx number 默认为1，来自目标数组的哪个下标，默认为1
function REF_MGR.AddLink(targetSheet, targetId, srcField, srcId, subIdx)
    if srcField.isLuaField then
        subIdx = srcField:GetFuncIdxInSheet(srcField.sheet:GetRecIdx(srcId));
        srcField = srcField.field;
    end

    if not targetSheet then
        error("sheet args is null" .. debug.traceback())
    end

    if targetSheet.idField.relationRootName ~= nil then
        targetSheet = mgr.name2sheet[targetSheet.idField.relationRootName];
    end

    local id = targetId;
    local idMap = LinkMeCount[targetSheet];
    if idMap ~= nil then
        idMap[id] = (idMap[id] or 0) + 1;
    else
        LinkMeCount[targetSheet] = { [id] = 1 };
    end

    -- 没有指定链接原
    if not srcField then
        return ;
    end

    local srcSheet = srcField.sheet;
    if srcSheet.idField.relationRootName ~= nil then
        srcSheet = mgr.name2sheet[srcSheet.idField.relationRootName];
    end

    local linkToListMap = LinkToListMaps[srcSheet];
    if linkToListMap ~= nil then
        local linkToList = linkToListMap[srcId];
        if linkToList == nil then
            linkToListMap[srcId] = { targetSheet, id }
        else
            table.insert(linkToList, targetSheet);
            table.insert(linkToList, id);
        end
    else
        LinkToListMaps[srcSheet] = { [srcId] = { targetSheet, id } };
    end

    --- 收集被引用细节
    if LinkedDetail then
        local linkedListMap = LinkedListMaps[targetSheet];
        ---@class RefLinkedNode
        local linkedNode = {
            ---源列
            srcField = srcField;
            ---源ID
            srcId = srcId;
            ---源数组下标
            srcSubIdx = subIdx;
        };
        if linkedListMap ~= nil then
            local linkedList = linkedListMap[id];
            if linkedList == nil then
                linkedListMap[id] = { linkedNode }
            else
                table.insert(linkedList, linkedNode);
            end
        else
            LinkedListMaps[targetSheet] = { [id] = { linkedNode } };
        end
    end
end

local function DelLink(targetSheet, targetId)
    local linkCnt = LinkMeCount[targetSheet][targetId];
    if linkCnt == 1 then
        LinkMeCount[targetSheet][targetId] = nil;
        return true;
    else
        LinkMeCount[targetSheet][targetId] = linkCnt - 1;
        return false;
    end
end

---递归清理引用
function REF_MGR.RecursiveClearRef()
    local delCount = 0;
    -- 遍历所有引用别人的表
    for srcSheet, linkToListMap in pairs(LinkToListMaps) do
        -- 确保该表没有名字列
        if srcSheet.nameField ~= nil then
            -- 收集实际有多少ID要删除，遍历后统一移除
            local delIdList = {};
            -- 遍历所有引用别人的记录
            for srcId, linkToList in pairs(linkToListMap) do
                -- 检查记录是被被引用，没被引用的就将自己所引用的记录删除（只删除一层）
                if not REF_MGR.IsLinked(srcSheet, srcId) then
                    table.insert(delIdList, srcId);
                    for i = 1, #linkToList, 2 do
                        local targetSheet = linkToList[i];
                        local targetId = linkToList[i + 1];
                        if DelLink(targetSheet, targetId) then
                            delCount = delCount + 1;
                        end
                    end
                end
            end
            -- 清理引用别人的记录
            for _, delId in ipairs(delIdList) do
                linkToListMap[delId] = nil;
            end
        end
    end
    if delCount > 0 then
        ToolLog("进行一轮清理，清理了 %d 条无引用记录", delCount);
        -- 有移除被引用的记录，继续查
        return REF_MGR.RecursiveClearRef();
    end
end

---查表表或是表中具体ID是否被引用过
---@overload fun (sheet:Sheet.CSheet):boolean
---@param sheet Sheet.CSheet
---@param id number
---@return boolean
function REF_MGR.IsLinked(sheet, id)
    if sheet.idField.relationRootName ~= nil then
        sheet = mgr.name2sheet[sheet.idField.relationRootName];
    end

    local idMap = LinkMeCount[sheet];
    if id ~= nil then
        return idMap ~= nil and idMap[id] ~= nil;
    end
    return idMap ~= nil and next(idMap) ~= nil;
end