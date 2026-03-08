---
--- lfs 库的一些扩展
---@author shanggjm

--- 相关定义
lfs.FileMode = {
    file = "file",
    directory = "directory"
}

lfs.FileAttr = {
    mode = "mode",
    access = "access",
    change = "change",
    modification = "modification",
    size = "size"
};

---文件遍历迭代器
---@overload fun(dir:string, sub:boolean):fun():string,string
---@param dir string @目录
---@param sub boolean @是否包括子目录
---@param ext string @扩展名过滤
---@return fun():string,string
function lfs.Files(dir, sub, ext)
    ext = (ext ~= nil and ext ~= "") and "%."..ext.."$" or nil;
    if dir:find("[/\\]$") == nil then
        dir = dir .. "/";
    end

    local index = 1;
    local dirPathStack = {""};
    local it,ud = lfs.DirIterator(dir);
    local dirItStack = {it};
    local dirUdStack = {ud};

    return function ()
        while index > 0 do
            local file, isDir = dirItStack[index](dirUdStack[index]);
            if file ~= nil then
                if isDir then
                    if file ~= "." and file ~= ".." and sub then
                        index = index + 1;
                        dirPathStack[index] = dirPathStack[index - 1] .. file.."/";
                        local it2,ud2 = lfs.DirIterator(dir .. dirPathStack[index]);
                        dirItStack[index] = it2;
                        dirUdStack[index] = ud2;
                    end
                else
                    if ext == nil or file:find(ext) ~= nil then
                        return dirPathStack[index], file;
                    end
                end
            else
                dirItStack[index] = nil;
                dirUdStack[index] = nil;
                index = index - 1;
            end
        end
        return nil;
    end
end



---@overload fun(dir:string):fun():string,string
---@param dir string
---@param sub boolean
---@return fun():string,string
function lfs.Dirs(dir, sub)
    local index = 1;
    local dirPathStack = {""};
    local it,ud = lfs.DirIterator(dir);
    local dirItStack = {it};
    local dirUdStack = {ud};

    return function ()
        while index > 0 do
            local file, isDir = dirItStack[index](dirUdStack[index]);
            if file ~= nil then
                if isDir and  file ~= "." and file ~= ".." then
                    local path = dirPathStack[index];
                    if sub == true then
                        index = index + 1;
                        dirPathStack[index] = dirPathStack[index - 1] .. file.."/";
                        local it2,ud2 = lfs.DirIterator(dir .. dirPathStack[index]);
                        dirItStack[index] = it2;
                        dirUdStack[index] = ud2;
                    end
                    return path, file;
                end
            else
                dirItStack[index] = nil;
                dirUdStack[index] = nil;
                index = index - 1;
            end
        end
        return nil;
    end
end


--- 检查目录是否存在(如果是文件视为不存在)
---@param dir string @目录
function lfs.ExistDir(dir)
    if dir:sub(-1,-1) == "/" then
        dir = dir:sub(1,-2);
    end
    return lfs.GetFileInfo(dir, lfs.FileAttr.mode) == lfs.FileMode.directory;
end

--- 检查目录，不存在就创建
---@param dir string @目录
function lfs.EnsureDir(dir)
    if lfs.ExistDir(dir) then
        return true;
    end
    local ret, _, parentDir = dir:find("(.+/).*/");
    if ret then
        lfs.EnsureDir(parentDir);
    end
    lfs.MakeDir(dir);
    return true;
end

--- 截取文件路径，返回目录、文件名
---@param fileFilePath string
---@return string, string @目录 和 文件名
function lfs.GetDirAndFileName(fileFilePath)
    local strDir = ""
    local strFileName = ""
    string.gsub(fileFilePath, "(.-)([^/]-([^%.]+))$", function(arg1, arg2)
        strDir = arg1
        strFileName = arg2
    end)

    return strDir, strFileName
end

--- 检查文件是否是指定的扩展名
---@param filePath string
---@param ext string
---@return boolean
function lfs.IsAppointedExtension(filePath, ext)
    local extLen = ext:len();
    return filePath:len() > extLen and string.sub(filePath, filePath:len() - extLen + 1) == ext;
end
