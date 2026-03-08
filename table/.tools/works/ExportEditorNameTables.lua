--local GROUP_NAME = "EDITOR_NAME";

function Works.ExportEditorNameTables()
    -- 读取配置
    local configFile = assert(io.open('./exportName.config', 'r'));
    local content = configFile:read('*all');
    configFile:close();

    -- 给需要导出名字的表格打上标记
    local exportNameTable = {};
    for _, tableName in pairs(string.split(content, "\n")) do
        -- 忽略带#的注释哈
        if not string.find(tableName, "%#") then
            exportNameTable[tableName] = true;
        end
    end

    -- 配置name到tid的映射lua文件
    local name2TidFile = mgr:CreateOutFile(PATH.DIR_LUA_TBD .. "EditorNames.lua.txt");
    -- 写文件头
    name2TidFile:Out("-- file generator by Sheet tool\r\n");

    -- 中文表格名到Lua表格名的映射lua文件
    local name2LuaTableNameFile = mgr:CreateOutFile(PATH.DIR_LUA_TBD .. "EditorLuaTableNames.lua.txt");
    -- 写文件头
    name2LuaTableNameFile:Out("-- file generator by Sheet tool\r\n");
    name2LuaTableNameFile:Out("Tb.LuaTableName = {\r\n");

    local sheets = mgr:GetSheets();

    for _, sheet in ipairs(sheets) do
        -- 如果需要导出名字
        -- 获取客户端的Lua表名
        local tableName = sheet:GetGroupCode("C");
        -- 获取表格的工作表名
        local luaTableName = sheet.name;

        -- 写入中文表格名到Lua表格名的映射
        name2LuaTableNameFile:Out("\t[\"", luaTableName, "\"] = \"", tableName, "\",\r\n");

        if exportNameTable[sheet.name] then
            -- 对每个表格写入name-tid的映射
            name2TidFile:Out("Tb.", tableName, "Name = {\r\n");
            for recIdx = 1, sheet.recCount do
                name2TidFile:Out("\t[", sheet:GetRecID(recIdx), "] = \"", sheet:GetRecName(recIdx), "\",\r\n");
                name2TidFile:Out("\t[\"", sheet:GetRecName(recIdx), "\"] = ", sheet:GetRecID(recIdx), ",\r\n");
            end
            name2TidFile:Out("};\r\n");
        end
    end

    name2LuaTableNameFile:Out("};\r\n");

    -- 关闭文件
    if not mgr:CloseOutFile(name2TidFile) or not mgr:CloseOutFile(name2LuaTableNameFile) then
        return false;
    end

    return true
end
