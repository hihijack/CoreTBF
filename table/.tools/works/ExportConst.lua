--- 导出常量信息
--- 服务端头文件、erl文件、cfg文件、客户端常量文件

function Works.ExportConst()
    ---@type table<string, {tb:Sheet.CSheet, recIdx:number}>
    local keyMap = {};

    -- 创建服务端代码，写出文件头
    local erlFile = mgr:CreateOutFile(PATH.DIR_ERL_SRC .. "tb_const.erl");
    erlFile:OutErlHeader();
    erlFile:Out('-module(tb_const).\r\n',
        '\r\n',
        '-description("tb_const").\r\n',
        "-copyright({jzyx, 'www.jzyx.com'}).\r\n",
        "-author(tools).\r\n",
        "-compile(export_all).\r\n",
        "-compile(nowarn_export_all).\r\n",
        "-vsn(1).\r\n",
        "\r\n%% 常量值\r\n");


    ---- 创建服务端配置代码
    --local cfgFile = mgr:CreateOutFile(PATH.DIR_ERL_CFG .. "tb_const.cfg");
    --cfgFile:OutErlHeader();

    -- 创建服务端头文件，写出文件头
    local hrlFile = mgr:CreateOutFile(PATH.DIR_ERL_HRL .. "tb_const.hrl");
    hrlFile:OutErlHeader();
    hrlFile:Out('-description("tb_const").\r\n',
        '-copyright({jzyx, \'www.jzyx.com\'}).\r\n',
        '-author(tools).\r\n',
        '-vsn(1).\r\n',
        '-ifndef(__INCLUDE_TB_CONST_H__).\r\n',
        '-define(__INCLUDE_TB_CONST_H__, 1).\r\n\r\n');

    -- 创建客户端代码
    local luaFile = mgr:CreateOutFile(PATH.DIR_LUA_TBD .. "ConstTable.lua.txt");
    luaFile:OutLuaHeader();
    luaFile:Out("Tb.ConstTable = {\r\n");

    -- 导出数据到各文件中
    for _, tb in ipairs(mgr:GetSheets("Const")) do
        erlFile:OutErlSource(tb);
        --cfgFile:OutErlSource(tb);
        hrlFile:OutErlSource(tb);
        luaFile:OutLuaSource(tb);
        local typeMapField = {}
        for recIdx = 1, tb.recCount do
            local desc, code, valueStr, typ = tb:GetValue(recIdx, "desc", "code", "value", "_type");
            typ = typ or "int"
            if code == "" then
                ToolLog("%s: 变量不能为空！[%s]位置[%s]", tb.fileName, tb.name, tb:GetCellAddr(recIdx, "code"));
                return false;
            end

            if not string.find(code, "^[a-z][A-Z0-9a-z_]*$") then
                ToolLog("%s: 表[%s]位置[%s]变量[%s]格式有误，必须是小写字母开头，其他只能用字母、数字、下划线！", tb.fileName, tb.name, tb:GetCellAddr(recIdx, "code"), code);
                return false;
            end

            if typ == "" then
                ToolLog("%s: 类型不能为空！[%s]位置[%s]", tb.fileName, tb.name, tb:GetCellAddr(recIdx, "_type"));
                return false;
            end

            if keyMap[code] ~= nil then
                local data = keyMap[code];
                ToolLog("[%s]表[%s]位置[%s]常量值代码[%s]重复！ 见\n[%s]表[%s]位置[%s]", tb.fileName, tb.name,
                    tb:GetCellAddr(recIdx, "code"), code,
                    data.tb.fileName, data.tb.name, data.tb:GetCellAddr(data.recIdx, "code"));
                return false;
            end

            keyMap[code] = { tb = tb, recIdx = recIdx };
            local luaField
            if typeMapField[typ] then
                luaField = typeMapField[typ]
            else
                local ret, luaFieldOrErrStr = CreateLuaField(desc, code, typ, "")
                if not ret then
                    ToolLog("[%s]表[%s]位置[%s]%s，请联系程序同学！", tb.fileName, tb.name, tb:GetCellAddr(recIdx, "_type"), luaFieldOrErrStr);
                    return false;
                end
                typeMapField[typ] = luaFieldOrErrStr
                luaField = luaFieldOrErrStr
            end
            if not luaField.isArray
                and type(valueStr) == "table" and #valueStr > 1 then
                ToolLog("[%s]表[%s]位置[%s]类型为:%s，类型不是数组且配了多个值！", tb.fileName, tb.name, tb:GetCellAddr(recIdx, "_type"), typ);
                return false;
            end
            if type(valueStr) == "table" then
                valueStr = table.concat(valueStr, luaField.__arraySep)
            end
            local ret, err = luaField:OriginParseValue(valueStr, recIdx);
            if not ret then
                ToolLog("[%s]表[%s]位置[%s]%s！", tb.fileName, tb.name, tb:GetCellAddr(recIdx, "value"), err);
                return false;
            end

            local erlValue = luaField:GetParsedValue(recIdx, "E", true)
            local luaValue = luaField:GetParsedValue(recIdx, "C", true)
            luaFile:Out("\t", code, " = ", luaValue, ",  -- ", desc, "\r\n");
            erlFile:Out(code, "() -> ", erlValue, ".  %% ", desc, "\r\n");
            --cfgFile:Out("{global, CONST_", code:upper(), ", ", erlValue, "}.  %% ", desc, "\r\n");
            hrlFile:Out("-define(CONST_", code:upper(), ", ", erlValue, ").  %% ", desc, "\r\n");
        end
    end

    -- 写结尾
    luaFile:Out("};\r\n");
    hrlFile:Out("\r\n-endif.\r\n");

    -- 关闭并保存文件
    if not mgr:CloseOutFile(luaFile) or
        not mgr:CloseOutFile(erlFile) or
        --not mgr:CloseOutFile(cfgFile) or
        not mgr:CloseOutFile(hrlFile) then
        return false;
    end

    return true;
end