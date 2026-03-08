--- 检查引用主脚本
---@author shanggjm
--- 使用命令：
--- MgTool $findUnref.lua [-a] [-f] [-r] [表名1 表名2 ...]
---  -a 未被引用的记录涉及的具体ID和名字及所在的文件名和分页名一起显示
---  -f 只列出所有记录都未被引用的配置表
---  -r 递归处理，即会多次排除未被引用记录所引用的项
---
--- 例子：
---  1.查看有名字列的表，完全没有被引用的清单
---    MgTool $fineUnref.lua -f
---
---  2.查看有名字列的表，完全没有被引用的清单及所在文件
---    MgTool $fineUnref.lua -f -a
---
---  3.查看所有表未被引用的概况
---    MgTool $findUnref.lua
---
---  4.查找任务表和物品表未被直接引用的记录详单
---    MgTool $findUnref.lua -a 任务表 物品表

--==============================================================
-- 加载基础配置
--==============================================================
require("path")
require("base")
require("TempRefMgr"); -- 临时用的引用模块
requireDir("common/"); -- 通用支持

--==============================================================
-- 工作流集合(通过导表过程收集自定义类型导出期而非检查期的引用处理）
--==============================================================
Works = {};
requireDir("works/"); -- 各工作流

--==============================================================
-- 全局数据和定义
--==============================================================
local SHOW_MODE = { table = 1, all = 2 }
--- 结果展示模式
local G_SHOW_ALL = false;
--- 递归处理
local G_RECURSIVE = false;
--- 白名单
local G_WHITE_TABLES = {};
--- 只展示全被未引用的记录
local G_SHOW_FULL_UNREF = false;

--==============================================================
-- 参数处理
--==============================================================
do
    local cfg = {
        a = { desc = "显示涉及记录" };
        f = { desc = "显示全部记录未被引用的表" };
        b = { desc = "黑名单模式" };
        r = { desc = "递归检查" };
    };
    -- 为了代码提醒偷懒写
    local args, list = tempParseArgs(cfg);
    if args == nil then
        return 1;
    end

    -- 显示全部信息
    G_SHOW_ALL = args.a;
    -- 处理递归
    G_RECURSIVE = args.r;
    -- 全部未引用
    G_SHOW_FULL_UNREF = args.f
    -- 收集文件列表
    for _, v in ipairs(list) do
        G_WHITE_TABLES[v] = true;
    end
end


--==============================================================
-- 检查的主函数
--==============================================================
local function Work()
    --加载表
    if not Works.LoadCustomType() or not Works.LoadTables() or not REF_MGR.LoadRefWhiteList() then
        return false;
    end

    --- 这里是【引用】的判断规则
    --- 1. 有配置CodeName的记录，会建议自引用关系（无法递归消除的）
    --- 2. 名字在其他 $表名 列中进行了配置
    --- 3. 自定义类型解析过程中涉及引用时，调用 sheet:GetNameById() 接口时，可以建议引用关系
    --- 4. 自定义类型导出过程中的引用建立，目前直接调用导表过程去触发引用记录
    ---
    --- 特别注意：
    --- 1. 如果ID只是在另一个表的ID列引用，则不算是引用
    --- 2. 对于没有 @name 列的表（即不可能被关联的表）不进行自身的引用检查

    --==============================================================
    -- 遍历所有表
    REF_MGR.CollectBaseRef(false);

    --==============================================================
    -- 递归处理引用清理
    --==============================================================
    if G_RECURSIVE then
        REF_MGR.RecursiveClearRef();
    end

    --==============================================================
    -- 收集在导出时才处理的自定义数据，还是需要跑一下数据生成才能知道
    -- 收集差异数据，不收集忽略的表以及没有名字列的表
    -- 再次遍历所有表，列出所有未被引用的表+ID+名字（\t分隔）
    for _, sheet in ipairs(mgr.sheets) do
        if (G_SHOW_FULL_UNREF or next(G_WHITE_TABLES) == nil or G_WHITE_TABLES[sheet.name] == true) and sheet.nameField ~= nil then
            local idList = sheet:GetIdList();
            local lackIdList = {};
            for recIdx, id in ipairs(idList) do
                if not REF_MGR.IsLinked(sheet, id) then
                    table.insert(lackIdList, recIdx);
                end
            end
            if G_SHOW_FULL_UNREF then
                if #lackIdList == sheet.recCount then
                    if G_SHOW_ALL then
                        ToolLog("[%s] 全表未被引用，记录数：%s, 涉及文件：", sheet.name, sheet.recCount);
                        for _, fileName in ipairs(sheet.fileNames) do
                            ToolLog("  - %s[%s]", fileName:sub(4),  table.concat(sheet.filePages[fileName], "]["));
                        end
                    else
                        ToolLog("[%s] 全表未被引用，记录数：%s：", sheet.name, sheet.recCount);
                    end
                end
            elseif lackIdList[1] ~= nil then
                ToolLog("[%s]  未被引用的记录共 %s/%s 条", sheet.name, #lackIdList, sheet.recCount);
                if G_SHOW_ALL then
                    ToolLog(" 未被引用的ID及关联名");
                    local lastFile, lastPage;
                    for _, recIdx in ipairs(lackIdList) do
                        local addr, page, file = sheet:GetCellAddr(recIdx, sheet.idField.code, 1);
                        if file ~= lastFile or page ~= lastPage then
                            lastFile = file;
                            lastPage = page;
                            ToolLog(" 源文件: %s[%s]", file:sub(4), page);
                        end
                        ToolLog("  * %s [%s]   位置[%s]", idList[recIdx], sheet.nameField:GetValue(recIdx), addr);
                    end
                end
            end
        end
    end

    return true;
end

--- 执行检查
return runWork(Work, "检查未引用项", "db", false, false);