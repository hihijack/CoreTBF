--- 各种路径定义
---@class PATH
PATH = {};
--配置表基础目录
PATH.TABLE_FILE_EXT = 'jztb';
PATH.DIR_TABLE_ROOT = '../'
--- 翻译文本导出路径
PATH.DIR_RES_CONFIG = "../../Assets/GameRes/Config/Core/"
--- 多语言文件。供C#使用
PATH.LOC_STRING = PATH.DIR_RES_CONFIG .. "Language/text_zh_cn.txt"
PATH.LOC_STRING_CHECK = PATH.DIR_RES_CONFIG .. "_Language/check.txt"
--- 多语言文件代码到ID的映射表
PATH.LOC_STRING_KEY = PATH.DIR_RES_CONFIG .. "Language/text_key.txt"
--- 客户端表格导出路径
PATH.DIR_LUA_TBD = "../../Assets/Scriptslua/Table/Data/";
--- 客户端表格导出路径
PATH.DIR_LUA_TBD_CODE = "../../Assets/Scriptslua/Table/Data/IdxCodes/";
--- 存放网络相关文件的目录
PATH.DIR_LUA_INFO = "../../Assets/Scriptslua/Table/Net/";
--- 错误文件导出路径
PATH.ERR_FILE = PATH.DIR_LUA_INFO .. "Err.lua.txt";
--- erlang代码根路径
PATH.DIR_ERL_ROOT = "../../server/plugin/project/";
--- erlang表格产生的配置文件目录
PATH.DIR_ERL_CFG = "../../server_run/plugin/project/table/.cfg/";
--- erlang表格产生的表格代码文件目录
PATH.DIR_ERL_SRC = "../../server/plugin/project/table/";
--- erlang表格产生的头文件目录
PATH.DIR_ERL_HRL = "../../server/plugin/project/table/include/";
--- erlang表格产生的源码目标编译目录
PATH.DIR_ERL_TABLE_BEAM = "../../server_run/plugin/project/#/gen/.ebin/";
--- erlang表格产生的源码目标编译目录
PATH.U3D_JZXML = "../../Assets/ScriptsC#/Hotfix/Base/Editor/JZXml/Editor/";
--- erlang表格产生的版本配置文件目录
PATH.DIR_VS_CFG = "../../server_run/plugin/project/#/.cfg/";
--- client战斗lua路径
PATH.DIR_FIGHT_LUA_RESOURCE = "../../Assets/ScriptsLua/General/DoubleEnd/";
--- 服务端战斗配置相关lua路径
PATH.DIR_FIGHT_LUA_TB = "../../server_run/plugin/project/res/fight_lua/tb/";
--- 服务端战斗逻辑lua路径
PATH.DIR_FIGHT_LUA_LOGIC = "../../server_run/plugin/project/res/fight_lua/logic/";
--- 服务端战斗相关pb路径
PATH.DIR_FIGHT_LUA_PB = "../../server_run/plugin/project/res/fight_lua/pb/";
--- 物品表产生的item.js（给平台用的物品名-id文件）
PATH.DIR_ERL_ITEM_JS = "../../server_center/plugin/center_service/project/.res/";

---PB与C#配置表相关路径
--- 配置表表头导出proto.txt路径
PATH.DIR_PROTO = "./proto/";
--- proto导出对应的C#文件目录（对应 proto.txt ）
PATH.DIR_CSHARP_OUTPUT = "../../Assets/ScriptsC#/Table/Data/Table/";
--- 配置表内容导出二进制表格数据的根目录
PATH.DIR_PB_BIN_OUTPUT = "../../Assets/GameRes/Table/";
PATH.DIR_PB_BIN_OUTPUT_FOR_PACKAGE = "../Data/Asset/";
--- C#配置表访问类导出路径
PATH.PATH_CSHARP_TABLE_ACCESS = "../../Assets/ScriptsC#/Table/Data/Table/TbAccess.cs";
--- C#配置表类映射
PATH.PATH_CSHARP_TABLE_TYPE_MAP = "../../Assets/ScriptsC#/Table/Data/Table/TbType.cs";
--- C#自定义函数导出路径，在不同的分层目录下
PATH.PATH_CSHARP_TABLE_FUNC_DEF = "../../Assets/ScriptsC#/Table/Data/Table/TableFun.Def.cs";
--- C#自定义函数导出路径，在不同的分层目录下
PATH.PATH_CSHARP_TABLE_FUNC_GEN = "../../Assets/ScriptsC#/Table/Data/Table/TableFun.cs";
--- C#导出Ext扩展字段访问类
PATH.PATH_CSHARP_TABLE_EXT_VALUE_ACCESS = "../../Assets/ScriptsC#/Table/Data/Table/ExtValueAccess.cs";