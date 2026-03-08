---
--- Sheet库API
--- 本文件不用于执行，只用于 IDE 提醒使用
---@author shanggjm
---

local unused = function(...) end

--------------------------------------------------------
--- Sheet 库
---@class Sheet
Sheet = {}

--- 取错误信息文本
--- @return string
function Sheet.GetErrorText() end;

--------------------------------------------------------
--- 字段类型
---@alias SheetEFT number
Sheet.EFT_RelID = 0;         -- 关联其他表ID格式
Sheet.EFT_Int = 1;           -- 整数格式
Sheet.EFT_Hex = 2;           -- 16进制整数格式
Sheet.EFT_Float = 3;         -- 小数格式
Sheet.EFT_String = 4;        -- 文本格式
Sheet.EFT_Enum = 5;          -- 枚举格式
Sheet.EFT_EnumBit = 6;       -- 位枚举格式
Sheet.EFT_Bool = 7;          -- 布尔值格式
Sheet.EFT_Custom = 8;        -- 自定义格式
Sheet.EFT_IDCollector = 9;   -- ID整合列

--------------------------------------------------------
--- 字段值类型
---@alias SheetEFVT number
Sheet.EFVT_None = 0;         -- 无效类型
Sheet.EFVT_Int = 1;          -- 整数
Sheet.EFVT_Float = 2;        -- 小数
Sheet.EFVT_String = 3;       -- 字符串
Sheet.EFVT_Bool = 4;         -- 布尔值
Sheet.EFVT_LuaData = 5;      -- 自定义类型支持返回Lua数据

--------------------------------------------------------
---@class Sheet.COutFile
local COutFile = {};
---@type Sheet.COutFile
Sheet.COutFile = OutFile;

--- 输出内容
--- 支持不定参数
--- 不定参数传入文本或数字，直接写出
--- 不定参数传入数组时，下一个参数将当做分隔符用，省掉 concat 的成本
--- 例子： f:Out("aaa", 123, {"d", 3, 5}, ",", "abc")
--- 结果是： aaa123d,3,5abc
function COutFile:Out(...) end

--- 获取写出文件的当前位置，后续可以使用 BackTo 进行复位
---@return number
function COutFile:TickPos() end

--- 回退到指定位置
---@param pos number 正数表示绝对位置，负数表示相对位置，0表示清空
---@return boolean 如果参数无效，则会返回 false
--- 可以先用 TickPos 记录位置再使用这个函数
--- 也可以直接传负责清掉最后的N个字符
function COutFile:BackTo(pos) unused(pos) end

--- 如果写出的数据是以 str 结尾，替换为 replStr
---@param str string
---@param replStr string
---@return boolean 如果参数无效，则会返回 false
function COutFile:ReplaceEnd(str,replStr) unused(str,replStr) end

--- 拼接另一个 COutFile 的内容
--- 要求目标文件的名字必须为空，即创建时不能指定文件名
---@param file Sheet.COutFile
function COutFile:RushFile(file) unused(file) end

--- 文件是否为空
--- @return boolean
function COutFile:IsEmpty() end

--- 加载文件结果缓存，在导出成功后会记录所有产物文件的信息
--- 使用 COutFile 写文件时，如果写出的数据和磁盘上的一样则没必要进行写出操作
--- 生成文件成功后，会使用 Sheet.COutFile.SaveCache() 进行信息保存（无返回值）
function COutFile.LoadCache() end
function COutFile.SaveCache() end

--------------------------------------------------------
---@class Sheet.CSheetMgr
local CSheetMgr = {
    ---全部表格
    ---@type Sheet.CSheet[]
    sheets = nil,
    ---名字到表格的映射
    ---@type table<string, Sheet.CSheet>
    name2sheet = nil,
}
Sheet.CSheetMgr = CSheetMgr;

--------------------------------------------------------

---字段
---@class Sheet.CField
local CField = {
    ---是否ID列
    ---@type boolean
    isID = false,
    ---是否名字列
    ---@type boolean
    isName = false,
    ---字段代码
    ---@type string
    code = nil,
    ---字段名
    ---@type string
    name = nil,
    --- 字段类型
    ---@type number
    type = Sheet.EFT_Int,
    ---字段类型附加文本
    ---@type string
    typeName = "",
    ---字段类型备注
    ---@type string
    typeComment = "",
    ---值类型
    ---@type number
    valueType = Sheet.EFVT_Int,
    --- 是否数组
    ---@type boolean
    isArray = nil,
    --- 数组关联列
    ---@type string
    linkArrayCode = nil,
    --- 自定义类型名字
    ---@type string
    customTypeName = nil,
    --- 关联的表名
    ---@type string
    relationName = nil,
    --- 关联的表的根表名
    ---@type string
    relationRootName = nil,
    ---枚举信息
    ---@type {name:string, code:string, value:number}[]
    enums = nil,
    ---附加属性
    ---@type table<string, string>
    params = nil,
    ---所属表
    ---@type Sheet.CSheet
    sheet = nil,
};
Sheet.CField = CField;

