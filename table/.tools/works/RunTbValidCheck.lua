------------------------------------------------------------------------
--- @author linhj
--- @desc 表格数据检测
------------------------------------------------------------------------

package.path = package.path .. "../../client/Assets/ScriptsLua/Table/Data/?.lua.txt;../../client/Assets/ScriptsLua/Table/Data/IdxCodes/?.lua.txt"

Tb = {}
Tb.___Data = {}

local meta = {
    __index = function(tab, key)
        -- 先赋值一个空表，避免死循环
        local empty = {}
        rawset(tab, key, empty)
        require(key)
        return rawget(tab, key)
    end
}
setmetatable(Tb, meta)

function Works.RunTbValidCheck()
    local success = true

    ToolLog("执行自定义表格数据配置合法性检测...")

    return success
end