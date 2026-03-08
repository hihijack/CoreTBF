--- 将文本的表格引用替换成对应的ID
--- 支持转换的语法
---   格式： 灵宠表:金蝉子
---
--- 使用方法：
---  1. @RefInt
--- 导出产物
---  C:Lua：将引用值导出为表格索引
---@author P35 根据 P33改造

---获取引用的值
---@param refTbName string 引用表明
---@param refValue string 引用内容
---@param fromField Sheet.CField
local function GetRefValue(refTbName, refValue, fromField, fromRecIdx, fromSubIdx)
    ---@type Sheet.CSheet
    local refTab = mgr.name2sheet[refTbName];
    -- 引用表不存在
    if not refTab then
        return false, string.format("引用的表[%s]不存在", refTbName);
    end

    local r = refTab:GetIdByName(refValue, fromField, fromRecIdx, fromSubIdx);
    -- 引用值不存在，返回 nil 后续处理默认值
    return r ~= nil, r;
end

CustomType.RefInt = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_Int,

    ---是否支持LuaField使用此类型
    SupportLuaField = true,

    ---@param field Sheet.CField | LuaField
    Start = function(field)
        field._RefInt = {
            --- 客户端导出时，是否增加 [[ ]] 包装为文本
            luaToStr = field.typeName == "LuaToStr"
        };
        return true;
    end,

    ---@param str string @字符串
    ---@param field Sheet.CField|LuaField @字段信息
    ---@param recIdx number @记录索引
    ---@param subIdx number @子索引
    ---@return boolean, string|number  成功标记以及处理后的值（失败时为错误信息，成功时为数值）
    Handler = function(str, recIdx, subIdx, field)
        if str == '' then
            return true, 0; -- 空字符串默认值设为 0
        end

        local errStr;
        local result = str:gsub("([^:]-):([^:]+)", function(refTbName, refValue)
            local ret, refResult = GetRefValue(refTbName, refValue, field, recIdx, subIdx);
            if not ret then
                errStr = string.format("引用的表[%s]中没有名为[%s]的记录", refTbName, refValue);
                return;
            end
            return refResult;
        end);

        -- 检查是否还有未替换的特殊格式残留（如果有说明格式可能有误）
        if result:find("[:]") and not errStr then
            errStr = "格式不正确，正确格式应为 表名:记录名";
        end

        if errStr then
            return false, errStr;
        end

        -- 尝试转换为数字，转换失败则给默认值 0
        local numResult = tonumber(result);
        if numResult then
            return true, numResult;
        else
            return true, 0;
        end
    end,

    TypeStr = {
        PB = "int32",
    },

    Exporter = {
        ---@param str string @处理后的值（这里实际是数字）
        ---@param field Sheet.CField
        ---@return string
        C = function(str, _, field)
            -- 这里传入的 str 理论上已经是数字字符串，直接返回即可
            return str;
        end
    },
    DefaultValue = {
        C = "0",
    },
};