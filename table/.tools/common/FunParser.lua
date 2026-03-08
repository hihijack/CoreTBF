---这是一个解析文本成为语法树，再等价转为其他语言的库
---  引用关系处理：
---    1. 表参数的引用，当参数是关联其他表的名字时，表参数
---    2. 条件表中，使用条件当接口用，这些接口被使用时，会收集为对条件表的引用
---@author shanggjm

---@class Var
---@field ot number @类型，对应OT开头的定义
---@field rt string @值本身的类型，对应 RT_开关的定义
---@field isArray boolean @是否数组

---@class OBJECT_TYPE : number

---@class TOKEN_TYPE : number

---------------------------------------------------------------
local nextIdx_i = 0;
local function nextIdx()
    nextIdx_i = nextIdx_i + 1;
    return nextIdx_i;
end
local function nextIdxReset()
    nextIdx_i = 0;
end
------------------------------------------------------------+
---@class FunParser
local funParser = {
    ---@type table<number, ParseTree>
    formulaFun = {},

    ---@type table<string, table<string, FunVar>> @函数库集合
    funcLibMap = {},

    ---@type table<string, FunVar> @当前解析或生成代码使用的函数库
    currentLib = nil,

    ---@type table<string, table<string,string>>
    typeLanMap = nil,

    ---当前的引用信息缓存
    currentRefEnv = {
        ---@type Sheet.CField
        field = nil,
        ---@type number
        recIdx = 0,
        ---@type number
        subIdx = 0,
        ---本次解析过程中，引用了哪些表
        ---@type {sheet:Sheet.CSheet, recId:number}[]
        refList = nil,
    },

    ---@type fun(str:string):string @字符串常量转换函数，兼容多语言收集
    strParser = nil,

    ---@type number @总的调用个数
    callCnt = 0,
    ---@type CallParam[]
    callList ={},
};

local FUN_BODY_OBJ_IDX = 4;
local FUN_NAME_OBJ_IDX = 5;

--- 返回值类型
local RT_VOID = "void";
local RT_NUM = "num";
local RT_INT = "int";
local RT_FFLOAT = "FFloat"  -- cs中的定点数类型
local RT_STRING = "string";
local RT_BOOLEAN = "bool";
local RT_FUNVAR = "fun";
local RT_ARRAY_ANY = "any"; -- 空数组推导前的 rt（值类型)

local STRLEN_FUNVAR = #RT_FUNVAR;

-- TOKEN_TYPE
local OBJECT_TYPE = {
    "OT_NUM",
    "OT_INT",
    "OT_STRING",
    "OT_BOOLEAN",

    "OT_VAR",

    "OT_ASSIGN",
    "OT_OR",
    "OT_AND",
    "OT_COMP",
    "OT_COMP_NUM",
    "OT_CALC_INT_NUM",
    "OT_CALC_POW",
    "OT_NOT",
    "OT_SIGN_HEAD",

    "OT_IF",
    "OT_ELSEIF",
    "OT_CALL",
    "OT_FUN",

    "OT_BLOCK",
    "OT_ARRAY",
    "OT_LINE",
    "OT_SCOPE",
    "OT_FUNPARAMS",
    "OT_FUNPARAM",
    "OT_FUNBODY",
    "OT_IFBODY",
    "OT_ELSEIFBODY",
    "OT_ELSEBODY",
};

local function isRtNum(rt) return rt == RT_NUM or rt == RT_INT or rt == RT_FFLOAT; end

local function ObjType2Name(ot) return OBJECT_TYPE[ot]; end;
local function RT2(rt, isArray) return rt..(isArray and "数组" or "") end
local function RT(pr) return RT2(pr.rt, pr.isArray) end

-- OBJECT_TYPE Value
nextIdxReset();
local OT_NUM = nextIdx();	-- v
local OT_FFLOAT = nextIdx();	-- v
local OT_INT = nextIdx();	-- v
local OT_STRING = nextIdx();	-- v
local OT_BOOLEAN = nextIdx();-- v
local OT_VAR = nextIdx();    -- v
local OT_ASSIGN = nextIdx(); -- l r
local OT_OR = nextIdx();  -- l r
local OT_AND = nextIdx();  -- l r
local OT_COMP = nextIdx();  -- o l r
local OT_COMP_NUM = nextIdx();  -- o l r
local OT_CALC_INT_NUM = nextIdx();   -- o l r
local OT_CALC_POW = nextIdx();   -- o l r
local OT_NOT = nextIdx();  -- c
local OT_SIGN_HEAD = nextIdx();  -- o c
local OT_IF = nextIdx();     -- c y* [e*]|n*
local OT_ELSEIF = nextIdx();     -- c y* [e*]|n*
local OT_CALL = nextIdx();   -- n [p1, p2, p3, ...]
local OT_FUN = nextIdx();    -- p* ret l* n
local OT_BLOCK = nextIdx();	-- {}
local OT_ARRAY = nextIdx();  -- []
local OT_LINE = nextIdx();	-- ...
local OT_SCOPE = nextIdx();	-- ()
local OT_FUNPARAMS = nextIdx();	-- ...
local OT_FUNPARAM = nextIdx();	-- nme type
local OT_FUNBODY = nextIdx();-- ...
local OT_IFBODY = nextIdx();-- ...
local OT_ELSEIFBODY = nextIdx();-- ...
local OT_ELSEBODY = nextIdx();-- ...

local OBJ_FULL_COUNT = {};
OBJ_FULL_COUNT[OT_ASSIGN] = 2;		-- l r
OBJ_FULL_COUNT[OT_OR] = 2;			-- l r
OBJ_FULL_COUNT[OT_AND] = 2;			-- l r
OBJ_FULL_COUNT[OT_COMP] = 3;			-- o l r
OBJ_FULL_COUNT[OT_COMP_NUM] = 3;			-- o l r
OBJ_FULL_COUNT[OT_CALC_INT_NUM] = 3;		-- o l r
OBJ_FULL_COUNT[OT_CALC_POW] = 3;		-- o l r
OBJ_FULL_COUNT[OT_NOT] = 1;			-- c
OBJ_FULL_COUNT[OT_SIGN_HEAD] = 2;	-- o c

local OBJ_SIGN = {};
OBJ_SIGN[OT_ASSIGN] = true;
OBJ_SIGN[OT_OR] = true;
OBJ_SIGN[OT_AND] = true;
OBJ_SIGN[OT_COMP] = true;
OBJ_SIGN[OT_COMP_NUM] = true;
OBJ_SIGN[OT_CALC_INT_NUM] = true;
OBJ_SIGN[OT_CALC_POW] = true;
OBJ_SIGN[OT_NOT] = true;
OBJ_SIGN[OT_SIGN_HEAD] = true;

local OBJ_COMP_SIGN = {}
OBJ_COMP_SIGN[OT_COMP] = true;
OBJ_COMP_SIGN[OT_COMP_NUM] = true;

local DEFAULT_OT_2_RT = {}
DEFAULT_OT_2_RT[OT_NUM] = RT_NUM;
DEFAULT_OT_2_RT[OT_FFLOAT] = RT_FFLOAT;
DEFAULT_OT_2_RT[OT_INT] = RT_INT;
DEFAULT_OT_2_RT[OT_BOOLEAN] = RT_BOOLEAN;
DEFAULT_OT_2_RT[OT_STRING] = RT_STRING;

nextIdxReset();
local TT_UNKNOWN = nextIdx();
local TT_VAR = nextIdx();
local TT_FUNDEF = nextIdx();
local TT_IF = nextIdx();
local TT_ELSEIF = nextIdx();
local TT_ELSE = nextIdx();
local TT_PART = nextIdx();
local TT_LINEPART = nextIdx();
local TT_ASSIGN = nextIdx();
local TT_APLUS = nextIdx();
local TT_AMINUS = nextIdx();
local TT_AMULTI = nextIdx();
local TT_ADEVIDE = nextIdx();
local TT_LG = nextIdx();
local TT_LGE = nextIdx();
local TT_LL = nextIdx();
local TT_LLE = nextIdx();
local TT_LE = nextIdx();
local TT_LNE = nextIdx();
local TT_POW = nextIdx();
local TT_AND = nextIdx();
local TT_OR = nextIdx();
local TT_NOT = nextIdx();
local TT_SCOPESTART = nextIdx();
local TT_SCOPEEND = nextIdx();
local TT_BLOCKSTART = nextIdx();
local TT_BLOCKEND = nextIdx();
local TT_ABLOCKSTART = nextIdx();
local TT_ABLOCKEND = nextIdx();
local TT_NUM = nextIdx();
local TT_INT = nextIdx();
local TT_STRING = nextIdx();
local TT_BOOLEAN = nextIdx();

local OP_CHAR_2_TT = {};
OP_CHAR_2_TT["+"]=TT_APLUS;
OP_CHAR_2_TT["-"]=TT_AMINUS;
OP_CHAR_2_TT["*"]=TT_AMULTI;
OP_CHAR_2_TT["/"]=TT_ADEVIDE;
OP_CHAR_2_TT["^"]=TT_POW;
OP_CHAR_2_TT["&"]=TT_AND;
OP_CHAR_2_TT["|"]=TT_OR;
OP_CHAR_2_TT["!"]=TT_NOT;
OP_CHAR_2_TT["="]=TT_ASSIGN;
OP_CHAR_2_TT[">"]=TT_LG;
OP_CHAR_2_TT["<"]=TT_LL;
OP_CHAR_2_TT["!="]=TT_LNE;
OP_CHAR_2_TT["=="]=TT_LE;
OP_CHAR_2_TT[">="]=TT_LGE;
OP_CHAR_2_TT["<="]=TT_LLE;

local KEYWORD = {};
KEYWORD["fun"]=TT_FUNDEF;
KEYWORD["if"]=TT_IF;
KEYWORD["elif"]=TT_ELSEIF;
KEYWORD["else"]=TT_ELSE;
KEYWORD["true"]=TT_BOOLEAN;
KEYWORD["false"]=TT_BOOLEAN;

local PRESET_TOKEN_TYPE = {};
PRESET_TOKEN_TYPE[","] = TT_PART;
PRESET_TOKEN_TYPE[";"] = TT_LINEPART;
PRESET_TOKEN_TYPE["("] = TT_SCOPESTART;
PRESET_TOKEN_TYPE[")"] = TT_SCOPEEND;
PRESET_TOKEN_TYPE["{"] = TT_BLOCKSTART;
PRESET_TOKEN_TYPE["}"] = TT_BLOCKEND;
PRESET_TOKEN_TYPE["["] = TT_ABLOCKSTART;
PRESET_TOKEN_TYPE["]"] = TT_ABLOCKEND;

local EXPR_TOKEN_NOT_PART_LINE_END = {}  -- 非行尾会中断表达式的符号类型
EXPR_TOKEN_NOT_PART_LINE_END[TT_BLOCKEND] = true;
EXPR_TOKEN_NOT_PART_LINE_END[TT_ELSEIF] = true;
EXPR_TOKEN_NOT_PART_LINE_END[TT_ELSE] = true;

local EXPR_TOKEN_NOT_SIGN_VAR = {};	-- 可以非符号类型
EXPR_TOKEN_NOT_SIGN_VAR[TT_VAR] = true;
EXPR_TOKEN_NOT_SIGN_VAR[TT_NUM] = true;
EXPR_TOKEN_NOT_SIGN_VAR[TT_INT] = true;
EXPR_TOKEN_NOT_SIGN_VAR[TT_STRING] = true;
EXPR_TOKEN_NOT_SIGN_VAR[TT_BOOLEAN] = true;

local EXPR_TOKEN_ONE = {};	-- 一元表达式
EXPR_TOKEN_ONE[TT_NOT] = true;
EXPR_TOKEN_ONE[TT_APLUS] = true;
EXPR_TOKEN_ONE[TT_AMINUS] = true;

local EXPR_TOKEN_TWO = {}; -- 二元表达式
EXPR_TOKEN_TWO[TT_ASSIGN] = true;
EXPR_TOKEN_TWO[TT_APLUS] = true;
EXPR_TOKEN_TWO[TT_AMINUS] = true;
EXPR_TOKEN_TWO[TT_AMULTI] = true;
EXPR_TOKEN_TWO[TT_ADEVIDE] = true;
EXPR_TOKEN_TWO[TT_POW] = true;
EXPR_TOKEN_TWO[TT_LG] = true
EXPR_TOKEN_TWO[TT_LGE] = true
EXPR_TOKEN_TWO[TT_LL] = true
EXPR_TOKEN_TWO[TT_LLE] = true
EXPR_TOKEN_TWO[TT_LE] = true
EXPR_TOKEN_TWO[TT_LNE] = true
EXPR_TOKEN_TWO[TT_AND] = true;
EXPR_TOKEN_TWO[TT_OR] = true;
EXPR_TOKEN_TWO[TT_NOT] = true;

local EXPR_OBJ_ONE = {};	-- 一元符
EXPR_OBJ_ONE[OT_NOT] = true;
EXPR_OBJ_ONE[OT_SIGN_HEAD] = true;

local EXPR_OBJ_TWO = {};	-- 二元符
EXPR_OBJ_TWO[OT_ASSIGN] = true;
EXPR_OBJ_TWO[OT_CALC_INT_NUM] = true;
EXPR_OBJ_TWO[OT_CALC_POW] = true;
EXPR_OBJ_TWO[OT_COMP] = true;
EXPR_OBJ_TWO[OT_COMP_NUM] = true;
EXPR_OBJ_TWO[OT_AND] = true;
EXPR_OBJ_TWO[OT_OR] = true;
EXPR_OBJ_TWO[OT_NOT] = true;

local DEFAULT_TT_2_OT = {};
DEFAULT_TT_2_OT[TT_VAR] = OT_VAR;
DEFAULT_TT_2_OT[TT_NUM] = OT_NUM;
DEFAULT_TT_2_OT[TT_INT] = OT_INT;
DEFAULT_TT_2_OT[TT_STRING] = OT_STRING;
DEFAULT_TT_2_OT[TT_BOOLEAN] = OT_BOOLEAN;
DEFAULT_TT_2_OT[TT_ASSIGN] = OT_ASSIGN;
DEFAULT_TT_2_OT[TT_APLUS] = OT_CALC_INT_NUM;
DEFAULT_TT_2_OT[TT_AMINUS] = OT_CALC_INT_NUM;
DEFAULT_TT_2_OT[TT_AMULTI] = OT_CALC_INT_NUM;
DEFAULT_TT_2_OT[TT_ADEVIDE] = OT_CALC_INT_NUM;
DEFAULT_TT_2_OT[TT_POW] = OT_CALC_POW;
DEFAULT_TT_2_OT[TT_LG] = OT_COMP_NUM;
DEFAULT_TT_2_OT[TT_LGE] = OT_COMP_NUM;
DEFAULT_TT_2_OT[TT_LL] = OT_COMP_NUM;
DEFAULT_TT_2_OT[TT_LLE] = OT_COMP_NUM;
DEFAULT_TT_2_OT[TT_LE] = OT_COMP
DEFAULT_TT_2_OT[TT_LNE] = OT_COMP
DEFAULT_TT_2_OT[TT_AND] = OT_AND;
DEFAULT_TT_2_OT[TT_OR] = OT_OR;
DEFAULT_TT_2_OT[TT_NOT] = OT_NOT;

----------------------------------------------
local errorMgr = {
    ---@type number @解析出错的字符位置
    charPos = 0,
    ---@type string[] @解析出错的文本内容，根据解析步骤不一样内容不一样
    list = {},
};
function errorMgr:reset()
    self.charPos = 0;
    if #self.list > 0 then
        self.list = {};
    end
