---导出公式表

function Works.ExportFormula()
    local tb = mgr.name2sheet["公式表"];
    if not tb then
        ToolLog("未找到表[公式表]请联系程序同学！");
        return false;
    end

    --======================================================
    -- 服务端
    --======================================================
    local erl = mgr:CreateOutFile(PATH.DIR_ERL_SRC .. "tb_formula.erl");
    erl:OutErlHeader(tb);
    erl:Out('-module(tb_formula).\r\n');
    erl:Out('-author(mgtool).\r\n');
    erl:Out('-compile(export_all).\r\n\r\n');

    for recIdx = 1, tb.recCount do
        local name, desc, param, code, server = tb:GetValue(recIdx, "name", "desc", "param", "code", "client", "server");
        if server then
            local id = tb:GetRecID(recIdx);
            if code == "" then code = "f"..id end
            local erlFunc = funMgr:GenFormulaFuncStr(recIdx, code, "erlang");
            if erlFunc == nil then
                ToolLog("[公式表]导出公式失败，请联系开发的同学！");
                return false;
            end
            erl:Out("%% ", name, " : " , desc, "\r\n",
                "-spec ", code, "(", param:gsub("[^,$]+", "number()"), ") -> number().\r\n",
                erlFunc, "\r\n");
        end
    end
    erl:ReplaceEnd("\r\n", ""); -- 去掉最后一行的换行（和原来等价）
    if not mgr:CloseOutFile(erl) then
        return false;
    end

    --======================================================
    -- 客户端
    --======================================================
    local lua = mgr:CreateOutFile(PATH.DIR_LUA_TBD .. "TF.lua.txt");
    lua:OutLuaHeader(tb);
    lua:Out("TF = {}; -- 函数表")

    for recIdx = 1, tb.recCount do
        local name, desc, param, code, client = tb:GetValue(recIdx, "name", "desc", "param", "code", "client", "server");

        if client then
            local id = tb:GetRecID(recIdx);
            if code == "" then code = "f"..id end
            local luaFunc = funMgr:GenFormulaFuncStr(recIdx, "TF." .. code, "lua");
            if luaFunc == nil then
                ToolLog("[公式表]导出公式失败，请联系开发的同学！");
                return false;
            end
            lua:Out("--- ", name, " : ", desc, "\r\n");
            for s,v in string.gmatch(param, "([^,$]+):([^,$]+)") do
                lua:Out("---@param ", s, " number @", v, "\r\n");
            end
            lua:Out("---@return number\r\n",
                luaFunc, "\r\n");
        end
    end
    lua:ReplaceEnd("\r\n", ""); -- 去掉最后一行的换行（和原来等价）
    return mgr:CloseOutFile(lua);
end