---判断字段是否在指定分组导出
---@param groupName string
---@return boolean
function CField:HasGroup(groupName) unused(groupName) end;

---判断指定数据在配置表上是否是空值（自定义类型永远返回false）
---@overload fun(recIdx:number):boolean
---@param recIdx number
---@param subIdx number @数组列的下标（一般不适用）
---@return boolean
function CField:IsEmpty(recIdx,subIdx) unused(recIdx,subIdx) end;

---取值(记录索引)
---单列值：取回值，参数有误则取nil
---数组：取回整个数组，参数有误则取nil
---如果只要取数组中某个值，可以传入 subIdx
---@param recIdx number
---@param subIdx number
---@return any
---@overload fun(recIdx:number):any
function CField:GetValue(recIdx, subIdx) unused(recIdx, subIdx) end;

--------------------------------------------------------
---索引信息
---@class Sheet.CSheetIndex
local CSheetIndex = {
    ---列数组
    ---@type Sheet.CField[]
    fields = nil
};
Sheet.CSheetIndex = CSheetIndex;

---判断索引是否在指定分组导出
---@param groupName string
---@return boolean
function CSheetIndex:HasGroup(groupName) unused(groupName) end;

--------------------------------------------------------
---聚合信息
---@class Sheet.CSheetCollector
local CSheetCollector = {
    ---列数组
    ---@type Sheet.CField[]
    fields = nil,
    ---数据
    ---@type {recIdx:number, ids:number[]}[]
    list = nil,
};
Sheet.CSheetCollector = CSheetCollector;

---判断聚合是否在指定分组导出
---@param groupName string
---@return boolean
function CSheetCollector:HasGroup(groupName) unused(groupName) end;

--------------------------------------------------------
---数据表
---@class Sheet.CSheet
local CSheet = {
    ---表名
    ---@type string
    name = "",
    ---文件名
    ---@type string
    fileName = "",
    ---文件名(首次出现在文件的哪个切页)
    ---@type string
    pageName = "",
    ---这个表涉及的所有文件名，用这个文件名可以在filePages里查其中的分页列表
    ---@type string[]
    fileNames = {},
    ---这个表涉及的所有文件及分页列表，key是文件名，值是分页名
    ---@type table<string, string[]>
    filePages = {},
    ---全部字段
    ---@type Sheet.CField[]
    fields = nil,
    ---索引字段
    ---@type Sheet.CSheetIndex[]
    indices = nil,
    ---聚合字段
    ---@type Sheet.CSheetCollector[]
    collectors = nil,
    ---代码到字段
    ---@type table<string,Sheet.CField>
    code2field = nil,
    ---名字到字段
    ---@type table<string,Sheet.CField>
    name2field = nil,
    ---ID字段
    ---@type Sheet.CField
    idField = nil,
    ---名字字段
    ---@type Sheet.CField
    nameField = nil,
    ---记录数
    ---@type number
    recCount = nil,
};
Sheet.CSheet = CSheet;

--- 取表的方案参数
---@param groupName string @分组名
---@return string
function CSheet:GetGroupCode(groupName) unused(groupName) end;

--- 取记录索引(ID or Name)
--- @param idOrName number|string
--- @return number @错误返回0
function CSheet:GetRecIdx(idOrName) unused(idOrName) end;
--- 取记录ID(索引)
--- @param recIdx number
--- @return number @错误返回-1
function CSheet:GetRecID(recIdx) unused(recIdx) end;
--- 取记录名字(索引)
--- @param recIdx number
--- @return number @错误返回nil
function CSheet:GetRecName(recIdx) unused(recIdx) end;
--- 取记录值(索引)
--- 不定参数可以传字段名，也能传字段名数组
--- @param recIdx number
--- @vararg string | string[]
--- @return any | any[]
function CSheet:GetValue(recIdx, ...) unused(recIdx) end;
--- 表是否存在分组
--- @param groupName string @分组名
--- @return boolean
function CSheet:HasGroup(groupName) unused(groupName) end;
--- 获取指定记录指定列的格子地址，所在表页名，所在文件名（如果是分表中没有该列，则地址值是 nopos）
--- @overload fun(recIdx:number, fieldCode:string):string,string,string
--- @param recIdx number
--- @param fieldCode string
--- @param fieldSubIdx number @可选，默认值1
--- @return string,string,string
function CSheet:GetCellAddr(recIdx, fieldCode, fieldSubIdx) unused(recIdx, fieldCode, fieldSubIdx) end;
--- 获取指定记录所在分表文件名
--- @param recIdx number
--- @return string
function CSheet:GetRecordFileName(recIdx) unused(recIdx) end;
--- 获取指定记录所在分表分页名
--- @param recIdx number
--- @return string
function CSheet:GetRecordPageName(recIdx) unused(recIdx) end;

--------------------------------------------------------
--- 取表格管理器
--- @return Sheet.CSheetMgr
function Sheet.GetSheetMgr () end

