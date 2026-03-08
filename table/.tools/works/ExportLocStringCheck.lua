local GROUP_NAME = "TR";

--- 导出多语言集合
function Works.ExportLocStringCheck()
    -- 生成各翻译文件
    local sheets = mgr:GetSheets(GROUP_NAME)
    -- 检查导出名是否重复
    local checker = LTC.CreateCheckSet();
    local code2id = {};
    local f = mgr:CreateOutFile(PATH.DIR_LUA_TBD .. "LocStringCheckLoc.lua.txt");

    -- 生成 text_zh_cn
    ToolLog("生成翻译文本...");
    local sheetInfo = LocStringCollector:GetShellInfo()
    local temp = {}
    for k, v in pairs(sheetInfo) do
        temp[v] = temp[v] or {}
        table.insert(temp[v], k)
    end

    local file = mgr:CreateOutFile(PATH.LOC_STRING_CHECK);
    local sortTemp = {}
    for k, v in pairs(temp) do
        local a = {}
        a.name = k
        table.sort(v, function(a, b)
            return a < b
        end)
        a.data = v
        table.insert(sortTemp, a)
    end
    table.sort(sortTemp, function(a, b)
        return a.name < b.name
    end)

    for k, v in ipairs(sortTemp) do
        for i, v_ in ipairs(v.data) do
            file:Out(v.name .. ' => ' .. v_, "\n");
        end
    end
    if not mgr:CloseOutFile(file) then
        return false;
    end
    return true
end
