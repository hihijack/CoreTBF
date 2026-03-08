--- Cost
--- 配置时，类型使用必须是数组，长度关联物品列 @Cost[物品列]
--- lua 导出 {Tid, Count}, 服务器导出 {Tid, Count}
--- 解析时，Handler 会解析第一格的时候，缓存出该行的tid列表
---@author quehl

CustomType.Cost = {
    SrcValueType = Sheet.EFVT_Int,
    ResultValueType = Sheet.EFVT_LuaData,
    ---@param field Sheet.CField
    Start = function (field)
        ---@type Sheet.CSheet
        local tb = field.sheet;
        if not field.isArray then
            return false, "必须是数组列!!";
        end

        if not field.linkArrayCode then
            return false, "必须关联物品数组!!";
        end

        local tidField = tb.code2field[field.linkArrayCode]
        if tidField.relationRootName ~= "物品表" then
            return false, "必须关联物品数组!!";
        end

        field._Cost = {
            tidField = tidField,
        };

        return true;
    end,
    --- 对每个值调用一次
    ---@param field Sheet.CField
    ---@return boolean, CostValue
    Handler = function(value, recIdx, subIdx, field)
        local cfg = field._Cost;
        ---@class CostValue
        local v = {
            tid = cfg.tidField:GetValue(recIdx, subIdx),
            value = value
        };
        return true, v;
    end,
    TypeStr = {
        C = "number[]",
        E = "{integer(), integer()}",
        PB = "pb_cost"
    },
    Exporter = {
        ---@param cost CostValue
        E = function(cost)
            return "{" .. cost.tid .. "," .. cost.value .. "}";
        end,
        ---@param cost CostValue
        C = function(cost)
            if not Works.ExportPbFlag then
                return "{" .. cost.tid .. "," .. cost.value .. "}";
            else
                local pb_cost_param = {}
                pb_cost_param.cost_id = tonumber(cost.tid)
                pb_cost_param.cost_num = tonumber(cost.value)
                return pb_cost_param
            end
        end
    },
    DefaultValue = {
        C = "{}",
    },
};
