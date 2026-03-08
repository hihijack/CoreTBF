local GROUP_NAME = "Err";

--- 导出错误表
function Works.ExportErrorData()
    ToolLog("生成错误定义配置...");
    local sheets = mgr:GetSheets(GROUP_NAME);

    --打开服务端错误文件，并写出文件头
    local erlFile = mgr:CreateOutFile(PATH.DIR_ERL_SRC .."error.erl");
    erlFile:OutErlHeader(sheets)
    erlFile:Out('-module(error).\r\n',
        '\r\n',
        '-description("error").\r\n',
        "-copyright({jzyx, 'www.jzyx.com'}).\r\n",
        "-author(tools).\r\n",
        "-vsn(1).\r\n",
        "-compile(export_all).\r\n",
        "-compile(nowarn_export_all).\r\n\r\n",
        "%%%================================EXPORT================================\r\n\r\n");

    --打开客户端错误文件，并写出文件头
    local luaFile = mgr:CreateOutFile(PATH.ERR_FILE);
    luaFile:OutLuaHeader(sheets);
    luaFile:Out("Err = {\r\n");

    -- 遍历所有表
    for _,tb in ipairs(sheets) do
        local codeField = tb.code2field["code"];
        local textField = tb.code2field["text_id"];
        local paramField = tb.code2field["need_param"];

        if not codeField then
            ToolLog("%s:表[%s]中没有code列！", tb.fileName, tb.name);
            return false;
        end
        if not textField then
            ToolLog("%s:表[%s]中没有text_id列！", tb.fileName, tb.name);
            return false;
        end
        if not paramField then
            ToolLog("%s:表[%s]中没有need_param列！", tb.fileName, tb.name);
            return false;
        end

        -- 遍历所有记录，写出服务端和客户端的代码
        for recIdx = 1, tb.recCount do
            local code = codeField:GetValue(recIdx):upper();
            local comment = textField:GetValue(recIdx):gsub("\n", "\\n");
            local need_param = paramField:GetValue(recIdx);
            local recID = tb:GetRecID(recIdx)
            if need_param == 2 then --有参及无参
                erlFile:Out("%% ", comment, "\r\n",
                    "err_", code, "() -> {", recID, ",[],[]}. %%", comment, "\r\n",
                    "%% ", comment, "\r\n",
                    "err_", code, "(Var) -> {", recID, ",[],Var}. %%", comment, "\r\n");
            elseif need_param == 1 then --有参
                erlFile:Out("%% ", comment, "\r\n",
                    "err_", code, "(Var) -> {", recID, ",[],Var}. %%", comment, "\r\n")
            else --无参
                erlFile:Out("%% ", comment, "\r\n",
                    "err_", code, "() -> {", recID, ",[],[]}. %%", comment, "\r\n")
            end
            --客户端收集
            if comment ~= "" then
                luaFile:Out("\t---", comment, "\r\n");
            end
            luaFile:Out("\t", code, " = ", recID,",\r\n")
        end
    end

    -- 客户端收尾
    luaFile:Out("}");

    -- 关闭并写出文件
    return mgr:CloseOutFile(erlFile) and mgr:CloseOutFile(luaFile);
end
