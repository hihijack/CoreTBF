---
--- utf8库API
--- 本文件不用于执行，只用于 IDE 提醒使用
---@author shanggjm
---

local unused = function(...) end

--------------------------------------------------------
--- utf8 库
---@class utf8
local utf8 = {};
function utf8.offset() unused(); end;
function utf8.codes() unused(); end;
function utf8.codepoint() unused(); end;
---@param s string
---@return number
function utf8.len(s) unused(s); end;
---@overload fun(s:string, i:number):string
---@param s string
---@param i number
---@param j number
---@return string
function utf8.sub(s, i, j) unused(s, i, j); end;
function utf8.reverse() unused(); end;
function utf8.lower() unused(); end;
function utf8.upper() unused(); end;
function utf8.title() unused(); end;
function utf8.fold() unused(); end;
---@overload fun(s:string):number
---@param s string
---@param i number
---@param j number
---@return number
function utf8.byte(s, i, j) unused(s, i, j); end;
function utf8.char() unused(); end;
function utf8.escape() unused(); end;
function utf8.insert() unused(); end;
function utf8.remove() unused(); end;
function utf8.charpos() unused(); end;
function utf8.next() unused(); end;
function utf8.width() unused(); end;
function utf8.widthindex() unused(); end;

---@param s1 string
---@param s2 string
---@returns number
function utf8.ncasecmp(s1,s2) unused(s1,s2); end;

---@overload fun(s:string, pattern:string):number, number, string
---@param s string
---@param pattern string
---@param init number
---@param plain boolean
---@return number, number, string
function utf8.find(s, pattern, init, plain) unused(s, pattern, init, plain); end;

---@param s string
---@param pattern string
---@return fun():string, table
function utf8.gmatch(s, pattern) unused(s, pattern); end

---@overload fun(s:string, pattern:string, repl:string|fun()):string, number
---@param s string
---@param pattern string
---@param repl string|fun()
---@param n number
---@return string, number
function utf8.gsub(s, pattern, repl, n) unused(s, pattern, repl, n); end;

---@overload fun(s:string, pattern:string):any
---@param s string
---@param pattern string
---@param init number
---@return any
function utf8.match(s, pattern, init) unused(s, pattern, init); end;

--- 将GBK字符串转为UTF8编码
---@param s string
---@return string
function utf8.fromGBK(s) unused(s); end;
--- 将UTF8字符串转为GBK编码
---@param s string
---@return string
function utf8.toGBK(s) unused(s); end;
