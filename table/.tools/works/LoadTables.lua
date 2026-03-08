--- 表格加载支持
--- 遍历  ../ 目录，加载所有 jztb 格式的文件
---@author shanggjm

--- 递归加载表格
local function AddDir(dir)
    -- 先解析子目录
    for _, name in lfs.Dirs(dir) do
        local first = name:sub(1,1);
        -- 排除掉 . 和 _ 开头的目录
        if first ~= "." and first ~= "_" then
            AddDir(dir..name.."/");
        end
    end
    -- 再解析本目录下的xml
    for _, xmlName in lfs.Files(dir, false, PATH.TABLE_FILE_EXT) do
        local first = xmlName:sub(1,1);
        -- 排除掉 . 和 _ 开头的文件
        if first ~= "." and first ~= "_" then
            mgr:Add(dir .. xmlName);
        end
    end
end

local function InitAllTables()
    for _, tb in ipairs(mgr:GetSheets()) do
        if not tb:InitFieldParser() then
            return false;
        end
    end
    return true;
end

--- 加载表格
function Works.LoadTables()
    ToolLog("解析策划配置表..." )
    -- 收集表格文件并加载所有表格
    -- 无视掉所有 . 和 _ 开头的目录和xml文件
    AddDir(PATH.DIR_TABLE_ROOT);
    if not mgr:Load() then
        ToolLog("错误: %s", Sheet.GetErrorText());
        return false;
    end
    return InitAllTables();
end
