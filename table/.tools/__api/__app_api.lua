---
--- App库API
--- 本文件不用于执行，只用于 IDE 提醒使用
---@author shanggjm
---

local unused = function(...) end

--------------------------------------------------------
--- App 库
---@class App
local App = {};

--- 取启动参数
---@return string[]
function App.GetArgs() end;

--- 取入口脚本文件名，默认为 main.lua
---@return string
function App.GetEntry() end;

--- 当前控制台输出编码是否为 GBK（Windows下默认的chcp是936,表示用GBK编码输出）
---@return boolean
function App.IsGBKOut() end;

--- 当前操作系统的路径编码是否GBK
function App.IsGBKPath() end;

--- 取文件CRC
---@param filePath string
---@return number
function App.CRC16(filePath) unused(filePath) end;

--- 对字符串进行md5
---@param str string
---@return string
function App.Md5Str(str) unused(str) end;

--- 是否windows
---@return boolean
function App.IsWindows() end;

--- Sleep功能
---@param second number
function App.Sleep(second) unused(second) end;

--- 任意键继续
function App.Pause() end

---创建一个文件记录库
---@param dbName string
---@return App.FileDB
function App.CreateFileDB(dbName) unused(dbName) end;

---关闭FileDB
---@param db App.FileDB
function App.CloseFileDB(db) unused(db) end;

--------------------------------------------------------
--- FileDB 库，用于记录文件是否变化

---@class App.FileDB
local FileDB = {};
---@type App.FileDB
App.FileDB = FileDB;

---加载之前的缓存
---@return boolean
function FileDB:Load() end;

---保存信息到文件里
---@return boolean
function FileDB:Save() end;

---检查文件和之前记录是否发生了变化
---@overload fun(filePath:string):boolean
---@param filePath string @目标文件路径
---@param updateIfDiff boolean @变化后是否要更新信息（相当时如果变化调用一次Update)
---@return boolean
function FileDB:IsSameAsLast(filePath, updateIfDiff) unused(filePath, updateIfDiff) end;

---将文件信息更新到缓存里
---@param filePath string @目标文件路径
---@return boolean
function FileDB:Update(filePath) unused(filePath) end;
