---
--- LuaJit 的 bit库API，基于32位的库
--- 本文件不用于执行，只用于 IDE 提醒使用
---@author shanggjm
---

local unused = function(...) end

--------------------------------------------------------
---@class bit
local bit = {};

--- 将数字转换成支持位操作的32位格式
---@param v number
---@return number
function bit.tobit(v) unused(v); end;

--- 取16位值的文本
---@overload fun(v:number):string
---@param v number
---@param len number @保留位数，可选 0-8
---@return string
function bit.tohex(v, len) unused(v, len); end;

--- 取反
---@param v number
---@return number
function bit.bnot(v) unused(v); end;

--- 与操作
---@param v1 number
---@vararg number
---@return number
function bit.band(v1, ...) unused(v1) end;

--- 或操作
---@param v1 number
---@vararg number
---@return number
function bit.bor(v1, ...) unused(v1) end;

--- 异或操作
---@param v1 number
---@vararg number
---@return number
function bit.bxor(v1, ...) unused(v1) end;

--- 逻辑左移
---@param v number
---@param count number
---@return number
function bit.lshift(v, count) unused(v, count) end;

--- 逻辑右移
---@param v number
---@param count number
---@return number
function bit.rshift(v, count) unused(v, count) end;

--- 逻辑右移
---@param v number
---@param count number
---@return number
function bit.arshift(v, count) unused(v, count) end;

--- 逻辑右移
---@param v number
---@param count number
---@return number
function bit.arshift(v, count) unused(v, count) end;

--- 左旋
---@param v number
---@param count number
---@return number
function bit.rol(v, count) unused(v, count) end;

--- 右旋
---@param v number
---@param count number
---@return number
function bit.ror(v, count) unused(v, count) end;

--- 交换高低位 0x12345678 -> 0x78563412
---@param v number
---@return number
function bit.bswap(v) unused(v) end;
