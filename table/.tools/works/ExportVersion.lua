--- 导出版本信息
--- 服务端头文件、erl文件、cfg文件、客户端常量文件

function Works.ExportVersion()
    -- 创建服务端代码，写出文件头
    local erlFile = mgr:CreateOutFile(PATH.DIR_ERL_SRC .. "version.erl");
    erlFile:OutErlHeader();

    -- 创建服务端配置代码
    local cfgFile = mgr:CreateOutFile(PATH.DIR_VS_CFG .. "version.cfg");
    cfgFile:OutErlHeader();

    -- 创建客户端代码
    local luaFile = mgr:CreateOutFile(PATH.DIR_LUA_TBD .. "VersionTable.lua.txt");
    luaFile:OutLuaHeader();
    -- 导出数据到各文件中
    local tb = mgr.name2sheet["版本信息表"];
    erlFile:OutErlSource(tb);
    cfgFile:OutErlSource(tb);
    luaFile:OutLuaSource(tb);
    local app_ver, ios_res_ver, adr_res_ver, web_res_ver, is_need_kick_off = tb:GetValue(1, "app_ver", "ios_res_ver", "adr_res_ver", "web_res_ver");
    -- lua文件导出
    luaFile:Out("Tb.VersionTable = {\r\n",
        "\tapp_ver = ", app_ver, ",\r\n",
        "\tios_res_ver = ", ios_res_ver, ",\r\n",
        "\tadr_res_ver = ", adr_res_ver, ",\r\n",
        "\tweb_res_ver = ", web_res_ver, ",\r\n",
        "};"
    );

    -- erl文件导出
    erlFile:Out('-module(version).\r\n',
        '\r\n',
        '-description("version").\r\n',
        "-copyright({jzyx, 'www.jzyx.com'}).\r\n",
        "-author(tools).\r\n",
        "-compile(export_all).\r\n",
        "-compile(nowarn_export_all).\r\n",
        "-vsn(1).\r\n",
        "\r\n",
        "\n\napp_ver", "() -> ", app_ver, ".\r\n",
        "ios_res_ver() -> ", ios_res_ver, ".\r\n",
        "adr_res_ver() -> ", adr_res_ver, ".\r\n",
        "web_res_ver() -> ", web_res_ver, ".\r\n");

    -- cfg文件导出
    cfgFile:Out('\n{[gateway, calc], te_config,\r\n',
        '\t[version_config,\r\n',
        '\t\t[\r\n',
        ---"\t\t\t{app_ver, ", app_ver, "},\r\n",
        ---"\t\t\t{ios_res_ver, ", ios_res_ver, "},\r\n",
        ---"\t\t\t{adr_res_ver, ", adr_res_ver, "},\r\n",
        "\t\t\t{offset_port, ", "[\r\n");

    tb = mgr.name2sheet["服务器列表"];
    local m = {};
    for recIdx = 1, tb.recCount do
        local branch, offset_port = tb:GetValue(recIdx, "branch", "offset_port");
        if branch ~= "" and offset_port ~= 0 and offset_port ~= "" then
            table.insert(m, {branch, offset_port});
        end
    end
    for idx, v in pairs(m) do
        if idx == #m then
            cfgFile:Out(
                "\t\t\t\t{", v[1], ", ", v[2], "}\r\n"
            );
        else
            cfgFile:Out(
                "\t\t\t\t{", v[1], ", ", v[2], "},\r\n"
            );
        end
    end
    -- cfg文件导出
    cfgFile:Out(
        '\t\t\t]}\r\n',
        '\t\t],keypos1\r\n',
        '\t]\r\n',
        '}.\r\n');

    -- 关闭并保存文件
    if not mgr:CloseOutFile(luaFile) or
        not mgr:CloseOutFile(erlFile) or
        not mgr:CloseOutFile(cfgFile) then
        return false;
    end

    return true;
end