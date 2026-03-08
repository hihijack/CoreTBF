--- 输出日志
---@param format string
---@vararg *
function ToolLog(format, ...)
    print(string.format(format, ...));
end

--- 遍历加载指定文件夹中的脚本
---@param dirPath string @脚本目录，相对于脚本工具
function requireDir(dirPath)
    local last = string.sub(dirPath, -1, -1);
    if last ~= "/" and last ~= "\\" then
        dirPath = dirPath .. "/";
    end
    -- 这时还没有 lfsExt 文件，需要使用 lfs.DirIterator 来加载
    for fileName, isDir in lfs.DirIterator(dirPath) do
        if not isDir and fileName:find("%.lua$") then
            require(dirPath .. fileName:sub(1, -5)); -- 去掉文件名的 .lua
        end
    end
end

--- 解析参数到 argObj 中
--- 临时写法，待改进
---@param cfgMap table<string, {key:string, tick:string}> 参数定义
---@return table<string, boolean>, string[]
function tempParseArgs(cfgMap)
    ---参数重复标记（同一个参数只能指定一次，可以用 tick 强关联到另一个参数上）
    local argTickMap = { };
    local args = {};
    local list = {};
    for k,_ in pairs(cfgMap) do
        args[k] = false;
    end

    local args = App.GetArgs();
    for i = 2, #args do
        local arg = args[i];
        -- "-" 开头做为选项处理
        if arg:sub(1,1) == "-" then
            -- 获取参数
            local prefix = arg:sub(2);
            local cfg = cfgMap[prefix];
            if not cfg then
                ToolLog("无效参数:%s", arg);
                return nil;
            end
            -- 检查重复参数
            local tick = cfg.tick or prefix;
            if argTickMap[tick] then
                ToolLog("重复参数:%s", arg);
                return nil;
            end
            argTickMap[tick] = true;
            args[prefix] = true;
        else
            -- 非减号开头，直接收集
            table.insert(list, arg);
        end
    end
    return args, list;
end

--- 在保护环境下执行一个脚本，并计时，报错时展示报错内容
---@param workFn fun():boolean @工作函数
---@param name string @工作项名字
---@param outCacheName string @OutFile的缓存文件名
---@param sleepOnSuccess boolean @成功后是否 Sleep 2秒
---@param pauseOnFail boolean @失败时，是否 Pause 住等用户按键
---@return number
function runWork(workFn, name, outCacheName, sleepOnSuccess, pauseOnFail)
    local startTime = os.clock();
    ToolLog("%s...开始", name or "生成")
    if outCacheName then
        -- 加载文件结果缓存，在导出成功后会记录所有产物文件的信息
        -- 使用 COutFile 写文件时，如果写出的数据和磁盘上的一样则没必要进行写出操作
        -- 导出成功后，会使用 Sheet.COutFile.SaveCache() 进行信息保存
        Sheet.COutFile.LoadCache(outCacheName);
    end

    -- 运行工作，获取执行结果（是否异常）和返回的逻辑结果(boolean)
    local callSuccess, returns = xpcall(workFn, debug.traceback);

    if outCacheName then
        Sheet.COutFile.SaveCache(); -- 处理成功写出文件结果缓存
    end

    local endTime = os.clock();

    if not callSuccess then
        ToolLog("联系开发同学查看导表脚本问题：\n" .. returns);
    end

    if callSuccess and returns then
        if sleepOnSuccess then
            ToolLog("%s完成，2秒后关闭，总耗时 %.4f 秒（占用内存%.2fMB)", name or "生成", endTime - startTime, collectgarbage("count") / 1024);
            App.Sleep(2);
        else
            ToolLog("%s完成，总耗时 %.4f 秒（占用内存%.2fMB)", name or "生成", endTime - startTime, collectgarbage("count") / 1024);
        end
        return 0; -- 执行成功，且返回值是 0
    else
        if pauseOnFail then
            App.Pause();
        end
        return 1;
    end
end