end
function errorMgr:isError() return #self.list > 0 end;
function errorMgr:error(err, pos) table.insert(self.list, err); if (pos ~= nil) then self.charPos = pos; else self.charPos = nil; end end;
function errorMgr:makeErrorTable(expr, str)
    if self.charPos == nil then
        return str;
    end
    local lines  = {};
    expr:gsub("([^\n]*)\n?", function(str)
        lines[#lines+1] = string.format("%3d> %s", #lines, str);
    end)

    local errPos = self.charPos % 1000;
    local errLine = (self.charPos - errPos) / 1000;
    table.remove(lines, #lines)
    table.remove(lines, #lines)

    if errLine == 1 then
        errLine = errLine + 1;
    else
        table.remove(lines, 1)
    end

    local blank = 0;
    if errLine <= #lines then
        utf8.gsub(lines[errLine - 1], ".", function(c)
            blank = blank + (c:byte() > 127 and 2 or 1);
        end, 5 + errPos);
    else  -- 报错报在最后的}上，表示最后一行尾少东西，放在上行结束时处理
        errLine = #lines + 1;
        utf8.gsub(lines[errLine - 1], ".", function(c)
            blank = blank + (c:byte() > 127 and 2 or 1);
        end);
        blank = blank + 1;
    end

    table.insert(lines, errLine, "     "..string.rep("----------", 6))
    table.insert(lines, errLine, string.format("     >>> %s", str))
    table.insert(lines, errLine, string.rep(" ", blank - 1).."^")
    table.insert(lines, errLine-1, "     "..string.rep("----------", 6))
    table.insert(lines, "")
    return table.concat(lines, "\r\n");
    --
    --local tb = {};
    --if self.charPos ~= nil then
    --    local sp = self.charPos - 20;
    --    local ep = self.charPos + 20;
    --    if (sp < 1) then sp = 1; end
    --    local str = utf8.sub(expr, sp,ep);
    --    table.insert(tb, str);
    --    local offset = self.charPos - sp;
    --    local blank = 0;
    --    utf8.gsub(str, ".", function(c)
    --        blank =  blank + (c:byte() > 127 and 2 or 1);
    --    end, offset);
    --
    --    table.insert(tb, string.rep(" ", blank).."^");
    --end
    --return table.concat(tb, "\r\n");
end

----------------------------------------------
--- 字符解析
local charCache = {
    ---@type number @总的字符个数
    count = 0,
    ---@type number @解析到的字符位置
    pos = 0,
    ---@type number @解析到的字符位置，行号*1000+字符号
    linePos = 1000,
    ---@type string[] @用于解析字符列表
    list = {},
    ---@type number @用于生成中间文本的位置
    tickPos = 0,
};
function charCache:reset()
    self.pos = 0;
    self.linePos = 1000;
    self.count = 0
end
function charCache:addChar(c)
    self.count = self.count + 1;
    self.list[self.count] = c
end;
function charCache:cacheExpr(expr)
    utf8.gsub(expr, ".", function(s) charCache:addChar(s); end);	-- 分成字符列表
end
function charCache:over()
    return self.pos >= self.count
end;
function charCache:next()
    self.linePos = self.linePos + 1;
    self.pos = self.pos + 1;
    if self.pos <= self.count then
        return self.list[self.pos];
    end
    return nil;
end;
function charCache:newline()
    self.linePos = self.linePos - (self.linePos % 1000) + 1000;
end;
function charCache:back()
    self.linePos = self.linePos - 1;
    self.pos = self.pos - 1
end;
function charCache:tick()
    self.tickPos = self.pos + 1;
end
function charCache:getTickStr()
    if self.pos > self.count then
        return table.concat(self.list, "", self.tickPos, self.count);
    end
    return table.concat(self.list, "", self.tickPos, self.pos);
end

----------------------------------------------
local tokenCache = {
    ---@type number @总个数
    count = 0,
    ---@type number @解析到的词语位置
    pos = 0,
    ---@type ParsedToken[] @用于解析的词语列表
    list = {},
};
function tokenCache:reset()
    self.count = 0;
    self.pos = 0;
end

function tokenCache:addToken(tokenType, tokenStr, pos)
    self.count = self.count + 1;
    local token = self.list[self.count];
    if token ~= nil then
        token.type = tokenType;
        token.v = tokenStr;
        token.p = pos;
    else
        ---@class ParsedToken
        local newToken = {
            ---@type string @类型，对应ObjectType
            type = tokenType,
            ---@type string @值
            v = tokenStr,
            ---@type number @字符位置
            p = pos
        };
        self.list[self.count] = newToken;
    end
end;
function tokenCache:over()
    return self.pos >= self.count
end;
function tokenCache:next()
    self.pos = self.pos + 1;
    if self.pos <= self.count then
        return self.list[self.pos];
    end
    return nil
end;
function tokenCache:current()
    if self.pos <= self.count then
        return self.list[self.pos];
    end
    return nil
end;
function tokenCache:back()
    self.pos = self.pos - 1
end;

----------------------------------------------------------------
---从charMgr将内容解析到tokenMgr中
function charCache:fsmSkipBlank()
    local c;
    repeat c = self:next();
        if c == '\n' then self:newline() end
    until c ~= ' ' and c ~= '\n'
    -- 跳过注释
    if c == "/" then
        if self:next() == "/" then -- 后面是注释
            repeat c = self:next();
            until c == '\n' or c == nil
            if c ~= nil then
                if c == '\n' then self:newline() end
                self:fsmSkipBlank();
            end
        else
            self:back();
            self:back();
        end
    else
        self:back();
    end
end

function charCache:fsmReadIdentifier()
    self:tick()
    self:next(); -- 首字符已在外层判定过，不用再判定
    local c = self:next();
    while (c~=nil and ((c >= "A" and c <= "Z") or (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "_" or (c:byte() > 127))) do
        c = self:next();
    end
    self:back();
    local v = self:getTickStr();
    local keyType = KEYWORD[v];
    if (keyType ~= nil) then
        return keyType,v;
    end
    return TT_VAR, v;
end
function charCache:fsmReadOp()
    local c = self:next();
    if (c == "<" or c == ">" or c == "!" or c == "=") then
        local c2 = self:next();
        if (c2 == "=") then
            c = c .. c2;
        else
            self:back();
        end
    end
    return OP_CHAR_2_TT[c], c;
end

function charCache:fsmReadNumber()
    self:tick()
    local first = self:next(); -- 首字符已在外层判定过，不用再判定
    local dot = first == ".";
    local err = false;
    local c = self:next();
    while (c ~= nil and ((c >= "A" and c <= "Z") or (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "_" or c == ".")) do
        if (c == ".") then
            if (dot) then
                err = true;
            else
                dot = true;
            end
        elseif (not (c >= "0" and c <= "9")) then
            err = true;
        end
        c = self:next();
    end
    self:back();

    if err then
        return TT_UNKNOWN, self:getTickStr();
    elseif dot then
        return TT_NUM, self:getTickStr();
    else
        return TT_INT, self:getTickStr();
    end
end

function charCache:fsmReadString()
    self:tick()
    self:next();
    local c = self:next();
    while c ~= nil and c ~= "\"" do
        c = self:next();
    end
    if (c == nil) then
        return TT_UNKNOWN, self:getTickStr();
    else
        return TT_STRING, self:getTickStr();
    end
end
function charCache:fsmReadTableIdentifier()
    self:tick()
    self:next();
    local c = self:next();
    while c ~= nil and c ~= "$" do
        c = self:next();
    end
    if (c == nil) then
        return TT_UNKNOWN, self:getTickStr();
    else
        return TT_VAR, self:getTickStr();
    end
end

---@return TOKEN_TYPE, string
function charCache:fsmReadToken()	-- 从字符流中读出一个符号单位
    local c = self:next();
    local otherType = PRESET_TOKEN_TYPE[c];
    if (otherType ~= nil) then
        return otherType, c;
    elseif (OP_CHAR_2_TT[c] ~= nil) then
        self:back();
        return self:fsmReadOp();
    elseif ((c >= "A" and c <= "Z") or (c >= "a" and c <= "z") or (c == "_") or (c:byte() > 127)) then
        self:back();
        return self:fsmReadIdentifier();
    elseif ((c >= "0" and c <= "9") or c == ".") then
        self:back();
        return self:fsmReadNumber();
    elseif (c == "\"") then
        self:back();
        return self:fsmReadString();
    elseif (c == "$") then
        self:back();
        return self:fsmReadTableIdentifier();
    end
    return TT_UNKNOWN, c;
end

function charCache:fsmParseTokens() -- 把符号独立出来
    self:fsmSkipBlank();
    while(not self:over()) do
        local tokenType, tokenStr = self:fsmReadToken();
        if (tokenType == TT_UNKNOWN) then
            errorMgr:error(tokenStr, self.linePos);
        else
            tokenCache:addToken(tokenType, tokenStr, charCache.linePos);
        end
        self:fsmSkipBlank();
    end
end

------------------------------------------------------
--- 解析数据体
---@class ParsedVar : Var
---@field public p number @符号的位置
---@field public _returnLine boolean @OT_LINE 专用标记，表示是否为返回值行，导出时根据是否返回值行来决定要不要 return
---@field public _used boolean @OT_VAR 专用标记，表示是否被访问过，一些未访问过的变量导出时可以做特殊处理
---@field public leftValue boolean @OT_VAR 专用标记，表示是否左值，左值才能接受被赋值
---@field public funObj FunVar @OT_VAR，且类型是 RT_FUNVAR 时，引用的函数对象
---@field public rt string @对外的值类型，对应 RT_相关定义
---@field public list ParsedVar[] @对外的值类型，对应 RT_相关定义

---@type ParsedVar
local BaseVar = {};
local BaseVarMetaTable = {__index = BaseVar};
---@return number
function BaseVar:len() return #self.list; end;
---@param var ParsedVar
function BaseVar:push(var) table.insert(self.list, var); end;
function BaseVar:pop() return table.remove(self.list); end;
---@return ParsedVar
function BaseVar:get(idx) return self.list[idx]; end;
function BaseVar:empty() return #self.list == 0; end;
---@return ParsedVar
function BaseVar:last() return self.list[#self.list]; end;
---@return ParsedVar
function BaseVar:allLast()
    if (#self.list == 0) then return self; end
    local c = OBJ_FULL_COUNT[self.ot];
    if (c ~= nil and #self.list < c) then
        return self;
    end
    if (self.list[#self.list].ot == nil) then
        return self;
    end
    return self.list[#self.list]:allLast();
end;
---@return boolean
function BaseVar:full()
    if (self.ot == OT_ARRAY) then return true; end
    if (#self.list == 0) then return false; end
    local c = OBJ_FULL_COUNT[self.ot];
    if (c ~= nil and #self.list < c) then
        return false;
    end
    if (self.list[#self.list].ot ~= nil) then
        return self.list[#self.list]:full();
    end
    return true;
end;

------------------------------------------------------
--- 语法解析+语义检查+类型检查
local fp = {}; -- fsm_parser
---@return ParsedVar
function fp.createObj(type, p)
    if (type == nil) then
        ToolLog("NIL+++TYPE");
    end;
    ---@type ParsedVar
    local obj = setmetatable({}, BaseVarMetaTable);
    obj.ot = type;	-- 类型,对应 OT_ 系列的定义
    obj.p = p;	-- 位置
    obj.isArray = false;	-- 对外的值是否数组
    obj.list = {};
    return obj;
end
---------------------------------------------------------------------------
--- 作用域管理

local scopeMgr = {	-- 作用域
    scope = nil,
};
function scopeMgr:reset()
    self.scope = nil;
end

function scopeMgr:pushScope()
    ---@class ScopeData
    self.scope = {
        ---@type ScopeData
        upperScope = self.scope,
        ---@type table<string, ParsedVar>
        vars={},
        ---@type ParsedVar[]
        varList={}
    }
end

function scopeMgr:popScope()
    if not self:ensureVarUsed() then
        return false;
    end
    self.scope = self.scope.upperScope;
end

---@param name string
---@param var ParsedVar
function scopeMgr:addVar(name, var)
    if name:find("^%_*[A-Z]") == nil then
        errorMgr:error("变量首个字母必须大写:["..name.."]", var.p);
        return false;
    end
    local scope = self.scope;
    if (scope.vars[name] ~= nil) then
        errorMgr:error("符号重定义:["..name.."]", var.p);
        return false;
    end
    scope.vars[name] = var;
    return true;
end

---@param var ParsedVar
function scopeMgr:addUnusedCheckVar(var)
    self.scope.varList[#self.scope.varList + 1] = var;
end
---@param name string
---@return FunVar | ParsedVar
function scopeMgr:findVar(name)
    local scope = self.scope;
    while scope ~= nil do
        local obj = scope.vars[name];
        if (obj ~= nil) then
            obj._used = true;
            return obj;
        end
        scope = scope.upperScope;
    end

    local obj = funParser.currentLib[name];
    if (obj ~= nil) then
        return obj, true;
    end
    return nil;
end

---@param name string
---@return boolean
function scopeMgr:checkCallAble(name)
    local obj = self:findVar(name);
    return obj ~= nil and (obj.ot == OT_FUN or obj.funObj ~= nil);
end
---确保所有需要检查必使用的变量是否都有被使用
---@return boolean
function scopeMgr:ensureVarUsed()
    for _, var in ipairs(self.scope.varList) do
        if not var._used then
            if var.rt == RT_FUNVAR then
                errorMgr:error("函数[" .. var:get(1) .. "]未被调用，请检查内容", var.p);
            else
                errorMgr:error("变量[" .. var:get(1) .. "]未被使用，请检查内容", var.p);
            end
            return false;
        end
    end
    return true;
end

------------------------------------------------------------------
---@param callObj ParsedVar
---@param funObj FunVar
---@param paramCount number
function funParser:addCallObj(callObj, funObj, paramCount)
    self.callCnt = self.callCnt + 1;
    local obj = self.callList[self.callCnt];
    if obj ~= nil then
        obj.callObj = callObj;
        obj.funObj = funObj;
        obj.paramCount = paramCount;
    else
        ---@class CallParam
        local newObj = { callObj = callObj, funObj = funObj, paramCount = paramCount};
        self.callList[self.callCnt] = newObj;
    end
end;

---替换所有函数参数中的表格名字参数到ID
function funParser:replaceTableParams()
    for i=1,self.callCnt do
        local callParam = self.callList[i];
        local overload = callParam.funObj.overloads[callParam.paramCount];
        local tbParamIdxList = overload.tbc;
        local tbNameList = overload.tbn;

        for j=1,#tbParamIdxList do
            local paramObj = callParam.callObj:get(tbParamIdxList[j] + 1);
            if (paramObj.ot == OT_STRING) then
                local ret,param = self:parseTableName2Id(tbNameList[j], paramObj:get(1):sub(2,-2));
                if (ret ~= true) then
                    errorMgr:error(param, paramObj.p);
                else
                    paramObj.ot = OT_INT;
                    paramObj.rt = RT_INT;
                    paramObj:pop();
                    paramObj:push(param);
                end
            elseif (paramObj.ot == OT_INT) then
                local ret,param = self:parseTableName2Id(tbNameList[j], tonumber(paramObj:get(1)));
                if (ret ~= true) then
                    errorMgr:error(param, paramObj.p);
                else
                    paramObj.ot = OT_INT;
                    paramObj.rt = RT_INT;
                    paramObj:pop();
                    paramObj:push(param);
                end
            elseif (paramObj.ot == OT_ARRAY) then
                local arrLen = paramObj:len();
                for arrIdx = 1, arrLen do
                    local subParamObj = paramObj:get(arrIdx);
                    local ret,param = self:parseTableName2Id(tbNameList[j], subParamObj:get(1):sub(2,-2));
                    if (ret ~= true) then
                        errorMgr:error(param, subParamObj.p);
                    else
                        subParamObj.ot = OT_INT;
                        subParamObj.rt = RT_INT;
                        subParamObj:pop();
                        subParamObj:push(param);
                    end
                end
                paramObj.rt = RT_INT;
            end
        end
    end
end

---------------------------------------------------------------------------
---空数组默认是 RT_ARRAY_ANY 类型，根据使用进行反推导出具体的类型
---@param pr ParsedVar
---@param rt string
function fp.changeArrayAnyRt (pr, rt)
    while (pr.ot ~= OT_ARRAY and pr.ot ~= OT_VAR) do
        pr.rt = rt;
        pr = pr:last();
    end
    pr.rt = rt;
end

function fp.parseType(tokenType, failBack)	-- 下个成员是否指定类型
    if (tokenCache:over()) then return false; end
    local token = tokenCache:next();
    if (token.type == tokenType) then
        return true, token.v, token.p;
    else
        if failBack == true then tokenCache:back() end;
        return false;
    end
end

---是否是允许的数值类型转换，确保不会丢失精度
---这里主要处理 int, num（浮点型or整型）, FFloat 三种类型之间的转换
---to/from		num		int		FFloat
---num		    >		x		>
---int		    >		>		>
---FFloat		x		x		>
function fp.IsAllowNumTypeConvert(from_type, to_type)
    if Works.ExportPbFlag then
        ---cs 允许的转换包括：
        ---类型相同
        ---int > num
        ---int > FFloat
        ---num > FFloat
        return (from_type == to_type) 
            or (from_type == RT_INT and to_type == RT_NUM) 
            or (from_type == RT_INT and to_type == RT_FFLOAT)
            or (from_type == RT_NUM and to_type == RT_FFLOAT)
    else
        ---其他导出类型，直接不考虑FFloat，允许的转换包括：
        ---类型相同
        ---int > num
        ---num > int
        return (from_type == to_type) 
            or (from_type == RT_INT and to_type == RT_NUM)
            or (from_type == RT_INT and to_type == RT_FFLOAT)
            or (from_type == RT_NUM and to_type == RT_FFLOAT)
            or (from_type == RT_NUM and to_type == RT_INT)
    end
end

---左右类型进行算数运算，是否会产生浮点数运算错误
function fp.IsFloatPointErrorCalc(left_type, right_type)
    return (left_type == RT_NUM and right_type == RT_NUM)
        or (left_type == RT_NUM and right_type == RT_INT)
        or (left_type == RT_INT and right_type == RT_NUM)
end

---@param pr ParsedVar
function fp.parseObj(tokenType, ot, pr)
    local rt,v,pos = fp.parseType(tokenType);
    if (not rt) then return false; end
    if (ot == nil) then
        pr:push(v);
    else
        local obj = fp.createObj(ot, pos);
        obj:push(v);
        pr:push(obj);
    end
    return true;
end

---@param pr ParsedVar
function fp.checkReturnType(pr, rt, isArray, name)
    if (pr.rt ~= nil) then
        -- 如果要求数组，但值是空数组，修改空数组的返回值
        if isArray and pr.isArray and pr.rt == RT_ARRAY_ANY then
            fp.changeArrayAnyRt(pr, rt);
        end
        
        if (not fp.IsAllowNumTypeConvert(pr.rt, rt) or isArray ~= pr.isArray) then
            ---pr.rt == rt or (pr.rt == RT_INT and rt == RT_NUM) or (pr.rt == RT_FFLOAT and rt == RT_NUM) or (pr.rt == RT_NUM and rt == RT_FFLOAT) or (pr.rt == RT_FFLOAT and rt == RT_INT) or (pr.rt == RT_INT and rt == RT_FFLOAT)) 
            errorMgr:error("函数要求返回["..RT2(rt, isArray).."]类型的结果,但"..name.."返回了[".. RT(pr) .."]类型", pr:last().p);
            return false;
        end
        return true;
    end

    if (pr.ot == OT_LINE) then

    elseif (pr.ot == OT_FUNBODY) then
        if (pr:empty()) then
            errorMgr:error("函数要求返回["..RT2(rt, isArray).."]类型的结果,但"..name.."返回了[".. RT_VOID .."]类型", pr:last().p);
            return false;
        end
        name = "函数体";
    elseif (pr.ot == OT_IFBODY) then
        if (pr:empty()) then
            errorMgr:error("函数要求返回["..RT2(rt, isArray).."]类型的结果,但"..name.."返回了[".. RT_VOID .."]类型", pr.p);
            return false;
        end
        name = "IF分支";
    elseif (pr.ot == OT_ELSEIFBODY) then
        if (pr:empty()) then
            errorMgr:error("函数要求返回["..RT2(rt, isArray).."]类型的结果,但"..name.."返回了[".. RT_VOID .."]类型", pr.p);
            return false;
        end
        name = "ELSEIF分支";
    elseif (pr.ot == OT_ELSEBODY) then
        if (pr:empty()) then
            errorMgr:error("函数要求返回["..RT2(rt, isArray).."]类型的结果,但"..name.."返回了[".. RT_VOID .."]类型", pr.p);
            return false;
        end
    elseif (pr.ot == OT_IF) then
        if (not fp.checkReturnType(pr:get(2), rt, isArray, "IF分支")) then return false; end;
        if (pr:len() < 3) then
            errorMgr:error("if 缺少 else 分支", pr.p);
            return false;
        end
        name = "ELSE分支";
    elseif (pr.ot == OT_ELSEIF) then
        if (not fp.checkReturnType(pr:get(2), rt, isArray,"ELIF分支")) then return false; end;
        if (pr:len() < 3) then
            errorMgr:error("elif 缺少 else 分支", pr.p);
            return false;
        end
        name = "ELSE分支";
    else
        ToolLog("未知体".. ObjType2Name(pr.ot));
        return false;
    end

    return fp.checkReturnType(pr:last(), rt, isArray, name);
end

---@param pr ParsedVar
function fp.tickReturnLine(pr)
    if (pr.ot == OT_LINE) then
        if (pr:last().ot ~= OT_IF) then
            pr._returnLine = true;
            return;
        end
    elseif (pr.ot == OT_IF or pr.ot == OT_ELSEIF) then
        fp.tickReturnLine(pr:get(2));
        fp.tickReturnLine(pr:get(3));
        return;
    end
    fp.tickReturnLine(pr:last());
end

function fp.parseFun()	-- 解析一个函数定义
    local funToken = tokenCache:next();
    local _,funName = fp.parseType(TT_VAR, true);

    if (not fp.parseType(TT_SCOPESTART, true)) then
        errorMgr:error("需要 (", tokenCache:next().p);
        return false;
    end

    local tmpObj = fp.createObj(OT_LINE);
    local paramObjs = fp.createObj(OT_FUNPARAMS, funToken.p);
    while fp.parseObj(TT_VAR, OT_FUNPARAM, paramObjs) do
        if (not fp.parseType(TT_ADEVIDE, true)) then
            errorMgr:error("需要 /", tokenCache:next().p);
            return false;
        end
        if (not fp.parseObj(TT_VAR, nil, tmpObj)) then
            tokenCache:back();
            errorMgr:error("需要参数的类型", tokenCache:next().p);
            return false;
        end
        paramObjs:last().rt = tmpObj:pop();
        paramObjs:last().isArray = fp.parseType(TT_ABLOCKSTART, true)
                and fp.parseType(TT_ABLOCKEND, true);
        if (not fp.parseType(TT_PART)) then
            break;
        end
        if (not fp.parseType(TT_VAR, true)) then
            tokenCache:back();
            errorMgr:error("参数列表不全", tokenCache:next().p);
            return false;
        end
        tokenCache:back();
    end;

    tokenCache:back();

    if (errorMgr:isError()) then return false; end

    if (not fp.parseType(TT_SCOPEEND, true)) then
        errorMgr:error("需要 )", tokenCache:next().p);
        return false;
    end

    local retToken;
    local retIsArray = false;

    if (fp.parseType(TT_BLOCKSTART, true)) then -- 如果下个符号是 { 表示函数开始，则表示无参
        tokenCache:back();
        retToken = RT_VOID;
    else
        local isOk;
        isOk, retToken = fp.parseType(TT_VAR, true);
        if (not isOk) then
            errorMgr:error("返回值类型有误!", tokenCache:next().p);
            return false;
        end
        -- 接的是 [] 则是数组
        retIsArray = fp.parseType(TT_ABLOCKSTART, true)
                and fp.parseType(TT_ABLOCKEND, true);
    end

    if (errorMgr:isError()) then return false; end

    scopeMgr:pushScope(); -- 创建新域
    -- 增加参数定义
    for i=1, paramObjs:len() do
        local varobj = paramObjs:get(i);
        if (not scopeMgr:addVar(varobj:last(), varobj)) then return false; end
    end

    if (not fp.parseType(TT_BLOCKSTART, true)) then
        errorMgr:error("函数定义未找到起始 {", tokenCache:next().p);
        return false;
    end

    -- 解析函数体（一行行解析，里面只有行）
    local funBody = fp.createObj(OT_FUNBODY, funToken.p);
    repeat until not fp.parseLine(funBody);
    if (errorMgr:isError()) then return false; end

    -- 解析后必须有 } 如果没有发现则表示函数不完整，这里补充了几个可能不完整的原因
    if (not fp.parseType(TT_BLOCKEND, true)) then
        if fp.parseType(TT_ELSEIF, true) then
            tokenCache:back();
            errorMgr:error("elif 前面没有找到对应的if", tokenCache:next().p);
            return false;
        end
        if fp.parseType(TT_ELSE, true) then
            tokenCache:back();
            errorMgr:error("else 前面没有找到对应的if", tokenCache:next().p);
            return false;
        end

        errorMgr:error("函数定义未找到结尾 }", tokenCache:next().p);
        return false;
    end
    -- 如果函数需要返回值，需要对返回值进行一次处理
    if (retToken ~= RT_VOID) then
        if (not fp.checkReturnType(funBody, retToken, retIsArray, "函数体")) then
            return false;
        end
        fp.tickReturnLine(funBody);	-- 给返回的line加上return标记
    end
    scopeMgr:popScope(); -- 解除新域

    local obj = fp.createObj(OT_FUN, funToken.p);
    obj:push(paramObjs); -- 函数参数列表
    obj:push(retToken); -- 函数返回值类型
    obj:push(retIsArray); -- 函数返回值是否数组
    obj:push(funBody); -- 函数体
    obj:push(funName); -- 函数名

    return obj;
end

---@param pr ParsedVar
---@param token ParsedToken
function fp.parseCall(pr, token)
    local srcObj = scopeMgr:findVar(token.v);
    ---@type FunVar
    local funObj = srcObj.funObj or srcObj;
    local obj = fp.createObj(OT_CALL, token.p);
    obj.rt = funObj.retRt;
    obj.isArray = funObj.retIsArray;
    obj:push(token.v);

    repeat
        local tmpVar = fp.createObj(OT_LINE);
        if not fp.parseExpr(tmpVar, true) then break;end
        if tmpVar:empty() then break; end
        local paramObj = tmpVar:pop();
        paramObj._used = true;
        obj:push(paramObj);
    until not fp.parseType(TT_PART, true)

    if (errorMgr:isError()) then return false; end

    if (not fp.parseType(TT_SCOPEEND, true)) then
        errorMgr:error("调用".. token.v.."参数列表有误,需要 )", tokenCache:next().p);
        return false;
    end

    -- 检查参数类型
    local paramCount = obj:len() - 1;
    local overload = funObj.overloads[paramCount];
    if overload == nil then
        tokenCache:back()
        errorMgr:error("调用".. token.v.."参数数量有误", tokenCache:next().p);
        return false;
    end

    for i=1,#overload.params do
        local paramNeedType = overload.params[i];
        local paramNeedIsArray = overload.paramArray[i];
        local paramObj = obj:get(i+1);
        local paramType = paramObj.rt;
        local paramIsArray = paramObj.isArray;
        if paramNeedIsArray ~= paramIsArray then
            if paramNeedIsArray then
                errorMgr:error("调用".. token.v.."参数有误，参数"..i.."要求是数组", paramObj.p);
            else
                errorMgr:error("调用".. token.v.."参数有误，参数"..i.."不能是数组", paramObj.p);
            end
            return false;
        end

        if (paramNeedIsArray and paramType == RT_ARRAY_ANY) then -- 参数数组还没有类型
            fp.changeArrayAnyRt(paramObj, paramNeedType);
        elseif paramNeedType == RT_FUNVAR then
            if paramType ~= paramNeedType then
                errorMgr:error("调用".. token.v.."参数类型有误，参数"..i.."不是函数", paramObj.p);
                return false;
            end

            local needDeclare = overload.paramFunDeclares[i];
            if paramObj.funObj.declare2overload[needDeclare] == nil then
                errorMgr:error("调用".. token.v.."参数类型有误，参数"..i.."不是[".. needDeclare .."]格式函数", paramObj.p);
                return false;
            end
            paramObj:push(needDeclare)
        else
            if (paramType ~= paramNeedType and paramNeedType:sub(1,1) == "$") then
                if paramObj.ot == OT_VAR and paramObj.rt ~= RT_INT then
                    errorMgr:error("调用".. token.v.."参数类型有误，表格数据需要直接使用常量，不能使用变量", paramObj.p);
                    return false;
                end
                paramNeedType = RT_STRING;
                if paramType ~= RT_INT and paramType ~= RT_STRING then
                    errorMgr:error("调用".. token.v.."参数类型有误，需要表格ID或索引名，当前参数类型为["..RT(paramObj).."]", paramObj.p);
                    return false;
                end
            elseif not fp.IsAllowNumTypeConvert(paramType, paramNeedType) then
                errorMgr:error("调用".. token.v.."参数类型有误，需要[".. RT2(paramNeedType, paramNeedIsArray) .. "]类型的数据，当前参数类型为["..RT(paramObj).."]", paramObj.p);
                return false;
            end
        end
    end

    if (#overload.tbc > 0) then
        funParser:addCallObj(obj, funObj, paramCount);
    end

    --处理引用关系
    if REF_MGR and overload.refTb ~= nil then
        local refSheetAndId = {sheet = overload.refTb, recId = overload.refId}
        local refEnv = funParser.currentRefEnv;
        if refEnv.refList == nil then
            refEnv.refList = {refSheetAndId};
        else
            table.insert(refEnv.refList, refSheetAndId);
        end
    end

    pr:push(obj);

    return true;
end

---@param pr ParsedVar
---@return boolean
function fp.checkAndTickExprObj(pr)
    if (pr.rt ~= nil or pr.ot == nil) then
        return true;
    end

    local defType = DEFAULT_OT_2_RT[pr.ot];
    if (defType ~= nil) then
        pr.rt = defType;
        return true;
    end

    local l = pr:len();

    for i=1,l do
        local obj = pr:get(i);
        if (obj.ot ~= nil) then
            if (not fp.checkAndTickExprObj(obj)) then
                return false;
            end
        end
    end

    if (pr.ot == OT_NOT) then
        local obj = pr:get(1);
        if (obj.rt ~= RT_BOOLEAN or obj.isArray) then
            errorMgr:error("逻辑运算符[!]不能用于计算非逻辑真假内容", pr.p);
            return false;
        end
        pr.rt = RT_BOOLEAN;
    elseif (pr.ot == OT_SIGN_HEAD) then
        local right = pr:get(2);
        if (not isRtNum(right.rt) or right.isArray) then
            errorMgr:error("前置符号["..pr:get(1).."]不能用于计算["..RT(right).."]类型的数据", pr.p);
            return false;
        end
        pr.rt = right.rt;
    elseif (pr.ot == OT_COMP_NUM) then
        local left = pr:get(2);
        local right = pr:get(3);
        if (not (isRtNum(left.rt) and isRtNum(right.rt)) or left.isArray or right.isArray) then
            errorMgr:error("比较符["..pr:get(1).."]不能用于比较["..RT(left).."]和["..RT(right).."]类型的数据", pr.p);
            return false;
        end
        pr.rt = RT_BOOLEAN;
    elseif (pr.ot == OT_COMP) then
        local left = pr:get(2);
        local right = pr:get(3);
        if (left.rt == RT_VOID or not (left.rt == right.rt or (isRtNum(left.rt) and isRtNum(right.rt))) or left.isArray or right.isArray) then
            errorMgr:error("比较符["..pr:get(1).."]不能用于比较["..RT(left).."]和["..RT(right).."]类型的数据", pr.p);
            return false;
        end
        pr.rt = RT_BOOLEAN;
    elseif (pr.ot == OT_OR) then
        local left = pr:get(1);
        local right = pr:get(2);
        if (left.rt ~= RT_BOOLEAN or right.rt ~= RT_BOOLEAN or left.isArray or right.isArray) then
            errorMgr:error("逻辑符[|]不能计算["..RT(left).."]和["..RT(right).."]类型的数据", pr.p);
            return false;
        end
        pr.rt = RT_BOOLEAN;
    elseif (pr.ot == OT_AND) then
        local left = pr:get(1);
        local right = pr:get(2);
        if (left.rt ~= RT_BOOLEAN or right.rt ~= RT_BOOLEAN or left.isArray or right.isArray) then
            errorMgr:error("逻辑符[&]不能计算["..RT(left).."]和["..RT(right).."]类型的数据", pr.p);
            return false;
        end
        pr.rt = RT_BOOLEAN;
    elseif (pr.ot == OT_CALC_INT_NUM
            or pr.ot == OT_CALC_POW) then
        local left = pr:get(2);
        local right = pr:get(3);
        if (not (isRtNum(left.rt) and isRtNum(right.rt)) or left.isArray or right.isArray) then
            errorMgr:error("运算符["..pr:get(1).."]不能计算["..RT(left).."]和["..RT(right).."]类型的数据", pr.p);
            return false;
        end
        pr.rt = (pr.ot == OT_CALC_INT_NUM and left.rt == RT_INT and right.rt == RT_INT) and RT_INT or RT_NUM;  -- 整数数学运算是整数（会自动将 num 转为 int）
        ---如果是导出给cs，其中包含num与num之间做运算，则直接报错（有浮点精度问题）
        if Works.ExportPbFlag and fp.IsFloatPointErrorCalc(left.rt, right.rt) then
            errorMgr:error("导出给cs时，左右类型进行计算，当num与num，或者是num与int时，会产生浮点精度不确定，需要修改成FFloat类型！");
            return false;
        end
        ---只要左右类型有FFloat，则结果类型也视为FFloat（因为实际运行中有隐性转换）
        if pr.ot == OT_CALC_INT_NUM and (left.rt == RT_FFLOAT or right.rt == RT_FFLOAT) then
            pr.rt = RT_FFLOAT
        end  
    elseif pr.ot == OT_ARRAY then
        if pr:len() == 0 then
            pr.rt = RT_ARRAY_ANY;
        else
            local subRt = pr:get(1).rt;
            for i = 1, pr:len() do
                local obj = pr:get(i);
                if obj.isArray or obj.rt == RT_VOID then
                    errorMgr:error("数组里的成员不能是数组或[".. RT_VOID .."]类型的值", obj.p);
                    return false;
                end
                if subRt == RT_INT and obj.rt == RT_NUM then
                    subRt = RT_NUM; -- 整数小数混合的数组算小数数组
                end
                ---如果是cs导出，则还会将num强转为FFloat
                if Works.ExportPbFlag then
                    if subRt == RT_NUM then
                        subRt = RT_FFLOAT;
                    end
                end
                if subRt ~= obj.rt then
                    errorMgr:error("数组里的成员类型必须一样", obj.p);
                    return false;
                end
            end
            pr.rt = subRt;
            pr.isArray = true;
        end
    elseif (pr.ot == OT_VAR) then
        local varobj = scopeMgr:findVar(pr:get(1));
        if (varobj ~= nil) then
            pr.rt = varobj.rt;
            pr.isArray = varobj.isArray;
            pr._used = varobj._used;

            if (varobj.ot == OT_VAR) then
                if (varobj.funObj ~= nil) then
                    pr.funObj = varobj.funObj;
                end
            elseif (varobj.ot == OT_FUN) then
                pr.funObj = varobj;
            end
        elseif (pr.leftValue == nil) then
            errorMgr:error("未知变量["..pr:get(1).."]", pr.p);
            return false;
        end
    elseif (pr.ot == OT_ASSIGN) then
        local right = pr:get(2);
        if (right.rt == RT_VOID) then
            errorMgr:error("不能用 Void 数据进行赋值操作", pr.p);
            return false;
        end

        local left = pr:get(1);
        if (left.rt ~= nil) then
            errorMgr:error("变量["..left:get(1).."]不能重复赋值", left.p);
            return false;
        end

        left.rt = right.rt;
        left.isArray = right.isArray;
        pr.rt = right.rt;
        pr.isArray = right.isArray;
        if (right.rt == RT_FUNVAR) then
            errorMgr:error("函数["..right:get(1).."]不能用于赋值", right.p);
            return false;
        else
            if (not scopeMgr:addVar(left:last(), left)) then return false; end
            scopeMgr:addUnusedCheckVar(left); -- 变量需要保证被使用
        end

    elseif (pr.ot == OT_LINE
            or pr.ot == OT_IFBODY
            or pr.ot == OT_ELSEIFBODY
            or pr.ot == OT_ELSEBODY
            or pr.ot == OT_SCOPE) then
        if (pr:empty()) then
            pr.rt = RT_VOID;
        else
            pr.rt = pr:last().rt;
            pr.isArray = pr:last().isArray;
        end
    end

    return true;
end
---@param pr ParsedVar
---@return boolean
function fp.checkExpr(pr)		-- 当一句表达式完成后，检查表达式语法及值
    if (not pr:empty() and not pr:full()) then
        tokenCache:back();
        errorMgr:error("表达式不完整", tokenCache:next().p);
        return false;
    end

    if (not fp.checkAndTickExprObj(pr)) then
        return false;
    end

    return true;
end

---@param pr ParsedVar
---@param right boolean 是否右值
---@return boolean
function fp.parseExpr(pr, right) -- 解析语法，一个表达式,直到 [, ; )]停下
    local token = tokenCache:next();
    local valueDeal = false;

    if (token == nil
            or token.type == TT_LINEPART
            or token.type == TT_PART
            or token.type == TT_SCOPEEND
            or token.type == TT_ABLOCKEND
            or EXPR_TOKEN_NOT_PART_LINE_END[token.type]) then
        tokenCache:back();
        -- 解析完一句表达式完成后，检查表达式语法及值
        return fp.checkExpr(pr);
    end

    -- 处理运算符和变量
    local empty = pr:empty();
    ---@type ParsedVar
    local last; -- = nil;
    if not empty then
        last = pr:allLast();
    end

    if (token.type == TT_VAR and scopeMgr:checkCallAble(token.v)) then
        if (fp.parseType(TT_SCOPESTART, true)) then
            if (not fp.parseCall(pr, token)) then return false; end
        else
            tokenCache:back();
            fp.parseObj(TT_VAR, OT_VAR, pr);
            scopeMgr:addUnusedCheckVar(pr:last()); -- 函数变量需要检查是否被使用
        end
        valueDeal = true;

    elseif (token.type == TT_SCOPESTART) then
        if last ~= nil and last.ot == OT_VAR then
            errorMgr:error("[".. last:get(1).."] 不是一个函数，无法进行调用", last.p);
            return false;
        end

        local obj = fp.createObj(OT_SCOPE, token.p);
        if (not fp.parseExpr(obj, true)) then return false; end
        if (not fp.parseType(TT_SCOPEEND, true)) then
            errorMgr:error("缺少 )", tokenCache:next().p);
            return false;
        end
        pr:push(obj);
        valueDeal = true;

    elseif (token.type == TT_ABLOCKSTART) then -- 左中括号
        local obj = fp.createObj(OT_ARRAY, token.p);
        local tmpObj = fp.createObj(OT_LINE);
        repeat
            if not fp.parseExpr(tmpObj, true) then
                return false;
            end
            obj:push(tmpObj:pop())
        until not fp.parseType(TT_PART, true);
        if (not fp.parseType(TT_ABLOCKEND, true)) then
            errorMgr:error("缺少 ]", token.p);
            return false;
        end
        if obj:empty() then
            obj.rt = RT_ARRAY_ANY;
            obj.isArray = true;
        end
        pr:push(obj);
        valueDeal = true;
        right = true; -- 表示以后的操作是右值操作

    else
        if (token.type == TT_NOT) then -- 逻辑非
            if (empty
                    or (EXPR_OBJ_TWO[last.ot]
                    and not last:full())) then
                local obj = fp.createObj(OT_NOT, token.p);
                pr:push(obj);
            else
                errorMgr:error("一元运算符使用有误:".. token.v, token.p);
                return false;
            end
            valueDeal = true;

            -- 一元运算符+-,本身同时也是二元运算符，当它处于表达式首或是二元符后,认为是一元符
        elseif (EXPR_TOKEN_ONE[token.type]
                and (empty
                or (EXPR_OBJ_TWO[last.ot]
                and not last:full()))) then
            tokenCache:back();
            fp.parseObj(token.type, OT_SIGN_HEAD, pr);
            valueDeal = true;

        elseif (EXPR_TOKEN_TWO[token.type]) then
            -- 不能是空表达式
            if (empty or not last:full()) then
                errorMgr:error("二元运算符[".. token.v.."]使用错误,必须有左操作数", token.p);
                return false;
            end

            -- 右值中不能有赋值操作
            if (token.type == TT_ASSIGN) then
                if (right) then
                    errorMgr:error("右值中不能有赋值操作", token.p);
                    return false;
                end

                -- 赋值运算左值只能为变量
                if (pr:last().ot ~= OT_VAR) then
                    errorMgr:error("左值只能是变量", token.p);
                    return false;
                end
                pr:last().leftValue = true;
                right = true; -- 表示以后的操作是右值操作
                pr:push(fp.createObj(DEFAULT_TT_2_OT[token.type], token.p));
                -- 跳到最后
            elseif (token.type == TT_OR or token.type == TT_AND) then
                pr:push(fp.createObj(DEFAULT_TT_2_OT[token.type], token.p));
            else
                tokenCache:back();
                fp.parseObj(token.type, DEFAULT_TT_2_OT[token.type], pr);
            end
            valueDeal = false;

        elseif (EXPR_TOKEN_NOT_SIGN_VAR[token.type]) then
            if (empty
                    or (OBJ_SIGN[last.ot] and not last:full())) then	-- 表达式可以放在头部或是符号后
                tokenCache:back();
                fp.parseObj(token.type, DEFAULT_TT_2_OT[token.type], pr);
            elseif (empty) then
                errorMgr:error("无效的表达式首:".. token.v, token.p);
                return false;
            end

            valueDeal = true;
        else
            tokenCache:back();
            return false;
        end
    end

    if (valueDeal) then
        local value = pr:pop();

        -- 值处理
        if (not empty
                and last:full()) then
            if last.ot == OT_VAR and token.type == TT_SCOPESTART then
                tokenCache:back();
                errorMgr:error("[".. last:get(1).."] 不是一个函数，无法进行调用", last.p);
                return false;
            end
            errorMgr:error("[".. token.v.."] 之前的表达式不完整，是否缺少 ;", token.p);
            return false;
        end

        if (not empty) then
            last:push(value);
        else
            pr:push(value);
        end
    else
        ---@type ParsedVar
        local sign = pr:pop();
        -- 符号处理
        local obj = pr:get(1);  -- 老的也是符号
        local parent = pr;

        while (obj.ot ~= nil
                and OBJ_SIGN[obj.ot]
                and sign.ot > obj.ot) do	-- 找到一个优先级更底的
            parent = obj;
            -- 不断比优先级
            obj = obj:last();
        end

        -- 比较运算符不能连用
        if (OBJ_COMP_SIGN[sign.ot]
                and OBJ_COMP_SIGN[obj.ot]) then
            errorMgr:error("比较运算符[".. token.v.."]不能连用于比较运算符["..obj:get(1).."]后", token.p);
            return false;
        end

        local old = parent:pop();
        sign:push(old);
        parent:push(sign);
    end

    return fp.parseExpr(pr, right);
end

---@param pr ParsedVar
---@return boolean
function fp.parseIf (pr)
    tokenCache:back();
    -- 条件
    local ifToken = tokenCache:next();
    local ifObj = fp.createObj(OT_IF, ifToken.p);
    if not fp.parseIfCondition(ifObj, ifToken, "if")
            or not fp.parseIfBody(ifObj, OT_IFBODY, "if") then
        return false;
    end

    local lastObj = ifObj;
    while (fp.parseType(TT_ELSEIF, true)) do -- 有elif则一直取
        tokenCache:back();
        -- 条件
        local elIfToken = tokenCache:next();
        local elIfObj = fp.createObj(OT_ELSEIF, elIfToken.p);
        if not fp.parseIfCondition(elIfObj, elIfToken, "elif")
                or not fp.parseIfBody(elIfObj, OT_ELSEIFBODY, "elif") then
            return false;
        end
        lastObj:push(elIfObj);
        lastObj = elIfObj;
    end

    if fp.parseType(TT_ELSE, true) -- 有Else分支
            and not fp.parseIfBody(lastObj, OT_ELSEBODY, "else") then
        return false;
    end

    pr:push(ifObj);  -- 整个if算一行
    return true;
end

---@param ifObj ParsedVar
---@param ifToken ParsedToken
---@param name string
---@return boolean
function fp.parseIfCondition (ifObj, ifToken, name)  -- 解析if或elseif的条件体
    if (not fp.parseType(TT_SCOPESTART, true)) then
        errorMgr:error("需要 (", tokenCache:next().p);
        return false;
    end
    if (not fp.parseExpr(ifObj, true)) then
        tokenCache:back();
        errorMgr:error(name .. "条件有误", tokenCache:next().p);
        return false;
    end
    if (not fp.parseType(TT_SCOPEEND, true)) then
        errorMgr:error("需要 )", tokenCache:next().p);
        return false;
    end

    if (ifObj:get(1).rt ~= RT_BOOLEAN or ifObj:get(1).isArray) then
        errorMgr:error(name .. "条件类型有误[".. ifObj:get(1).rt.."]", ifToken.p);
        return false;
    end
    return true;
end

---@param targetObj ParsedVar
function fp.parseIfBody(targetObj, bodyType, name)      -- 解析if或elseif或else的内容体,targetobj为 if->ifobj elif->elifobj, else->lastobj
    scopeMgr:pushScope(); -- 创建新域

    local isMultiLine = fp.parseType(TT_BLOCKSTART); -- 有 { 表示多行，否则是单行
    tokenCache:back();
    local bodyToken = tokenCache:next();  -- 多行指 {, 非多行指向内容首，需要回退一个
    if not isMultiLine then
        tokenCache:back()
    end
    local bodyObj = fp.createObj(bodyType, bodyToken.p);
    if isMultiLine then
        repeat until not fp.parseLine(bodyObj);
    else
        fp.parseLine(bodyObj); -- 只处理单行，并防止空行
    end
    if (errorMgr:isError()) then
        return false;
    end
    targetObj:push(bodyObj);
    scopeMgr:popScope(); -- 解除新域

    if isMultiLine and not fp.parseType(TT_BLOCKEND, true) then
        -- 多行要找 }
        errorMgr:error(name .. "未找到结束的 }", tokenCache:next().p);
        return false;
    end
    return true;
end

---@param pr ParsedVar
---@return boolean
function fp.parseLine(pr) -- 解析语法，最多一行
    local lineToken = tokenCache:next();
    tokenCache:back();
    local lineObj = fp.createObj(OT_LINE, lineToken.p);
    if (fp.parseExpr(lineObj)) then
        local token = tokenCache:next();

        if (token == nil or token.type == TT_LINEPART) then
            if (not lineObj:empty()) then
                pr.rt = lineObj.rt;
                pr.isArray = lineObj.isArray;
                pr:push(lineObj);
            end
            return true;
        elseif (EXPR_TOKEN_NOT_PART_LINE_END[token.type]) then
            tokenCache:back();
            if (not lineObj:empty()) then
                pr.rt = lineObj.rt;
                pr.isArray = lineObj.isArray;
                pr:push(lineObj);
            end
            return false;
        end

        tokenCache:back();
        errorMgr:error("行尾缺少 ;", tokenCache:next().p);
        return false;
    end

    if (errorMgr:isError()) then return false; end

    if (fp.parseType(TT_IF, true)) then
        if (not fp.parseIf(lineObj)) then return false; end
        pr.rt = lineObj.rt;
        pr.isArray = lineObj.isArray;
        pr:push(lineObj);
        return true;
    end

    return false;
end


function fp.parseGrammar() -- 解析语法
    scopeMgr:reset(); -- 建域
    local obj = fp.parseFun();
    scopeMgr:reset();-- 销毁域

    if (errorMgr:isError()) then return false; end

    if (not tokenCache:over()) then
        errorMgr:error("无法完成语法解析！");
    end

    return obj;
end

local ob={};
---@param obj ParsedVar|string|boolean
---@param prefix string
---@param last boolean
function ob.outObj(obj, prefix, last)
    local type = type(obj);
    if type == "number" or type == "bool" then
        obj = tostring(obj);
    end
    if (obj.ot ~= nil) then
        local tb = {prefix};
        if last then
            table.insert(tb, "└ ");
        else
            table.insert(tb, "├ ");
        end
        table.insert(tb, ObjType2Name(obj.ot));
        if (obj.rt ~= nil and obj.rt ~= "") then
            table.insert(tb, "/");
            table.insert(tb, RT(obj));
        end
        if (obj.p == nil) then
            table.insert(tb, "#nopos");
        end
        ToolLog(table.concat(tb));

        local l = obj:len();
        for i=1,l do
            if last then
                ob.outObj(obj:get(i), prefix .. " ", i == l);
            else
                ob.outObj(obj:get(i), prefix .. "│", i == l);
            end
        end
    else
        if last then
            ToolLog(prefix.."└ "..obj);
        else
            ToolLog(prefix.."├ "..obj);
        end
    end
end

ob.out= function(obj)
    ToolLog("Expr")
    ob.outObj(obj, "", true);
end
------------------------------------------------------------------
---生成函数时的缩进控制
local ePre = {
--    tb = nil,
--    str = nil,
}
-- 不需要格式化
-- function ePre:pushTab() table.insert(ePre.tb, "\t"); ePre.str = table.concat(ePre.tb); end
-- function ePre:popTab() table.remove(ePre.tb); ePre.str = table.concat(ePre.tb); end
-- function ePre:reset() self.tb = {}; self.str = ""; end
function ePre:pushTab()  end
function ePre:popTab()  end
function ePre:reset()  end

------------------------------------------------------------------
local gl = {
    pos = 0,
    list = {},
};
function gl:reset()
    self.pos = 0;
end
function gl:getStr()
    return table.concat(self.list, "", 1, self.pos);
end
function gl:add(str)
    if str == "" then
        return
    end
    self.pos = self.pos + 1;
    self.list[self.pos] = str;
end;
function gl:addLn() self:add(" "); end;
-- 不需要格式化
--function gl:addLn() self:add("\r\n"); end;
--function gl:addPre() self:add(ePre.str); end;
function gl:addPre() end;
function gl:removeLast() self.pos = self.pos - 1; end;
function gl:getLast() return self.list[self.pos]; end;

------------------------------------------------------------------
local erlang = {
    parsers={},
};

local ERLANG_SIGNS = {
    ["=="] = "=:=",
    ["!="] = "=/=",
    ["<="] = "=<",
};

---@param obj ParsedVar
function erlang.parseChild(obj)
    local l = obj:len();
    for i=1,l do
        erlang.parseObj(obj:get(i));
    end
end

---@param obj ParsedVar
function erlang.parseObj(obj)
    if (obj.ot ~= nil) then
        erlang.parsers[obj.ot](obj);
    else
        gl:add(obj);
    end
end

---@param obj ParsedVar
function erlang.parseValue(obj) gl:add(obj:get(1)); end;
---@param obj ParsedVar
function erlang.parseSign2(obj, sign) erlang.parseObj(obj:get(1));gl:add(" ");gl:add(sign);gl:add(" ");erlang.parseObj(obj:get(2)); end;
---@param obj ParsedVar
function erlang.parseSign2Ext(obj)
    local sign = obj:get(1);
    erlang.parseObj(obj:get(2));gl:add(" ");gl:add(ERLANG_SIGNS[sign] or sign);gl:add(" ");erlang.parseObj(obj:get(3));
end;

erlang.parsers[OT_INT] = erlang.parseValue;
erlang.parsers[OT_NUM] = erlang.parseValue;
---@param obj ParsedVar
erlang.parsers[OT_STRING] = function(obj)
    if (funParser.strParser) then
        gl:add(funParser.strParser(obj:get(1)));
    else
        gl:add(obj:get(1))
    end
end
erlang.parsers[OT_BOOLEAN] = erlang.parseValue;
---@param obj ParsedVar
erlang.parsers[OT_VAR] = function(obj)
    if obj.rt == RT_FUNVAR then
        ---@type RealFuncDef
        local erlFunObj;
        local paramCount;
        if obj.funObj == nil then  -- global fun
            local funObj = funParser.currentLib[obj:get(1)];
            paramCount = obj:get(2);
            erlFunObj = funObj.overloads[paramCount].realFunc.erlang;
        else -- global fun ref
            local declare = obj:get(2);
            local overload = obj.funObj.declare2overload[declare];
            erlFunObj = overload.realFunc.erlang;
            paramCount = #overload.params;
        end
        if erlFunObj.isReg then
            gl:add("fun(");
            for i=1,paramCount do
                gl:add("A");
                gl:add(tostring(i));
                gl:add(",");
            end
            if (paramCount > 0) then gl:removeLast() end;
            gl:add(") -> ");

            erlFunObj.funName:gsub("($?)(%d?)([^$]*)", function(h, d, str)
                if h ~= "" and d ~= "" then
                    local argIdx = tonumber(d) + 1;
                    if argIdx > paramCount then
                        return;
                    end
                    gl:add("A");
                    gl:add(tostring(argIdx));
                else
                    gl:add(h);
                    gl:add(d);
                end
                if str ~= "" then
                    gl:add(str);
                end
            end)
            gl:add(" end");
        else
            local funName = "fun ".. erlFunObj.funName .."/"..paramCount;
            gl:add(funName);
        end
    else
        if obj._used ~= true then
            gl:add("_");
        else
            gl:add(obj:get(1));
        end
    end
end;

---@param obj ParsedVar
erlang.parsers[OT_ASSIGN] = function(obj) erlang.parseSign2(obj, " = "); end
---@param obj ParsedVar
erlang.parsers[OT_OR] = function(obj) erlang.parseSign2(obj, " orelse "); end
---@param obj ParsedVar
erlang.parsers[OT_AND] = function(obj) erlang.parseSign2(obj, " andalso "); end
erlang.parsers[OT_COMP] = erlang.parseSign2Ext;
erlang.parsers[OT_COMP_NUM] = erlang.parseSign2Ext;
erlang.parsers[OT_CALC_INT_NUM] = erlang.parseSign2Ext;
---@param obj ParsedVar
erlang.parsers[OT_CALC_POW] = function(obj) gl:add("math:pow("); erlang.parseObj(obj:get(2)); gl:add(", ");erlang.parseObj(obj:get(3));gl:add(")") end;
---@param obj ParsedVar
erlang.parsers[OT_NOT] = function(obj) gl:add("not "); erlang.parseObj(obj:get(1)) end;
---@param obj ParsedVar
erlang.parsers[OT_SIGN_HEAD] = function (obj) gl:add(obj:get(1)); erlang.parseObj(obj:get(2)); end;
---@param obj ParsedVar
erlang.parsers[OT_IF] = function (obj)
    gl:add("case ");
    erlang.parseObj(obj:get(1));
    gl:add(" of");
    gl:addLn();

    ePre:pushTab();
    gl:addPre();
    gl:add("true ->");
    gl:addLn();
    ePre:pushTab();
    if (obj:get(2):empty())then
        gl:addPre();
        gl:add("none");
    else
        erlang.parseObj(obj:get(2));
        gl:removeLast();
        gl:removeLast();
    end

    gl:add(";");
    gl:addLn();
    ePre:popTab();
    gl:addPre();
    gl:add("_ ->");
    gl:addLn();
    ePre:pushTab();
    if (obj:len() > 2) then
        local child = obj:get(3);
        if child.ot == OT_ELSEIF then
            gl:addPre();
            erlang.parseObj(child);
        else
            if (obj:get(3):empty())then
                gl:addPre();
                gl:add("none");
            else
                erlang.parseObj(obj:get(3));
                gl:removeLast();
                gl:removeLast();
            end
        end
        gl:addLn();
    else
        gl:addPre();
        gl:add("none");
        gl:addLn();
    end
    ePre:popTab();
    ePre:popTab();
    gl:addPre();
    gl:add("end");
end;
erlang.parsers[OT_ELSEIF] = erlang.parsers[OT_IF];
---@param obj ParsedVar
erlang.parsers[OT_CALL] = function (obj)
    local paramCount = obj:len() - 1;

    local erlFunObj = funParser.currentLib[obj:get(1)].overloads[paramCount].realFunc.erlang;
    if erlFunObj.isReg then
        -- 替换调用
        erlFunObj.funName:gsub("($?)(%d?)([^$]*)", function(h, d, str)
            if h ~= "" and d ~= "" then
                local argIdx = tonumber(d) + 1;
                if argIdx > paramCount then
                    return;
                end
                erlang.parseObj(obj:get(argIdx + 1));
            else
                gl:add(h);
                gl:add(d);
            end
            if str ~= "" then
                gl:add(str);
            end
        end)
    else -- 正常调用
        gl:add(erlFunObj.funName);
        gl:add("(");
        for i=1,paramCount do
            erlang.parseObj(obj:get(i+1));
            gl:add(", ");
        end
        if paramCount > 0 then
            gl:removeLast();
        end
        gl:add(")");
    end
end
---@param obj ParsedVar
erlang.parsers[OT_FUN] = function(obj)
    gl:add(obj:get(FUN_NAME_OBJ_IDX));
    gl:add("(");
    local params = obj:get(1);
    local pcount = params:len();
    for i=1,pcount do
        erlang.parseObj(params:get(i));
        if (i ~= pcount) then
            gl:add(", ");
        end
    end
    gl:add(") ->");
    gl:addLn();

    ePre:pushTab();
    local body = obj:get(FUN_BODY_OBJ_IDX);
    erlang.parseObj(body);
    gl:removeLast();
    ePre:popTab();

    gl:removeLast();
    gl:add(".");
end
---@param obj ParsedVar
erlang.parsers[OT_BLOCK] = function(obj)
    erlang.parseChild(obj);
    gl:removeLast();
    gl:removeLast();
    gl:add(".");
end
---@param obj ParsedVar
erlang.parsers[OT_LINE] = function(obj)
    gl:addPre();
    erlang.parseObj(obj:get(1));
    if (gl:getLast() ~= ".") then
        gl:add(",");
    end
    gl:addLn();
end
---@param obj ParsedVar
erlang.parsers[OT_SCOPE] = function(obj)
    gl:add("(");
    ePre:pushTab();
    erlang.parseObj(obj:get(1));
    ePre:popTab();
    gl:add(")");
end
---@param obj ParsedVar
erlang.parsers[OT_ARRAY] = function(obj)
    gl:add("[");
    ePre:pushTab();
    local l = obj:len()
    for i = 1, l do
        erlang.parseObj(obj:get(i));
        if i < l then gl:add(", "); end
    end
    ePre:popTab();
    gl:add("]");
end

erlang.parsers[OT_FUNBODY] = erlang.parseChild;
erlang.parsers[OT_FUNPARAM] = erlang.parsers[OT_VAR];
erlang.parsers[OT_IFBODY] = erlang.parseChild;
erlang.parsers[OT_ELSEIFBODY] = erlang.parseChild;
erlang.parsers[OT_ELSEBODY] = erlang.parseChild;
---@param obj ParsedVar
function erlang.generate(obj)
    gl:reset();
    ePre:reset();
    erlang.parseObj(obj);
    return gl:getStr();
end

------------------------------------------------------------------
local lua = {
    parsers={},
};
local LUA_SIGNS = {
    ["!="] = "~="
}
---@param obj ParsedVar
function lua.parseChild(obj)
    local l = obj:len();
    for i=1,l do
        lua.parseObj(obj:get(i));
    end
end
---@param obj ParsedVar
function lua.parseObj(obj)
    if (obj.ot ~= nil) then
        lua.parsers[obj.ot](obj);
    else
        gl:add(obj);
    end
end
---@param obj ParsedVar
function lua.parseValue(obj) gl:add(obj:get(1)); end;
---@param obj ParsedVar
function lua.parseSign2(obj, sign) lua.parseObj(obj:get(1));gl:add(sign); lua.parseObj(obj:get(2)); end;
---@param obj ParsedVar
function lua.parseSign2Ext(obj)
    local sign = obj:get(1);
    lua.parseObj(obj:get(2));gl:add(LUA_SIGNS[sign] or sign); lua.parseObj(obj:get(3));
end;
lua.parsers[OT_INT] = lua.parseValue;
lua.parsers[OT_NUM] = lua.parseValue;
---@param obj ParsedVar
lua.parsers[OT_STRING] = function(obj)
    if (funParser.strParser) then
        gl:add(funParser.strParser(obj:get(1)));
    else
        gl:add(obj:get(1))
    end
end;
lua.parsers[OT_BOOLEAN] = lua.parseValue;
---一个特殊的操作，如果是导出给pb，cs使用，则这里临时改变成获取csfunc列
lua.getRealFunc = function(realFunc) 
    return realFunc.lua 
    -- return Works.ExportPbFlag == true and realFunc.cs or realFunc.lua 
end
---@param obj ParsedVar
lua.parsers[OT_VAR] = function(obj)
    if (obj.rt == RT_FUNVAR) then
        local luaFunObj;
        local paramCount;
        if obj.funObj == nil then  -- global fun
            local funObj = funParser.currentLib[obj:get(1)];
            paramCount = obj:get(2);
            luaFunObj = lua.getRealFunc(funObj.overloads[paramCount].realFunc);
        else -- global fun ref
            local declare = obj:get(2);
            local overload = obj.funObj.declare2overload[declare];
            luaFunObj = lua.getRealFunc(overload.realFunc);
            paramCount = #overload.params;
        end
        if luaFunObj.isReg then
            gl:add("function(");
            for i=1,paramCount do
                gl:add("A");
                gl:add(tostring(i));
                gl:add(",");
            end
            if (paramCount > 0) then gl:removeLast() end;
            gl:add(") return ");

            luaFunObj.funName:gsub("($?)(%d?)([^$]*)", function(h, d, str)
                if h ~= "" and d ~= "" then
                    local argIdx = tonumber(d) + 1;
                    if argIdx > paramCount then
                        return;
                    end
                    gl:add("A");
                    gl:add(tostring(argIdx));
                else
                    gl:add(h);
                    gl:add(d);
                end
                if str ~= "" then
                    gl:add(str);
                end
            end)
            gl:add("; end");
        else
            gl:add(luaFunObj.funName);
        end
    else
        if obj._used ~= true then
            gl:add("_");
        else
            gl:add(obj:get(1));
        end
    end
end;

---@param obj ParsedVar
lua.parsers[OT_ASSIGN] = function(obj) gl:add("local "); lua.parseSign2(obj, "="); end
---@param obj ParsedVar
lua.parsers[OT_OR] = function(obj) lua.parseSign2(obj, " or "); end
---@param obj ParsedVar
lua.parsers[OT_AND] = function(obj) lua.parseSign2(obj, " and "); end
lua.parsers[OT_COMP] = lua.parseSign2Ext;
lua.parsers[OT_COMP_NUM] = lua.parseSign2Ext;
lua.parsers[OT_CALC_INT_NUM] = lua.parseSign2Ext;
lua.parsers[OT_CALC_POW] = lua.parseSign2Ext;
---@param obj ParsedVar
lua.parsers[OT_NOT] = function(obj) gl:add("not "); lua.parseObj(obj:get(1)) end;
---@param obj ParsedVar
lua.parsers[OT_SIGN_HEAD] = function (obj) gl:add(obj:get(1)); lua.parseObj(obj:get(2)); end;
---@param obj ParsedVar
lua.parsers[OT_IF] = function (obj)
    gl:add("if ");
    lua.parseObj(obj:get(1));
    gl:add(" then");
    gl:addLn();

    ePre:pushTab();
    if not obj:get(2):empty()then
        lua.parseObj(obj:get(2));
    end
    ePre:popTab();

    local lastObj = obj;
    while (lastObj:len() > 2) do
        local ot = lastObj:get(3);
        if ot.ot == OT_ELSEIF then
            gl:addPre();
            gl:add("elseif ");
            lua.parseObj(ot:get(1));
            gl:add(" then");
            gl:addLn();
            ePre:pushTab();
            lua.parseObj(ot:get(2));
            ePre:popTab();
            lastObj = ot;
        else
            gl:addPre();
            gl:add("else");
            gl:addLn();
            ePre:pushTab();
            lua.parseObj(ot);
            ePre:popTab();
            break;
        end
    end

    gl:addPre();
    gl:add("end");
    gl:addLn();
end;
lua.parsers[OT_ELSEIF] = lua.parsers[OT_IF];
---@param obj ParsedVar
lua.parsers[OT_CALL] = function (obj)
    local paramCount = obj:len() - 1;
    local luaFunObj = lua.getRealFunc(funParser.currentLib[obj:get(1)].overloads[paramCount].realFunc);
    if luaFunObj.isReg then
        -- 替换调用
        luaFunObj.funName:gsub("($?)(%d?)([^$]*)", function(h, d, str)
            if h ~= "" and d ~= "" then
                local argIdx = tonumber(d) + 1;
                if argIdx > paramCount then
                    return;
                end
                lua.parseObj(obj:get(argIdx + 1));
            else
                gl:add(h);
                gl:add(d);
            end
            if str ~= "" then
                gl:add(str);
            end
        end)
    else -- 正常调用
        gl:add(luaFunObj.funName);
        gl:add("(");
        for i = 1,paramCount do
            lua.parseObj(obj:get(i + 1));
            gl:add(",");
        end
        if paramCount > 0 then
            gl:removeLast();
        end
        gl:add(")");
    end
end
---@param obj ParsedVar
lua.parsers[OT_FUN] = function(obj)
    gl:add("function ");
    gl:add(obj:get(FUN_NAME_OBJ_IDX));
    gl:add("(");
    local params = obj:get(1);
    local pcount = params:len();
    for i=1,pcount do
        lua.parseObj(params:get(i));
        if (i ~= pcount) then
            gl:add(",");
        end
    end
    gl:add(")");
    gl:addLn();

    ePre:pushTab();
    lua.parseObj(obj:get(FUN_BODY_OBJ_IDX));
    ePre:popTab();

    gl:addPre();
    gl:add("end");
end
---@param obj ParsedVar
lua.parsers[OT_BLOCK] = function(obj)
    lua.parseChild(obj);
    gl:removeLast();
    gl:removeLast();
end
---@param obj ParsedVar
lua.parsers[OT_LINE] = function(obj)
    gl:addPre();
    if (obj._returnLine == true) then
        gl:add("return ");
    end
    lua.parseObj(obj:get(1));
    if (obj:get(1).ot ~= OT_IF) then
        gl:add(";");
    end
    gl:addLn();
end
---@param obj ParsedVar
lua.parsers[OT_SCOPE] = function(obj)
    gl:add("(");
    ePre:pushTab();
    lua.parseObj(obj:get(1));
    ePre:popTab();
    gl:add(")");
end
---@param obj ParsedVar
lua.parsers[OT_ARRAY] = function(obj)
    gl:add("{");
    ePre:pushTab();
    local l = obj:len()
    for i = 1, l do
        lua.parseObj(obj:get(i));
        if i < l then gl:add(", "); end
    end
    ePre:popTab();
    gl:add("}");
end
lua.parsers[OT_FUNBODY] = lua.parseChild;
lua.parsers[OT_FUNPARAM] = lua.parsers[OT_VAR];
lua.parsers[OT_IFBODY] = lua.parseChild;
lua.parsers[OT_ELSEIFBODY] = lua.parseChild;
lua.parsers[OT_ELSEBODY] = lua.parseChild;
---@param obj ParsedVar
function lua.generate(obj)
    gl:reset();
    ePre:reset();
    lua.parseObj(obj);
    return gl:getStr();
end

------------------------------------------------------------------
local java = {
    parsers={},
};
---@param obj ParsedVar
function java.parseChild(obj)
    local l = obj:len();
    for i=1,l do
        java.parseObj(obj:get(i));
    end
end
---@param obj ParsedVar
function java.parseObj(obj)
    if (obj.ot ~= nil) then
        java.parsers[obj.ot](obj);
    else
        gl:add(obj);
    end
end
---@param obj ParsedVar
function java.parseValue(obj) gl:add(obj:get(1)); end;
---@param obj ParsedVar
function java.parseSign2(obj, sign) java.parseObj(obj:get(1));gl:add(sign); java.parseObj(obj:get(2)); end;
---@param obj ParsedVar
function java.parseSign2Ext(obj) java.parseObj(obj:get(2));gl:add(obj:get(1)); java.parseObj(obj:get(3)); end;
java.parsers[OT_INT] = function(obj) gl:add(obj:get(1));gl:add("L"); end;
java.parsers[OT_NUM] = java.parseValue;
---@param obj ParsedVar
java.parsers[OT_STRING] = function(obj)
    if (funParser.strParser) then
        gl:add(funParser.strParser(obj:get(1)));
    else
        gl:add(obj:get(1))
    end
end;
java.parsers[OT_BOOLEAN] = java.parseValue;
---@param obj ParsedVar
java.parsers[OT_VAR] = function(obj)
    if (obj.rt == RT_FUNVAR) then
        local javaFunObj;
        local paramCount;
        if obj.funObj == nil then  -- global fun
            local funObj = funParser.currentLib[obj:get(1)];
            paramCount = obj:get(2);
            javaFunObj = funObj.overloads[paramCount].realFunc.java;
        else -- global fun ref
            local declare = obj:get(2);
            local overload = obj.funObj.declare2overload[declare];
            javaFunObj = overload.realFunc.java;
            paramCount = #overload.params;
        end
        if javaFunObj.isReg then
            gl:add("(");
            for i=1,paramCount do
                gl:add("A");
                gl:add(tostring(i));
                gl:add(",");
            end
            if (paramCount > 0) then gl:removeLast() end;
            gl:add(") -> { return ");

            javaFunObj.funName:gsub("($?)(%d?)([^$]*)", function(h, d, str)
                if h ~= "" and d ~= "" then
                    local argIdx = tonumber(d) + 1;
                    if argIdx > paramCount then
                        return;
                    end
                    gl:add("A");
                    gl:add(tostring(argIdx));
                else
                    gl:add(h);
                    gl:add(d);
                end
                if str ~= "" then
                    gl:add(str);
                end
            end)
            gl:add("; }");
        else
            gl:add(javaFunObj.funName);
        end
    else
        gl:add(obj:get(1));
    end
end;

---@param obj ParsedVar
java.parsers[OT_ASSIGN] = function(obj) gl:add("var "); java.parseSign2(obj, "="); end
---@param obj ParsedVar
java.parsers[OT_OR] = function(obj) java.parseSign2(obj, " || "); end
---@param obj ParsedVar
java.parsers[OT_AND] = function(obj) java.parseSign2(obj, " && "); end
java.parsers[OT_COMP] = java.parseSign2Ext;
java.parsers[OT_COMP_NUM] = java.parseSign2Ext;
java.parsers[OT_CALC_INT_NUM] = java.parseSign2Ext;
---@param obj ParsedVar
java.parsers[OT_CALC_POW] = function(obj) gl:add("Math.pow("); java.parseObj(obj:get(2)); gl:add(", ");java.parseObj(obj:get(3));gl:add(")") end;
---@param obj ParsedVar
java.parsers[OT_NOT] = function(obj) gl:add("!"); java.parseObj(obj:get(1)) end;
---@param obj ParsedVar
java.parsers[OT_SIGN_HEAD] = function (obj) gl:add(obj:get(1)); java.parseObj(obj:get(2)); end;
---@param obj ParsedVar
java.parsers[OT_IF] = function (obj)
    gl:add("if (");
    java.parseObj(obj:get(1));
    gl:add(") {");
    gl:addLn();

    ePre:pushTab();
    if not obj:get(2):empty()then
        java.parseObj(obj:get(2));
    end
    ePre:popTab();

    local lastObj = obj;
    while (lastObj:len() > 2) do
        local ot = lastObj:get(3);
        if ot.ot == OT_ELSEIF then
            gl:addPre();
            gl:add("} else if (");
            java.parseObj(ot:get(1));
            gl:add(" ) {");
            gl:addLn();
            ePre:pushTab();
            java.parseObj(ot:get(2));
            ePre:popTab();
            lastObj = ot;
        else
            gl:addPre();
            gl:add("} else {");
            gl:addLn();
            ePre:pushTab();
            java.parseObj(ot);
            ePre:popTab();
            break;
        end
    end

    gl:addPre();
    gl:add("}");
    gl:addLn();
end;
java.parsers[OT_ELSEIF] = java.parsers[OT_IF];
---@param obj ParsedVar
java.parsers[OT_CALL] = function (obj)
    local paramCount = obj:len() - 1;
    local javaFunObj = funParser.currentLib[obj:get(1)].overloads[paramCount].realFunc.java;
    if javaFunObj.isReg then
        -- 替换调用
        javaFunObj.funName:gsub("($?)(%d?)([^$]*)", function(h, d, str)
            if h ~= "" and d ~= "" then
                local argIdx = tonumber(d) + 1;
                if argIdx > paramCount then
                    return;
                end
                java.parseObj(obj:get(argIdx + 1));
            else
                gl:add(h);
                gl:add(d);
            end
            if str ~= "" then
                gl:add(str);
            end
        end)
    else -- 正常调用
        gl:add(javaFunObj.funName);
        gl:add("(");
        for i = 1,paramCount do
            java.parseObj(obj:get(i + 1));
            gl:add(",");
        end
        if paramCount > 0 then
            gl:removeLast();
        end
        gl:add(")");
    end
end
---@param obj ParsedVar
java.parsers[OT_FUN] = function(obj)
    gl:add(obj:get(FUN_NAME_OBJ_IDX));
    gl:add("(");
    local params = obj:get(1);
    local pcount = params:len();
    for i=1,pcount do
        java.parseObj(params:get(i));
        if (i ~= pcount) then
            gl:add(",");
        end
    end
    gl:add(") -> {");
    gl:addLn();

    ePre:pushTab();
    java.parseObj(obj:get(FUN_BODY_OBJ_IDX));
    ePre:popTab();

    gl:addPre();
    gl:add("}");
end
---@param obj ParsedVar
java.parsers[OT_BLOCK] = function(obj)
    java.parseChild(obj);
    gl:removeLast();
    gl:removeLast();
end
---@param obj ParsedVar
java.parsers[OT_LINE] = function(obj)
    gl:addPre();
    if (obj._returnLine == true) then
        gl:add("return ");
    end
    java.parseObj(obj:get(1));
    if (obj:get(1).ot ~= OT_IF) then
        gl:add(";");
    end
    gl:addLn();
end
---@param obj ParsedVar
java.parsers[OT_SCOPE] = function(obj)
    gl:add("(");
    ePre:pushTab();
    java.parseObj(obj:get(1));
    ePre:popTab();
    gl:add(")");
end
---@param obj ParsedVar
java.parsers[OT_ARRAY] = function(obj)
    gl:add("new ");
    gl:add(funMgr:GetLanTypeStr(obj.rt, "java"));
    gl:add("[] {");
    ePre:pushTab();
    local l = obj:len()
    for i = 1, l do
        java.parseObj(obj:get(i));
        if i < l then gl:add(", "); end
    end
    ePre:popTab();
    gl:add("}");
end
java.parsers[OT_FUNBODY] = java.parseChild;
java.parsers[OT_FUNPARAM] = java.parsers[OT_VAR];
java.parsers[OT_IFBODY] = java.parseChild;
java.parsers[OT_ELSEIFBODY] = java.parseChild;
java.parsers[OT_ELSEBODY] = java.parseChild;
---@param obj ParsedVar
function java.generate(obj)
    gl:reset();
    ePre:reset();
    java.parseObj(obj);
    return gl:getStr();
end
------------------------------------------------------------------
------------------------------------------------------------------
local cs = {
    parsers={},
};
---@param obj ParsedVar
function cs.parseChild(obj)
    local l = obj:len();
    for i=1,l do
        cs.parseObj(obj:get(i));
    end
end
---@param obj ParsedVar
function cs.parseObj(obj)
    if (obj.ot ~= nil) then
        cs.parsers[obj.ot](obj);
    else
        gl:add(obj);
    end
end
---@param obj ParsedVar
function cs.parseValue(obj) gl:add(obj:get(1)); gl:add("f"); end;
function cs.parseBoolValue(obj) gl:add(obj:get(1));end;
---@param obj ParsedVar
function cs.parseSign2(obj, sign) cs.parseObj(obj:get(1));gl:add(sign); cs.parseObj(obj:get(2)); end;
---@param obj ParsedVar
function cs.parseSign2Ext(obj) cs.parseObj(obj:get(2));gl:add(obj:get(1)); cs.parseObj(obj:get(3)); end;
cs.parsers[OT_INT] = function(obj) gl:add(obj:get(1)); end; ---gl:add("L"); end;
cs.parsers[OT_NUM] = cs.parseValue;
---@param obj ParsedVar
cs.parsers[OT_STRING] = function(obj)
    if (funParser.strParser) then
        gl:add(funParser.strParser(obj:get(1)));
    else
        gl:add(obj:get(1))
    end
end;
cs.parsers[OT_BOOLEAN] = cs.parseBoolValue;
---@param obj ParsedVar
cs.parsers[OT_VAR] = function(obj)
    if (obj.rt == RT_FUNVAR) then
        local csFunObj;
        local paramCount;
        if obj.funObj == nil then  -- global fun
            local funObj = funParser.currentLib[obj:get(1)];
            paramCount = obj:get(2);
            csFunObj = funObj.overloads[paramCount].realFunc.cs;
        else -- global fun ref
            local declare = obj:get(2);
            local overload = obj.funObj.declare2overload[declare];
            csFunObj = overload.realFunc.cs;
            paramCount = #overload.params;
        end
        if csFunObj.isReg then
            gl:add("(");
            for i=1,paramCount do
                gl:add("A");
                gl:add(tostring(i));
                gl:add(",");
            end
            if (paramCount > 0) then gl:removeLast() end;
            gl:add(") -> { return ");

            csFunObj.funName:gsub("($?)(%d?)([^$]*)", function(h, d, str)
                if h ~= "" and d ~= "" then
                    local argIdx = tonumber(d) + 1;
                    if argIdx > paramCount then
                        return;
                    end
                    gl:add("A");
                    gl:add(tostring(argIdx));
                else
                    gl:add(h);
                    gl:add(d);
                end
                if str ~= "" then
                    gl:add(str);
                end
            end)
            gl:add("; }");
        else
            gl:add(csFunObj.funName);
        end
    else
        gl:add(obj:get(1));
    end
end;

---@param obj ParsedVar
cs.parsers[OT_ASSIGN] = function(obj) gl:add("var "); cs.parseSign2(obj, "="); end
---@param obj ParsedVar
cs.parsers[OT_OR] = function(obj) cs.parseSign2(obj, " || "); end
---@param obj ParsedVar
cs.parsers[OT_AND] = function(obj) cs.parseSign2(obj, " && "); end
cs.parsers[OT_COMP] = cs.parseSign2Ext;
cs.parsers[OT_COMP_NUM] = cs.parseSign2Ext;
cs.parsers[OT_CALC_INT_NUM] = cs.parseSign2Ext;
---@param obj ParsedVar
cs.parsers[OT_CALC_POW] = function(obj) gl:add("Math.pow("); cs.parseObj(obj:get(2)); gl:add(", ");cs.parseObj(obj:get(3));gl:add(")") end;
---@param obj ParsedVar
cs.parsers[OT_NOT] = function(obj) gl:add("!"); cs.parseObj(obj:get(1)) end;
---@param obj ParsedVar
cs.parsers[OT_SIGN_HEAD] = function (obj) gl:add(obj:get(1)); cs.parseObj(obj:get(2)); end;
---@param obj ParsedVar
cs.parsers[OT_IF] = function (obj)
    gl:add("if (");
    cs.parseObj(obj:get(1));
    gl:add(") {");
    gl:addLn();

    ePre:pushTab();
    if not obj:get(2):empty()then
        cs.parseObj(obj:get(2));
    end
    ePre:popTab();

    local lastObj = obj;
    while (lastObj:len() > 2) do
        local ot = lastObj:get(3);
        if ot.ot == OT_ELSEIF then
            gl:addPre();
            gl:add("} else if (");
            cs.parseObj(ot:get(1));
            gl:add(" ) {");
            gl:addLn();
            ePre:pushTab();
            cs.parseObj(ot:get(2));
            ePre:popTab();
            lastObj = ot;
        else
            gl:addPre();
            gl:add("} else {");
            gl:addLn();
            ePre:pushTab();
            cs.parseObj(ot);
            ePre:popTab();
            break;
        end
    end

    gl:addPre();
    gl:add("}");
    gl:addLn();
end;
cs.parsers[OT_ELSEIF] = cs.parsers[OT_IF];
---@param obj ParsedVar
cs.parsers[OT_CALL] = function (obj)
    local paramCount = obj:len() - 1;
    local csFunObj = funParser.currentLib[obj:get(1)].overloads[paramCount].realFunc.cs;
    if csFunObj.isReg then
        -- 替换调用
        csFunObj.funName:gsub("($?)(%d?)([^$]*)", function(h, d, str)
            if h ~= "" and d ~= "" then
                local argIdx = tonumber(d) + 1;
                if argIdx > paramCount then
                    return;
                end
                cs.parseObj(obj:get(argIdx + 1));
            else
                gl:add(h);
                gl:add(d);
            end
            if str ~= "" then
                gl:add(str);
            end
        end)
    else -- 正常调用
        gl:add(csFunObj.funName);
        gl:add("(");
        for i = 1,paramCount do
            cs.parseObj(obj:get(i + 1));
            gl:add(",");
        end
        if paramCount > 0 then
            gl:removeLast();
        end
        gl:add(")");
    end
end
---@param obj ParsedVar
cs.parsers[OT_FUN] = function(obj)
    gl:add(obj:get(FUN_NAME_OBJ_IDX));
    gl:add("(");
    local params = obj:get(1);
    local pcount = params:len();
    for i=1,pcount do
        cs.parseObj(params:get(i));
        if (i ~= pcount) then
            gl:add(",");
        end
    end
    gl:add(") -> {");
    gl:addLn();

    ePre:pushTab();
    cs.parseObj(obj:get(FUN_BODY_OBJ_IDX));
    ePre:popTab();

    gl:addPre();
    gl:add("}");
end
---@param obj ParsedVar
cs.parsers[OT_BLOCK] = function(obj)
    cs.parseChild(obj);
    gl:removeLast();
    gl:removeLast();
end
---@param obj ParsedVar
cs.parsers[OT_LINE] = function(obj)
    gl:addPre();
    if (obj._returnLine == true) then
        gl:add("return ");
    end
    cs.parseObj(obj:get(1));
    if (obj:get(1).ot ~= OT_IF) then
        gl:add(";");
    end
    gl:addLn();
end
---@param obj ParsedVar
cs.parsers[OT_SCOPE] = function(obj)
    gl:add("(");
    ePre:pushTab();
    cs.parseObj(obj:get(1));
    ePre:popTab();
    gl:add(")");
end
---@param obj ParsedVar
cs.parsers[OT_ARRAY] = function(obj)
    gl:add("new ");
    gl:add(funMgr:GetLanTypeStr(obj.rt, "cs"));
    gl:add("[] {");
    ePre:pushTab();
    local l = obj:len()
    for i = 1, l do
        cs.parseObj(obj:get(i));
        if i < l then gl:add(", "); end
    end
    ePre:popTab();
    gl:add("}");
end
cs.parsers[OT_FUNBODY] = cs.parseChild;
cs.parsers[OT_FUNPARAM] = cs.parsers[OT_VAR];
cs.parsers[OT_IFBODY] = cs.parseChild;
cs.parsers[OT_ELSEIFBODY] = cs.parseChild;
cs.parsers[OT_ELSEBODY] = cs.parseChild;
---@param obj ParsedVar
function cs.generate(obj)
    gl:reset();
    ePre:reset();
    cs.parseObj(obj);
    return gl:getStr();
end
------------------------------------------------------------------
local FunGenerator = {};
FunGenerator.erlang = erlang.generate;
FunGenerator.lua = lua.generate;
FunGenerator.java = java.generate;
FunGenerator.cs = cs.generate;
------------------------------------------------------------------
--- overload 函数声明对象
---@class Overload
local Overload = {};
local OverloadMt = {__index = Overload};
function Overload:init()
    ---每个参数是否数组
    ---@type boolean[]
    self.paramArray = {};
    ---每个参数的函数声明（函数参数才有，别的参数没有）
    ---@type string[]
    self.params = {};
    ---每个参数的函数声明（函数参数才有，别的参数没有）
    ---@type string[]
    self.paramFunDeclares = {};
    ---Group到函数声明
    ---@type {erlang:RealFuncDef, lua:RealFuncDef, java:RealFuncDef, cs:RealFuncDef}
    self.realFunc = {};
    ---需要表格转换的索引
    ---@type number[]
    self.tbc={};
    ---需要表格转换的名字，和 tbc 位置对应
    ---@type string[]
    self.tbn={};
    ---函数声明,如 fun(num|num)bool 这样
    ---@type string
    self.declare = nil;
    ---函数关联了什么表
    ---@type Sheet.CSheet
    self.refTb = nil;
    ---函数关联了该表中的哪个ID
    ---@type number
    self.refId = nil;
end
local TMP_PARAM_ARR = {};
--- 添加参数定义
---@param str string @参数文本，是个字符串，数组以 [] 结尾，关联表则是用 $ 首尾包起来
---@return string @返回用于拼装 declear的参数文本
function Overload:pushParamDef(str)
    local funVarLen = STRLEN_FUNVAR; -- len of "fun" -> 3
    -- 解析参数列表，支持 函数、其他类型及它们的数组格式
    if (str:sub(1, funVarLen) == RT_FUNVAR) then
        -- 解析 fun 函数
        table.insert(self.paramArray, false);
        table.insert(self.params, RT_FUNVAR);
        table.insert(self.paramFunDeclares, str);
    else
        -- 解析普通变量，如果是 [] 结尾，则是数组
        if str:sub(-2, -1) == "[]" then
            table.insert(self.paramArray, true);
            str = str:sub(1, -3);
        else
            table.insert(self.paramArray, false);
        end
        table.insert(self.params, str);
        table.insert(self.paramFunDeclares, 0);
        if (str:sub(1, 1) == "$") then
            table.insert(self.tbc, #self.params);

            if (str:sub(-1, -1) == "$") then -- 兼容尾巴没有$的情况
                table.insert(self.tbn, str:sub(2, -2));
            else
                table.insert(self.tbn, str:sub(2, -1));
            end
        end
    end
end

--- 添加参数定义数组
---@param strList string[] @参数文本，是个字符串，数组以 [] 结尾，关联表则是用 $ 首尾包起来
---@return string @返回用于拼装 declear的参数文本
function Overload:pushParamDefs(strList)
    for argIdx = 1, #strList do
        self:pushParamDef(strList[argIdx]);
    end
end

function Overload:checkTbName()
    local tbnLen = #self.tbn;
    for i = 1,tbnLen do
        if not mgr.name2sheet[self.tbn[i]] then
            return false, self.tbc[i], self.tbn[i];
        end
    end
    return true;
end

--- 生成函数定义，用于后续匹配参数时使用
---@param retStr string @返回值类型文本
function Overload:GenDeclare(retStr)
    local tmpList = TMP_PARAM_ARR;
    local params = self.params;
    local paramIsArray = self.paramArray;
    tmpList[1] = "fun(";
    local idx = 2;
    local len = #params;
    for i=1, len do
        tmpList[idx] = params[i];
        idx = idx + 1;
        if paramIsArray[i] then
            tmpList[idx] = "[]";
            idx = idx + 1;
        end
        if i < len then
            tmpList[idx] = "|";
            idx = idx + 1;
        end
    end
    tmpList[idx] = ")";
    idx = idx + 1;
    tmpList[idx] = retStr or RT_VOID;
    self.declare = table.concat(tmpList, nil,1, idx);
end

------------------------------------------------------------------
--- funParser
function funParser:reset()
    errorMgr:reset();
    charCache:reset();
    tokenCache:reset();

    self.callCnt = 0;
end


---@param isReg boolean
---@param funName string
---@return RealFuncDef
function funParser:createFunDef(isReg, funName)
    ---@class RealFuncDef
    local funDef = {
        ---是否替换表达式
        ---@type boolean
        isReg = isReg,
        ---函数名或表达式名
        ---@type string
        funName = funName
    };
    return funDef;
end

---@return Overload
function funParser:createOverload()
    ---@type Overload
    local overload = setmetatable({}, OverloadMt);
    overload:init();
    return overload;
end

---@return FunVar
function funParser:createFunObj()
    ---@class FunVar:Var
    local obj = {
        ---表示函数返回值的类型
        ---@type string
        retRt = RT_VOID,
        ---表示函数返回值是否数组
        ---@type boolean
        retIsArray = false,
        ---通过参数个数取重载的表
        ---@type table<number, Overload>
        overloads = {},
        ---通过函数的声明取数取重载的表
        ---@type table<string, Overload>
        declare2overload={}
    };
    obj.ot = OT_FUN;
    obj.rt = RT_FUNVAR;
    obj.isArray = false;
    return obj;
end

---@param baseLib table<string, FunVar>
---@param lib table<string, FunVar>
function funParser:LoadLib(baseLib, lib, idList)
    local funVarLen = STRLEN_FUNVAR; -- len of "fun" -> 3

    local parsers = {"lua", "erlang", "java", "cs"};
    local parserFieldCodes = {"luafun", "erlangfun", "javafun", "csfun"};

    -- 加载列表
    local tb = mgr.name2sheet["接口表"];
    local nameF = tb.code2field["name"];
    local paramF = tb.code2field["param"];
    local retF = tb.code2field["ret"];
    local parserFields = {};
    for i, code in ipairs(parserFieldCodes) do
        parserFields[parsers[i]] = tb.code2field[code];
    end
    for i = 1, #idList do
        local recIdx = tb:GetRecIdx(idList[i]);
        local overload = self:createOverload();
        for lanIdx, language in ipairs(parsers) do
            ---@type string
            local funStr = parserFields[parsers[lanIdx]]:GetValue(recIdx);
            local isReg = funStr:sub(1,2) == "$:";
            if isReg then
                funStr = funStr:sub(3);
            end
            overload.realFunc[language] = self:createFunDef(isReg, funStr);
        end
        local paramStr = paramF:GetValue(recIdx);
        paramStr:gsub("[^,]+", function(s) overload:pushParamDef(s); end);
        local retStr = retF:GetValue(recIdx);
        if retStr == "" then retStr = RT_VOID end
        local ret = retStr;
        local retIsArray = false;
        if (retStr:sub(-2, -1) == "[]") then
            ret = retStr:sub(1, -3);
            retIsArray = true;
        end
        overload:GenDeclare(retStr);

        local name = nameF:GetValue(recIdx);
        local funObj = lib[name]
        if funObj == nil then
            funObj = self:createFunObj();
            funObj.retRt = ret;
            funObj.retIsArray = retIsArray;
            lib[name] = funObj;
        elseif lib ~= baseLib and baseLib[name] ~= nil then
            ToolLog("基础库中已存在相同的名字[%s]，请检查[接口表]", name)
            return false;
        end
        if funObj.overloads[#overload.params] ~= nil then
            ToolLog("接口[%s]已存在%s参的重载，请检查[接口表]", #overload.params, name)
            return false;
        end
        if ret ~= funObj.retRt or retIsArray ~= funObj.retIsArray then
            ToolLog("接口[%s]%s参的重载与之前的接口返回值不一致，请检查[接口表]", #overload.params, name)
            return false;
        end
        funObj.overloads[#overload.params] = overload;
        funObj.declare2overload[overload.declare] = overload;
    end
    return true;
end

---@param baseLib table<string, FunVar>
function funParser:LoadFormula(baseLib)
    local tb = mgr.name2sheet["公式表"];
    if not tb then
        return false;
    end

    local codeMap = {};
    -- 将公式引入基础库
    for recIdx = 1, tb.recCount do
        local id, name, param, code, base_lib, client, server = tb:GetValue(recIdx, "id", "name", "param", "code", "base_lib", "client", "server");
        if base_lib == true then
            if baseLib[name] ~= nil then
                ToolLog("[公式表]中的公式[%s]和[接口表]中的接口重名，请修改!", name);
                return false;
            end

            if not client and not server then
                ToolLog("[公式表]中的公式[%s]未导出服务端与客户端，请检查并修改!", name);
                return false;
            end

            if code == "" then
                code = "f"..id;
            elseif not code:find("^[a-z][a-z0-9_]*$") then
                ToolLog("[公式表]中的公式[%s]的代码名有误，只能包括小写字母、数字和下划线（必须字母开头）!", name);
                return false;
            end

            if codeMap[code] ~= nil then
                ToolLog("[公式表]中的公式[%s]的代码名重复，请修改!");
                return false;
            end
            codeMap[code] = true;

            local overload = self:createOverload();
            if server then overload.realFunc.erlang = self:createFunDef(false, "tb_formula:"..code); end
            if client then 
                overload.realFunc.lua = self:createFunDef(false,  "TF."..code); 
                overload.realFunc.cs = self:createFunDef(false,  "TF."..code);      ---cs端的公式并未实现
            end
            local paramStrList = {};
            string.gsub(param, "[^,$]+", function()
                overload:pushParamDef(RT_NUM);
                table.insert(paramStrList, RT_NUM);
            end);
            overload:GenDeclare(RT_NUM);
            overload.refTb = tb;
            overload.refId = id;

            local funObj = self:createFunObj();
            funObj.retRt = RT_NUM;
            funObj.overloads[#overload.params] = overload;
            funObj.declare2overload[overload.declare] = overload;
            baseLib[name] = funObj;
        end
    end

    -- 检查公式语法
    for recIdx = 1, tb.recCount do
        local param, body = tb:GetValue(recIdx, "param", "body");
        param = string.gsub(param, "([A-Z][a-zA-Z0-9_]*):([^,$]+)", function(s1) return s1 .. "/num" end);
        local expr = "fun _f_("..param..")num {\n " .. body .. "\n}";
        local rt, errOrFunObj = funMgr:ParseExpr(expr, "基础接口");
        if not rt then
            ToolLog("[公式表]位置[%s]公式函数错误:\n%s", tb:GetCellAddr(recIdx, "body"), errOrFunObj);
            return false;
        end
        self.formulaFun[recIdx] = errOrFunObj;
    end

    return true;
end

--- 通过条件表，增加接口到基础库中
---@param baseLib table<string, FunVar>
function funParser:LoadConditionAPI(baseLib)
    local conTbName = "条件表";
    local tb = mgr.name2sheet[conTbName];
    if not tb then
        ToolLog("[%s]不存在，请联系程序同学！", conTbName);
        return false;
    end
    if (not tb.code2field["tid"] or not tb.code2field["name"] or not tb.code2field["args"] or not tb.code2field["main_body"]) then
        ToolLog("[%s]表中需要 tid,name,args,main_body 列，请联系程序同学！", conTbName);
        return false;
    end

    -- 主体类型
    local tbMainBody = mgr.name2sheet[tb.code2field["main_body"].relationRootName];
    if not tbMainBody then
        ToolLog("[%s]表中 main_body 没有配置关联的表，请联系程序同学！", conTbName);
        return ;
    end
    local MAIN_BODY_ROLE = tbMainBody:GetIdByName("角色");
    local MAIN_BODY_SERVER = tbMainBody:GetIdByName("服务器");
    if not MAIN_BODY_ROLE or not MAIN_BODY_SERVER then
        ToolLog("[%s]表中没有找到【角色】或【服务器】的记录，请联系程序同学！", tbMainBody.name);
        return;
    end

    -- 暂时最多10个
    local RegParams = {"$0","$1", "$2", "$3","$4","$5","$6","$7","$8","$9"};
    local MaxParamCount = #RegParams;
    local ArgTypeMap = {
        ["整型"] = RT_NUM,
        ["整形"] = RT_NUM, -- TODO:这个有点毒
        ["浮点型"] = RT_NUM,-- TODO:这个有点毒
        ["定点数类型"] = RT_FFLOAT,
        ["字符串"] = RT_STRING,
        ["布尔值"] = RT_BOOLEAN,
    };
    local MainBodyTypeName = RT_NUM;    -- 用 num 主为主体参数类型

    -- 替换说明 第1个%d 是条件ID，后面的%s参数信息(例如 $1,$2 这样)
    -- lua里，不论有无主体，参数都不需要带上主体信息，但Erlang需要区分有无主体
    -- lua里，无参的调用和有参不一样，所以这里区分了2种模板
    local LuaNoArg = "GameConditionsMgr.Check({%d})"; -- 无参
    local LuaArg = "GameConditionsMgr.Check({%d, {%s}})"; -- 有参

    local ErlNoMB = "condition_mgt:check_con([{%d,{%s}}], game_time:now_second())"; -- 无主体

    -- 有主体，$0代表主体参数
    local ErlWithMB = "condition_mgt:check_con($0, [{%d,{%s}}], game_time:now_second())"; -- 角色主体
    local ErlWithMBServer = "condition_mgt:check_con(role:get_server_id($0), [{%d,{%s}}], game_time:now_second())"; -- 服务器主体
    local GenFunDef = function(fmt, conId, paramStart, paramCnt)
        return string.format(fmt, conId, table.concat(RegParams, ",", paramStart, paramStart + paramCnt - 1));
    end

    -- 将公式引入基础库
    for recIdx = 1, tb.recCount do
        local tid, name, args, main_body = tb:GetValue(recIdx, "tid", "name", "args", "main_body");
        local funName = "条件" .. name; -- 初始上【条件】前缀
        if baseLib[funName] ~= nil then
            ToolLog("[%s]中的条件[%s]和[接口表]中的接口重名，请修改!", conTbName, name);
            return false;
        end

        if (#args > MaxParamCount) then
            ToolLog("[%s]中的条件[%s]参数超过10个，请联系程序同学处理!", conTbName, name);
            return false;
        end

        -- 条件生成的接口要支持有主体和没主体两种，通过配置去检查该条件是否要主体
        -- 对客户端来说没差，对服务器才有差
        local needMainBody = main_body == MAIN_BODY_ROLE or main_body == MAIN_BODY_SERVER;

        -- 将条件的参数类型转为表格的参数类型: $表名[] 这种直接用，其他靠 ArgTypeMap 进行转换
        local paramDefs = {};
        for argIdx = 1, #args do
            local arg = args[argIdx];
            -- 将条件的参数类型转为表格的参数类型: $表名[] 这种直接用，其他靠 ArgTypeMap 进行转换
            if (arg:sub(1,1) == "$") then
                paramDefs[argIdx] = arg;
            elseif ArgTypeMap[arg] then
                paramDefs[argIdx] = ArgTypeMap[arg];
            else
                ToolLog("[%s]中的条件[%s]参数%d的类型[%s]不被支持，请联系程序同学处理!", conTbName, name, argIdx, arg);
                return false;
            end
        end

        -- 每个接口都会生成无主体的调用重载，如果是接口要求主体，那会再定义一份有主体的重载
        -- 对于客户端，有无主体导出结果一样
        -- 对于纯客户端的函数，服务器使用时直接返回 true
        -- 对于服务端，有主体要求则不允许使用无主体的重载

        -- 无主体的重载
        local overload = self:createOverload(); -- 无主体重载
        overload:pushParamDefs(paramDefs); -- 参数信息
        overload:GenDeclare(RT_BOOLEAN); -- 声明信息
        -- 导出替换的接口
        overload.realFunc.lua = self:createFunDef(true, GenFunDef(#args > 0 and LuaArg or LuaNoArg, tid, 1, #args));
        if needMainBody then
            overload.realFunc.erlang = self:createFunDef(true, "must_use_main_body_condition_func(conditon_id_" .. tid .. ")");
        else
            overload.realFunc.erlang = self:createFunDef(true, GenFunDef(ErlNoMB, tid, 1, #args));
        end
        overload.refTb = tb;
        overload.refId = tid;

        -- 表名检查无主体这一套就够了
        local checkRet, errArgIdx, errTbName = overload:checkTbName();
        if not checkRet then
            ToolLog("[%s]中的条件[%s]参数%d指定的表不存在，请联系程序同学处理!", conTbName, name, errArgIdx, errTbName);
            return false;
        end

        local overloadMB;
        -- 有主体的重载
        if needMainBody then
            overloadMB = self:createOverload(); -- 有主体重载
            overloadMB:pushParamDef(MainBodyTypeName);-- 第一参是主体参数
            overloadMB:pushParamDefs(paramDefs); -- 条件参数信息
            overloadMB:GenDeclare(RT_BOOLEAN); -- 声明信息
            -- 导出替换的接口
            overloadMB.realFunc.lua = self:createFunDef(true, GenFunDef(#args > 0 and LuaArg or LuaNoArg, tid, 2, #args));
            local ErlFormat = ErlWithMB
            if main_body == MAIN_BODY_SERVER then
                -- 需要区分主体对象
                ErlFormat = ErlWithMBServer
            end
            overloadMB.refTb = tb;
            overloadMB.refId = tid;
            overloadMB.realFunc.erlang = self:createFunDef(true, GenFunDef(ErlFormat, tid, 2, #args));
        end

        local funObj = self:createFunObj();
        funObj.retRt = RT_BOOLEAN;
        funObj.overloads[#overload.params] = overload;
        funObj.declare2overload[overload.declare] = overload;
        if overloadMB then
            funObj.overloads[#overloadMB.params] = overloadMB;
            funObj.declare2overload[overloadMB.declare] = overloadMB;
        end
        --ToolLog("%s, %s", funName, overload.declare)
        baseLib[funName] = funObj;
    end

    return true;
end

function funParser:InitParser()
    -- 函数库对象
    self.funcLibMap = {};
    local libTb = mgr.name2sheet["函数库"];

    -- 加载基础库
    local baseLib = {};
    local baseLibRecIdx = libTb:GetRecIdx("基础接口");
    if baseLibRecIdx == 0 then
        ToolLog("函数库表中不存在[基础接口]库，请检查函数库!");
        return false;
    end
    if not self:LoadLib(baseLib, baseLib, libTb:GetValue(baseLibRecIdx, "list")) then
        return false;
    end
    self.funcLibMap[libTb:GetRecName(baseLibRecIdx)] = baseLib;

    -- -- 加载公式库
    -- if not self:LoadFormula(baseLib) then
    --     return false;
    -- end

    -- -- 加载条件库
    -- if not self:LoadConditionAPI(baseLib) then
    --     return false;
    -- end

    -- 加载其他库
    local mt = {__index = baseLib};
    for recIdx = 1, libTb.recCount do
        if recIdx ~= baseLibRecIdx then
            local lib = setmetatable({}, mt);
            if not self:LoadLib(baseLib, lib, libTb:GetValue(recIdx, "list")) then
                return false;
            end
            self.funcLibMap[libTb:GetRecName(recIdx)] = lib;
        end
    end

    --TODO: 加载类型转换表，这里目前写死了三个语言，后续有改要直接改这源码
    local typeTb = mgr.name2sheet["接口类型转换表"];
    local mapLua = {};
    local mapErlang = {};
    local mapJava = {};
    self.typeLanMap = {
        lua = mapLua,
        erlang = mapErlang,
        java = mapJava,
        cs = mapLua,        ---TODO 先直接整一样的，导出后再正则成cs代码
    }
    for recIdx = 1, typeTb.recCount do
        local name, luaType, erlangType, javaType = typeTb:GetValue(recIdx, "name", "lua", "erlang", "java");
        if luaType ~= "" then mapLua[name] = luaType; end
        if erlangType ~= "" then mapErlang[name] = erlangType; end
        if javaType ~= "" then mapJava[name] = javaType; end
    end

    return true;
end

---生成语法树
---@param expr string
---@param lib string
---@param extData any 附加数据
---@return boolean, ParseTree | string @失败返回错误原因，成功返回语法树
function funParser:ParseExpr(expr, lib, extData)
    funParser.currentLib = self.funcLibMap[lib];
    if funParser.currentLib == nil then
        return false, "无效的函数库名:"..lib;
    end
    self:reset();
    expr = expr:gsub("\r\t", " ");	-- 分成字符列表
    charCache:cacheExpr(expr);
    charCache:fsmParseTokens();
    if (errorMgr:isError()) then
        local errStr = errorMgr:makeErrorTable(expr,"无效的符号:["..table.concat(errorMgr.list, ", ").."]");
        self:reset();
        return false, errStr;
    end
    ---@class ParseTree
    local obj = fp.parseGrammar();
    -- ob.out(obj);
    if (errorMgr:isError()) then
        local errStr = errorMgr:makeErrorTable(expr, "语法错误:"..table.concat(errorMgr.list, "\r\n"));
        self:reset();
        return false, errStr;
    end
    obj.__lib = lib;
    ---@type table<string,string>
    obj.Out = {};
    -- ob.out(obj);
    ---附加数据
    ---@type any
    obj.extData = extData;

    self:replaceTableParams();

    ---本次解析过程中，引用了哪些表
    obj.RefList = self.currentRefEnv.refList;
    self.currentRefEnv.refList = nil;

    if (errorMgr:isError()) then
        local errStr = errorMgr:makeErrorTable(expr, "参数值有误:"..table.concat(errorMgr.list, "\r\n"));
        self:reset();
        return false, errStr;
    end


    --print(collectgarbage("count"))
    --ob.out(obj)

    return true,obj;
end

---函数参数中的表格数据替换函数
---@param tbName string @表名
---@param nameOrId string | number @记录的名字
---@return boolean, number @是否存在，记录ID
function funParser:parseTableName2Id(tbName, nameOrId)
    local tb = mgr.name2sheet[tbName];
    if (tb == nil) then
        return false, "[" .. tbName .. "]表不存在";
    end
    if nameOrId == "" or nameOrId == 0 then
        return true, 0;
    end

    local refEnv = self.currentRefEnv;

    local recID;
    if (type(nameOrId) == "number") then -- 表格传的是ID
        local recIdx = tb:GetRecIdx(nameOrId);
        if (recIdx ~= 0) then
            recID = nameOrId;
            -- 增加引用处理
            if REF_MGR ~= nil and refEnv.field ~= nil then
                local fromField = refEnv.field;
                local fromRecIdx = refEnv.recIdx;
                local fromSubIdx = refEnv.subIdx;
                REF_MGR.AddLink(tb, recID, fromField, fromField.sheet:GetRecID(fromRecIdx), fromSubIdx);
            end

        end
    else
        -- 使用内部的引用处理
        recID = tb:GetIdByName(nameOrId, refEnv.field, refEnv.recIdx, refEnv.subIdx);
    end

    if recID == nil then
        if type(nameOrId) == "number" then
            return false, "[" .. tbName .. "]表中不存在ID为[" .. nameOrId .. "]的记录";
        else
            return false, "[" .. tbName .. "]表中不存在名字为[" .. nameOrId .. "]的记录";
        end
    end

    --处理引用关系
    if REF_MGR then
        local refSheetAndId = {sheet = tb, recId = recID}
        if refEnv.refList == nil then
            refEnv.refList = {refSheetAndId};
        else
            table.insert(refEnv.refList, refSheetAndId);
        end
    end

    return true, recID;
end
---------------------------------------------------------------
---对外功能
---@class FunMgr
funMgr = {};

--- 函数库初始化
---@return boolean
function funMgr:Init()
    return funParser:InitParser();
end

--- 保存引用信息必要的数据（字段，行索引）
function funMgr:SaveRefEnv(env)
    funParser.currentRefEnv = nil;
end
--- 保存引用信息必要的数据（字段，行索引）
function funMgr:ClearRefEnv()
    funParser.currentRefEnv = nil;
end

---生成语法树
---@param expr string
---@param lib string
---@param refField Sheet.CField
---@param recIdx number 哪行记录
---@param subIdx number 字段如果是数组，下标是多少（默认为1）
---@param extData any 附加数据，会生成到返回值的 extData上
---@return boolean, ParseTree | string @失败返回错误原因，成功返回语法树
---@overload fun(expr:string, lib:string):boolean, ParseTree | string
function funMgr:ParseExpr(expr, lib, refField, recIdx, subIdx, extData)
    funParser.currentRefEnv.field = refField;
    funParser.currentRefEnv.recIdx = recIdx or 0;
    funParser.currentRefEnv.subIdx = subIdx or 1;
    local executeRet, retOrErr, obj = xpcall(funParser.ParseExpr, debug.traceback, funParser, expr, lib, extData);
    funParser.currentRefEnv.refList = nil;
    funParser.currentRefEnv.field = nil;
    funParser.currentRefEnv.recIdx = 0;
    funParser.currentRefEnv.subIdx = 0;
    if executeRet then
        return retOrErr, obj;
    end
    return executeRet, retOrErr;
end

---@overload fun(obj:ParseTree, language:string):string
---@param obj ParseTree @ParseExpr的结果
---@param language string @语言
---@param strParser fun(str:string):string @字符串常量处理函数
---@return string
function funMgr:GenFunStr(obj, language, strParser)
    funParser.currentLib = funParser.funcLibMap[obj.__lib];
    funParser.strParser = strParser;
    local result = FunGenerator[language](obj);
    funParser.currentLib = nil;
    funParser.strParser = nil;
    return result;
end

---获取函数参数到指定语言类型的转换
---@param type string @类型
---@param language string @语言
---@return string @是否存在，记录ID
function funMgr:GetLanTypeStr(type, language)
    local map = funParser.typeLanMap[language];
    if not map then return type; end
    local ret = map[type];
    if not ret then return type; end
    return ret;
end


---@param idx number @公式表索引
---@param funcName string @要生成的函数名
---@param language string @语言
---@return string | nil @失败返回nil，成功返回函数的文本
function funMgr:GenFormulaFuncStr(idx, funcName, language)
    local obj = funParser.formulaFun[idx];
    if obj == nil then
        return nil;
    end
    return self:GenFunStr(obj, language):gsub("_f_", funcName);
end
