--- 导出唯一ID配置信息

function Works.ExportUidCfg()
    -- 创建服务端配置代码
    local cfgFile = mgr:CreateOutFile(PATH.DIR_VS_CFG .. "uid.cfg");
    cfgFile:OutErlHeader();

    -- 导出数据到各文件中
    local tb = mgr.name2sheet["唯一ID表"];
    cfgFile:OutErlSource(tb);

    cfgFile:Out('\r\n',
        '%%==========================\r\n',
        '%% 唯一ID表\r\n',
        '%% 存储每种类型的唯一ID分配进度，用于获取指定类型的唯一ID\r\n',
        '%%==========================\r\n',
        '{global, UidTab, \'util_uid\'}.\r\n\r\n',
        '%% 2021-9-1 开始计数（秒级时间戳）\r\n',
        '{[], init, {te_uid, start, [1630425600]}}.\r\n\r\n',
        '{[calc], te_unique_int, [db, db]}.     %% 设置数据读取器\r\n',
        '%%==========================\r\n',
        '%% 设置指定类型UID配置\r\n',
        '%%==========================\r\n'
    );

    local line = "";
    for recIdx = 1, tb.recCount do
        local tid, name, start, cacheCount = tb:GetValue(recIdx, "tid", "name", "start", "cache_count");
        line = string.format("{[calc], te_unique_int, [UidTab, %d, %d, %d]}. \t%%%% %s\r\n", tid, start, cacheCount, name);
        cfgFile:Out(line);
    end

    -- 关闭并保存文件
    if not mgr:CloseOutFile(cfgFile) then
        return false;
    end

    return true;
end