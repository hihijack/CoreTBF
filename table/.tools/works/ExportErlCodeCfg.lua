--- erlang 导出 ECodeCfg 选项的表中的 CodeName 到 cfg 文件中
--- 生成内容：
---  PATH.DIR_ERL_CFG 下的 tb_XXX.cfg

local GROUP_NAME = "ECodeCfg";
local SERVER_GROUP_NAME = "E";

-- 导CodeCfg代码
function Works.ExportErlCodeCfg()
    ToolLog("生成服务端定义配置文件...")
    for _, tb in ipairs(mgr:GetSheets(GROUP_NAME)) do
        if not tb:HasGroup(SERVER_GROUP_NAME) then
            ToolLog("%s:\n配置表[%s]未导出给服务端，ECodeCfg选项将被忽略!", tb.fileName, tb.name)
        elseif tb.codeNameField == nil or not tb.codeNameField:HasGroup(SERVER_GROUP_NAME) or #tb.codeNameField._CodeName.list == 0 then
            ToolLog("%s:\n配置表[%s]没有CodeName列，ECodeCfg选项将被忽略!", tb.fileName, tb.name)
        else
            local tbCode = tb:GetGroupCode(SERVER_GROUP_NAME);

            local file = mgr:CreateOutFile(PATH.DIR_ERL_CFG .. "tb_" .. tbCode:lower() .. ".cfg");
            file:OutErlHeader(tb);

            -- 遍历 CodeName 写出配置
            for _, obj in ipairs(tb.codeNameField._CodeName.list) do
                file:Out("{global, ", tbCode:upper(), "_", obj.code:upper(), ", ", obj.id, "}.", obj.name and "      %% " .. obj.name or "", "\r\n")
            end

            if not mgr:CloseOutFile(file) then
                return false;
            end
        end
    end;
    return true;
end
