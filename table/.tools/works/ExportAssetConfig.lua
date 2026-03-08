local GROUP_NAME = "AssetConfig";

--- 导出错误表
function Works.ExportAssetConfigData()
    ToolLog("生成资源配置...");
    local sheets = mgr:GetSheets(GROUP_NAME);

    -- 创建客户端代码
    local luaFile = mgr:CreateOutFile(PATH.DIR_LUA_TBD .. "AssetConfigTable.lua.txt");
    luaFile:OutLuaHeader(sheets);
    luaFile:Out("Tb.AssetConfigTable = {\r\n");
    -- 导出数据
    for _,tb in ipairs(sheets) do
        local key = tb.code2field["codeName"];
        local value = tb.code2field["assetName"];

        if not key then
            ToolLog("%s:表[%s]中没有codeName列！", tb.fileName, tb.name);
            return false;
        end
        if not value then
            ToolLog("%s:表[%s]中没有assetName列！", tb.fileName, tb.name);
            return false;
        end

        local count = tb.recCount;
        for recIdx = 1, count do
            luaFile:Out("\t", key:GetValue(recIdx), " = \"", value:GetValue(recIdx), recIdx < count and "\",\r\n" or "\"\r\n");
        end
    end

    
    -- 客户端收尾
    luaFile:Out("}");
    -- 关闭并写出文件
    return mgr:CloseOutFile(luaFile);
end
