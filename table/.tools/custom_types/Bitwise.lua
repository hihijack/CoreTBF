---
--- Created by hzh.
--- DateTime: 2020/9/4 13:47
---
--- 引用其他表的tid按位与起来
---  定义格式  @Bitwise:表名

CustomType.Bitwise = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_Int,
    ---是否支持LuaField使用此类型
    SupportLuaField = true;
    ---@param field Sheet.CField | LuaField
    Start = function (field)
        local refTb = mgr.name2sheet[field.typeName];
        if not refTb then
            return false, "关联的表名不存在"
        end

        field._BitMap = { refTb = refTb };
        return true;
    end,
    ---@param field Sheet.CField | LuaField
    Handler = function(str,recIdx,subIdx,field)
        if str == "" then
            return true, 0;
        end
        local strs = str:split(",");
        local cnt = #strs;
        local v = 0;
        local refTb = field._BitMap.refTb;
        for i = 1, cnt do
            local name = strs[i];
            local id = refTb:GetIdByName(name, field, recIdx, subIdx);
            if id == nil then
                return false, string.format("无效的值[%s]", name);
            end
            v = bit.bor(v, bit.lshift(1ULL, id));
        end
        return true, tonumber(v);
    end,
    TypeStr = {
        C = "number",
        E = "number",
        J = "long"
    },
    DefaultValue = {
        C = "0",
        E = "0",
        J = "0L"
    },
    Exporter = {
        J = function(v)
            return v.."L";
        end
    }
};