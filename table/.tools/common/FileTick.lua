--- 文件收集类，用于清理不再导出的文件
--- 先收集导出目录里的所有文件，在写出文件时，清除对应的文件
--- 在处理完后，如果还有剩下的文件，说明是没有导出过的文件，直接清理
---@author shanggjm

local fileMaps = {};

FileTick = {};

--- 收集目录下的所有文件
---@overload fun(dir):void
---@param dir string @目录
---@param ext string @扩展名
function FileTick.AddDir(dir, ext)
    lfs.EnsureDir(dir);
    for rela, fileName in lfs.Files(dir, false, ext) do
        fileMaps[dir..rela..fileName] = false;
    end
end

--- 收集指定的文件
---@param filePath string @文件路径
function FileTick.AddFile(filePath)
    fileMaps[filePath] = false;
end

---清除文件
---@param file string @文件
function FileTick.RemoveFile(file)
    fileMaps[file] = nil;
end

---清除剩下的文件
---@return boolean
function FileTick.ClearFiles()
    for file,_ in pairs(fileMaps) do
        os.remove(file);
        print("delete", file);
    end
    return true;
end