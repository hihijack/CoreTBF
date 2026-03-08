---文本收集器
---@author shanggjm

---@class StrCollector
local StrCollector = {};
local mt = { __index = StrCollector }

---临时接口，后续开放初始化接口更合适些
function StrCollector:LoadLocFile(path)
    if lfs.GetFileInfo(path, lfs.FileAttr.mode == lfs.FileMode.file) then
        local maxId = 0;
        local f = io.open(path);
        for line in f:lines() do
            local ret, _, id, str = line:find("^(%d+)=(.*)$");
            if ret then
                --local existId = self._str2Id[str];
                --if existId == nil then
                id = tonumber(id);
                if id > maxId then
                    maxId = id;
                end
                self._idList[#self._idList + 1] = id;
                self._str2Id[str] = id;
                self._id2Str[id] = str;
                --end
            end
        end
        f:close();
        table.sort(self._idList);
        self._nextLanId = maxId + 1;
    end
end

function StrCollector:GetId(str)
    return self._str2Id[str:gsub("\n", "\\n")] or -1;
end

function StrCollector:GenId(str)
    str = str:gsub("\n", "\\n");
    local id = self._str2Id[str];
    if id ~= nil then
        -- 已在多语言文本中的内容，直接用ID
        self._idUsedTick[id] = true;
        return id, str;
    end

    id = self._nextLanId;
    self._nextLanId = self._nextLanId + 1;
    self._str2Id[str] = id;
    self._id2Str[id] = str;
    self._idList[#self._idList + 1] = id;
    self._idUsedTick[id] = true;
    return id, str;
end

---SetShellInfo
---@param id HeroGongFaCompTipsFormParam
---@param sheet Sheet.CSheet
function StrCollector:SetShellInfo(str, sheet)
    self._sheetName[str] = sheet.name;
end

---GetShellInfo
---@param id number
---@return string
function StrCollector:GetShellInfo()
    return self._sheetName;
end

---获取多语言的数据
---@overload fun():number[],string[]
---@param ignoreUnused boolean @是否移除未使用的语言条目
---@return number[],string[]
function StrCollector:GetList(ignoreUnused)
    local ids = {};
    local strs = {};
    for _, id in ipairs(self._idList) do
        if ignoreUnused ~= true or self._idUsedTick[id] then
            ids[#ids + 1] = id;
            strs[#strs + 1] = self._id2Str[id];
        end
    end
    return ids, strs;
end

---@return StrCollector
function CreateStrCollector()
    ---@type StrCollector
    local obj = {};
    obj._nextLanId = 1;
    ---@type string[]
    obj._idList = {};
    ---@type table<string, number>
    obj._str2Id = {};
    ---@type table<number, string>
    obj._id2Str = {};
    ---@type table<number, boolean>
    obj._idUsedTick = {};
    ---@type table<number, string>
    obj._sheetName = {}

    return setmetatable(obj, mt)
end