--- 增加一个表文件
--- @param file string - 文件
function CSheetMgr:Add(file) unused(file) end;

--- 开始开载并解析，如果出错则使用错误获取接口进行获取
--- @return boolean
function CSheetMgr:Load() end;

--- 设置bool类型的文本
--- 例如： SetBoolStr("好", true); 表示 表格中的 @bool 列里，填"好"表示 true;
--- Sheet库CSheetMgr中默认支持 true: {"FALSE",true","1","是"}  false: {"FALSE",true", "0", "否", 放空}
--- @param str string
--- @param value boolean
function CSheetMgr:SetBoolStr(str, value) unused(str, value) end;

--- 设置自定义函数回调
---@param initFunc fun():boolean
---@param beginFunc fun(type:string, field:Sheet.CField):boolean
---@param endFunc fun(field:Sheet.CField):boolean
---@param customFunc fun(data:any, recIdx:number, subIdx:number, field:Sheet.CField):boolean,any
function CSheetMgr:SetCustomCallBack(initFunc, beginFunc, endFunc, customFunc) unused(initFunc, beginFunc, endFunc, customFunc) end;


--- 设置自定义解析类型
--- @param type string
--- @param valueType number @可用参数如下
---    Sheet.EFVT_Int         -- 整数
---    Sheet.EFVT_Float       -- 小数
---    Sheet.EFVT_String      -- 字符串
---    Sheet.EFVT_Bool        -- 布尔值
--- @param resultValueType number @可用参数如下
---    Sheet.EFVT_Int         -- 整数
---    Sheet.EFVT_Float       -- 小数
---    Sheet.EFVT_String      -- 字符串
---    Sheet.EFVT_Bool        -- 布尔值
function CSheetMgr:SetCustomType(type, valueType, resultValueType) unused(type, valueType, resultValueType) end;

--- 设置严格的分表格式（所有分表表头字段必须一致，顺序可无视）
--- @param value boolean @是否严格模式
function CSheetMgr:SetStrictSubSheet(value) unused(type) end;

--- 创建输出文件
---@overload fun():Sheet.COutFile
--- @param file string - 文件
--- @return Sheet.COutFile
function CSheetMgr:CreateOutFile(file)  unused(file) end;

--- 关闭输出文件
---@overload fun(outFile:Sheet.COutFile):boolean
---@param outFile Sheet.COutFile @文件对象
---@param save boolean @是否实际将文件写到磁盘（默认为true)
---@return boolean @是否成功操作
function CSheetMgr:CloseOutFile(outFile, save) unused(outFile, save) end;

--- 取表(序号,[方案名:放空表示全部])
---@overload fun():Sheet.CSheet[]
--- @param groupName string @分组名，默认值""
---@return Sheet.CSheet[]
function CSheetMgr:GetSheets(groupName) unused(groupName) end;

--------------------------------------------------------
---@class Sheet.LuaSheet
local LuaSheet = {};
---@type Sheet.LuaSheet
Sheet.LuaSheet = LuaSheet;

--- 取表名
--- @return string
function LuaSheet:GetName()  end

--- 加载表数据
---@param colCount number @指定解析列数，如果为-1表示按前两行到空格为止的列数
--- @return boolean
function LuaSheet:Load(colCount) unused(colCount) end

--- 取实际有使用的行数
--- @return number
function LuaSheet:GetUsedRowCount()  end

--- 取实际有使用的列数
--- @return number
function LuaSheet:GetUsedColCount()  end

--- 是否空格
--- @param nRow number @行号
--- @param nCol number @列号
--- @return boolean
function LuaSheet:IsCellEmpty(nRow, nCol) unused(nRow, nCol) end

--- 读格子内容
--- @param nRow number @行号
--- @param nCol number @列号
--- @return string
function LuaSheet:ReadString(nRow, nCol) unused(nRow, nCol) end

--- 取Excel格子地址
--- @param nRow number @行号
--- @param nCol number @列号
--- @return string
function LuaSheet:GetCellAddr(nRow, nCol) unused(nRow, nCol) end
--------------------------------------------------------
---@class Sheet.LuaBook
local LuaBook = {};
---@type Sheet.LuaBook
Sheet.LuaBook = LuaBook;

--- 取表格数
--- @return number
function LuaBook:GetSheetCount() end;

--- 取表格
--- @param idx number @索引
--- @return Sheet.LuaSheet
function LuaBook:GetSheetByIdx(idx) unused(idx) end;

--- 取表格
--- @param name string @名字
--- @return Sheet.LuaSheet
function LuaBook:GetSheetByName(name) unused(name) end;

--------------------------------------------------------

--- 加载表格文件
--- @param fileName string @名字
--- @return Sheet.LuaBook
function Sheet.CreateLuaBook(fileName) unused(fileName) end;

--- 关闭表格
--- @param book Sheet.LuaBook @名字
function Sheet.CloseLuaBook(book) unused(book) end;
