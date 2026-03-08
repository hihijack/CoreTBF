--- 导表工具主脚本
---@author shanggjm

--==============================================================
-- 加载基础配置
--==============================================================
require("jit").off();
collectgarbage("stop")
require("path")
require("lua2server")
require("base")
requireDir("common/"); -- 加载通用脚本

--==============================================================
-- 加载工作流集合
--==============================================================
--- 工作流集合
Works = {};
Works.ExportPbFlag = false
requireDir("works/"); -- 加载各个工作流程(只是加载并不执行，具体执行由工作函数进行）

--==============================================================
-- 收集启动参数
--==============================================================

local ARGS={};
for _, v in ipairs(App.GetArgs()) do
    ARGS[v] = true;
end

local ARGS = {
    --- 成功时不要 Sleep 2秒
    NO_SLEEP = ARGS["-nosleep"] == true;
    --- 失败时不要 Pause 住
    NO_PAUSE = ARGS["-nopause"] == true;
}

ToolLog("===Appargs: %s", table.concat(App.GetArgs(), " ", 2));

--==============================================================
-- 定义工作项
--==============================================================
---导表主流程的代码
local function NormalWork()
    -- 以下文件的文件都是脚本生成的
    -- 记录以下目录中的指定扩展名的所有文件，在后续导出过程中有涉及的文件会从缓存中移除
    -- 缓存中最后剩下的，则是整个导出过程中都没有碰到的文件，表示没用的文件，直接移除
    -- 成功后会调用 FileTick.ClearFiles() 进行清理
    -- 里面会创建目录
    FileTick.AddDir(PATH.DIR_LUA_TBD, "txt");
    FileTick.AddDir(PATH.DIR_LUA_TBD_CODE, "txt");
    FileTick.AddDir(PATH.DIR_ERL_SRC, "erl");
    FileTick.AddDir(PATH.DIR_ERL_HRL, "hrl");
    FileTick.AddDir(PATH.DIR_ERL_CFG, "cfg");
    FileTick.AddDir(PATH.DIR_FIGHT_LUA_TB, "lua");

    -- 创建必要的目录
    lfs.EnsureDir(PATH.DIR_LUA_INFO)

    
    ---测试：写一段二进制数据        by linh
    -- local pb = require('pb')
    -- local protoc = require('works/protoc')
    -- local chunk = [[
    -- message chat_msg_params {
    --     optional uint64 receive_role_id = 1;
    --     optional bool system_msg_server_save = 2;
    --     optional int64 pic_emoji_tid = 3;
    -- } ]]
    -- local pbdata = protoc.new():compile(chunk, 'chat_msg_params')
    -- pb.load(pbdata)
    -- local chat_msg = {
    --     receive_role_id = 99999,
    --     system_msg_server_save = true,
    --     pic_emoji_tid = 9999999
    -- }
    -- local content = pb.encode('chat_msg_params', chat_msg)
    
    -- local len = string.len(content)
    -- local file = mgr:CreateOutFile("D://test2.bin");
    -- print("write it ! value: ", len, type(len))
    -- --file:OutInt(len)           --11
    -- print("write it 2!")
    -- file:Out(content)
    -- print("write it 3!")
    -- mgr:CloseOutFile(file, true);

    -- local file = io.open("D://test2.bin", "rb")
    -- if file then
    --     local binaryData = file:read("*all")  -- 读取整个文件
    --     local a = pb.decode('chat_msg_params', binaryData)
    --     printTable(a)
    --     file:close()
    -- end
    
    -- print("write test.bin success!!!")

    Works.ExportPbFlag = false
    --导出其他
    return Works.LoadCustomType()  -- 加载自定义类型
            and Works.LoadTables() -- 加载表格
            --and Works.ExportItemJS() --表格检测
            and Works.ExportLuaData() -- 导lua数据
            --and Works.ExportSLuaData() -- 导Slua数据
            --and Works.ExportErlCode() -- 导erlang代码
            and Works.ExportErlCodeCfg() -- 导CodeCfg代码
            and Works.ExportConst() -- 导出常量集合
            and Works.ExportErrorData() -- 导出错误定义
            and Works.ExportNamePage() -- 导出名字工具
            --and Works.ExportNamePageCSV() -- 导出名字csv工具
            --and Works.ExportFormula() -- 导出公式表
            --and Works.ExportBuffType() -- 导出Buff类型
            --and Works.ExportRichTextTag() -- 导出富文本标签
            --and Works.ExportLocString() -- 导出翻译文本
            --and Works.ExportLocStringCheck() -- 导出翻译文本供敏感词检查
            --and Works.ExportEditorNameList() -- 导出JZXmlName文本
            and Works.ExportEditorNameTables() -- 导出表格名-表格tid和名称映射的lua表名和Editor名字
            --and Works.ExportVersion() -- 导出版本信息
            and Works.ExportAssetConfigData()-- 导出客户端资源配置
            --and Works.ExportBIEvent()-- 导出服务端bi changereason信息
            and Works.ExportTableProto() -- 导表结构proto
            and Works.ExportCSharpProtoClass() --导出C#层的proto类（表结构类）
            and Works.ExportProtobufBinary() -- 导出protobuf二进制数据
            and Works.ExportCSharpTableAccess() --导出C#层配置表访问类
            and Works.ExportCSharpTypeMap() --导出C#层的配置类映射表（以便可以遍历后全部加载）
            and Works.ExportCSharpExtValueAccess() --导出C#层表格扩展字段访问类
            and FileTick.ClearFiles() -- 清理无用文件
            and Works.DelUnusedBeam() -- 删除多余和文件时间超系统时间的beam
            --and Works.ExportUidCfg() -- 导出唯一ID配置信息
            and Works.RunTbValidCheck() --表格检测
            and true; -- 加这行只为了这个分号
end

--==============================================================
-- 根据参数执行具体工作项
--==============================================================
return runWork(NormalWork, "导表", "db", not ARGS.NO_SLEEP, not ARGS.NO_PAUSE);