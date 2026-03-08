--- RefL 引用列表
--- 应用其他表的ID列表

---复用的文本拼接
local reuse = LTC.CreateStrBuilder();

CustomType.RefL = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_String,
    ---@param field Sheet.CField
    Start = function (field)
        local refTab = mgr.name2sheet[field.typeName];
        if not refTab then
            return false, "关联的表名不存在:" .. field.typeName;
        end

        field._RefL = {
            refTab = refTab;
        };
        return true;
    end,
    ---@param str string @字符串
    ---@param field Sheet.CField @字符串
    ---@return boolean, string
    Handler = function(str, recIdx, subIdx, field)
        if str == "" then
            return true, "";
        end

        local cfg = field._RefL;
        local refTab = cfg.refTab;

        reuse.Reset();
        --将应用行值进行拆分
        local refRowNameL = str:split(",")
        --展开引用名称
        for i = 1, #refRowNameL do
            local refId = refTab:GetIdByName(refRowNameL[i], field, recIdx, subIdx);
            if refId == nil then
                return false, string.format("引用名字[%s]不存在！", refRowNameL[i]);
            end
            reuse.Push(refId, ",");
        end
        reuse.PopEq(",");
        return true, reuse.Str();
    end,
    TypeStr = {
        C = "number[]",
        E = "number[]",
        J = "long[]",
        JBOXED = "long[]",
        PB = "pb_refl_value",
    },
    Exporter = {
        ---@param str string
        E = function(str)
            if str == "" then
                return "[]";
            end
            return "[" .. str .. "]";
        end,
        ---@param str string
        C = function(str)
            if not Works.ExportPbFlag then
                if str == "" then
                    return "{}";
                end
                return "{" .. str .. "}";
            else
                local ls = {}
                ls.value = {}
                if str == "" then
                    return ls;
                end
                for match in string.gmatch(str, "([^,]+)") do
                    table.insert(ls.value, tonumber(match))
                end
                return ls
            end
        end,
        ---@param str string
        J = function(str)
            if str == "" then
                return;
            end
            return "new long[] {" .. str .. "}";
        end,
    },
    DefaultValue = {
        C = "{}",
    },

};