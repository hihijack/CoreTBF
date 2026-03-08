---
--- lfs库API
--- 本文件不用于执行，只用于 IDE 提醒使用
---@author shanggjm
---

local unused = function(...) end

--------------------------------------------------------
--- lfs 库
---@class lfs
local lfs = {};

---@class FileInfo
---@field mode string @see lfs.FileMode
---@field access string
---@field change string
---@field modification string
---@field size number

--- 取文件/目录属性信息
---@overload fun(path:string):FileInfo
---@param path string
---@param attrName string @属性名或属性集（可选）
---@return string
function lfs.GetFileInfo(path, attrName) unused(path, attrName) end;

--- 取当前路径
---@return string|nil,string
function lfs.GetCurrentDir() end;

--- 设置当前路径
---@param path string
---@return boolean|nil,string
function lfs.ChangeDir(path) unused(path) end;

--- 取当前路径内容迭代器（用于for)
---@param path string
---@return fun(tbl: string):string | nil,string
function lfs.DirIterator(path) unused(path) end;

--- 创建文件夹
---@param path string
---@return boolean|nil,string
function lfs.MakeDir(path) unused(path) end;

--- 删除文件夹
---@param path string
---@return boolean|nil,string
function lfs.RemoveDir(path) unused(path) end;

--- 对文件/目录进行touch
---@param path string
---@return boolean|nil,string
function lfs.Touch(path) unused(path) end;
