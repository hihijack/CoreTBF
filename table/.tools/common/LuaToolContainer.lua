--- Lua导表用的一些特殊容器实现
LTC = {};

---一个可以用于 concat 的复用列表
---创建：
--- l = LTC.createReuseConcatList();
---使用：
--- l.Reset();
--- l.Push(...);
--- local str = l.Concat();
---优点：
--- 无 GC，适用于导表小步骤函数里临时拼字符串时复用
---@return StrBuilder
function LTC.CreateStrBuilder()
    local REUSE_LIST = {};
    local REUSE_IDX = 0;
    ---@class StrBuilder
    local list = {};
    function list.Reset()
        REUSE_IDX = 0;
        return list;
    end
    function list.Push(...)
        local cnt = select('#', ...);
        for i = 1, cnt do
            REUSE_LIST[REUSE_IDX + i] = select(i, ...);
        end
        REUSE_IDX = REUSE_IDX + cnt;
        return list;
    end
    --- 如果最后一项和提供的值相等，那直接移除
    function list.PopEq(toPop)
        if toPop == REUSE_LIST[REUSE_IDX] then
            REUSE_IDX = REUSE_IDX - 1;
        end
        return list;
    end
    function list.Str()
        return table.concat(REUSE_LIST, nil, 1, REUSE_IDX);
    end
    return list;
end

--- 创建一个缓存列表，可以缓存对象并返回值
---@return CacheIndexList
function LTC.CreateCacheIndexList()
    local CACHE_MAP = {};
    local CACHE_LIST = {};
    local CACHE_IDX = 0;

    ---@class CacheIndexList
    local list = {};
    --- 加一个对象并返回索引（相同的对象会得到同一个索引）
    function list.Add(data)
        if not CACHE_MAP then
            error("CacheIndexList is Archive!")
        end
        local idx = CACHE_MAP[data];
        if idx == nil then
            CACHE_IDX = CACHE_IDX + 1;
            idx = CACHE_IDX;
            CACHE_MAP[data] = idx;
            CACHE_LIST[idx] = data;
        end
        return idx;
    end
    --- 获取长度
    function list.Size()
        return CACHE_IDX; -- 当前索引就是总长度
    end
    --- 获取个数
    function list.Get(idx)
        return CACHE_LIST[idx];
    end
    --- 对数据结构归档，归档后不能修改只能查询，同时释放MAP内存
    function list.Archive()
        CACHE_MAP = nil;
    end
    --- 获取迭代器，如:
    --- for i,v in list.ipair() do ... end
    ---@generic V
    ---@return fun(tbl:table):(number,V)
    function list.ipair()
        return ipairs(CACHE_LIST);
    end
    return list;
end

---检查集
--- 存入一个指令名字的对象，如果名字已存在，会返回老对象
---@return CheckSet
function LTC.CreateCheckSet()
    local CHECK_MAP = {};

    ---@class CheckSet
    local set = {};

    ---添加值
    ---成功返回 nil，如果该名字已有值则返回老的值
    ---@generic V
    ---@param name string
    ---@param value V
    ---@return V | nil 返回 nil 表示是新值，否则表示该名字已有对象
    function set.Add(name, value)
        if CHECK_MAP[name] ~= nil then
            return CHECK_MAP[name];
        end
        CHECK_MAP[name] = value;
        return;
    end

    ---清空数据
    function set.Clear()
        CHECK_MAP = {};
    end

    return set;
end