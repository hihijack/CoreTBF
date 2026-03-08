local GROUP_NAME = "C"
local tick = {}
local CopyTick = {};

--- 当前环境是否Windows
local IsWindows = App.IsWindows();

local function DoCopy(srcFile, dstFile)
    local result
    if IsWindows then
        srcFile = srcFile:gsub("/", "\\")
        dstFile = dstFile:gsub("/", "\\")
        result = os.execute('copy /Y "' .. srcFile .. '" "' .. dstFile .. '"')
    else
        result = os.execute('cp "' .. srcFile .. '" "' .. dstFile .. '"')
    end

    if result ~= 0 then
        ToolLog("复制文件失败，请检查：\n%s -> %s", srcFile, dstFile);
        return false
    end
    return true
end

local function ClearFile(dir, ext)
    -- 再分析下目录路径下，哪些是这次没有涉及的 lua
    for _, luaName in lfs.Files(dir, false, ext) do
        if not CopyTick[luaName] then
            --ToolLog("测试打印：移除 %s", luaName);
            os.remove(dir .. luaName);
        end
    end
end

--- 路径下文件拷贝
local function AddCopyDir(dir, copyFile, ext)
    for _, name in lfs.Dirs(dir) do
        AddCopyDir(dir .. name .. "/", copyFile, ext)
    end
    for _, nameFile in lfs.Files(dir, false, ext) do
        if lfs.IsAppointedExtension(nameFile, ext) then
            copyFile[nameFile] = dir
        end
    end
end

--- 获取所有拷贝文件
local function GetCopyFile()
    local copyFile = {};
    -- 遍历拷贝配置
    for key, info in pairs(LUA2SERVER) do
        copyFile[key] = {};
        for _, path in ipairs(info.file) do
            if lfs.IsAppointedExtension(path, info.ext) then
                local dir, nameFile = lfs.GetDirAndFileName(path);
                copyFile[key][nameFile] = dir;
            elseif path:len() > 1 and string.sub(path, path:len() - 1 + 1) == "/" then
                AddCopyDir(path, copyFile[key], info.ext);
            else
                ToolLog('错误的lua拷贝路径：' .. path .. ', 类型：' .. key);
            end
        end
    end
    return copyFile;
end

--- 拷贝战斗lua
function Works.CopyLuaToServer()
    ToolLog("拷贝lua到服务器..." )
    -- 创建服务端战斗lua

    CopyTick = {};
    local fileDB = App.CreateFileDB("copyLuaToServerdb")
    fileDB:Load()

    --- 遍历lua拷贝代码
    local copyFile = GetCopyFile();
    for key, tab in pairs(copyFile) do
        local info = LUA2SERVER[key];
        lfs.EnsureDir(info.path)

        for nameFile, src in pairs(tab) do
            local srcFile = src .. nameFile;
            local newName;
            if info.extNew and not (info.extNew == info.ext) then
                newName = nameFile:gsub(info.ext, info.extNew);
            else
                newName = nameFile;
            end
            local dstFile = info.path .. newName
            CopyTick[newName] = true
            if (not fileDB:IsSameAsLast(srcFile) or not fileDB:IsSameAsLast(dstFile)) then
                if not DoCopy(srcFile, dstFile) then
                    return false
                end
                fileDB:Update(srcFile);
                fileDB:Update(dstFile);
            end
        end

        ClearFile(info.path, info.extNew or info.ext)
    end

    fileDB:Save();
    App.CloseFileDB(fileDB);

    return true
end
