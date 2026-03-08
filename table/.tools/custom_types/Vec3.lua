--- Vec3坐标类型
--- 使用方法：
---  1. @Vec3
---  2. @Vec3:LuaUseTable
--- 值：
---  文本，表格里原始文本，如果是[x,y,z]会变成{x,y,z}
--- 导出产物
---  C:Lua：使用了 LuaUseTable 则直接导出{x,y,z}作为结果，没有使用的话：空值或{0,0,0}导出 Vector3.zero，非空生成 Vector3(x,y,z)
---  E:Erlang：导出{x,y,z}
---  J:Java：目前是导出 new double[] { x,y,z }，项目可根据需要进行统一
---@author shanggjm

CustomType.Vec3 = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_String,
    ---是否支持LuaField使用此类型
    SupportLuaField = true,
    ---@param field Sheet.CField | LuaField
    Start = function(field)
        field._Vec3 = {
            --- 客户端导出时，是否直接使用原文本而不用 Vector3
            luaUseTable = field.typeName == "LuaUseTable"
        };
        return true;
    end,
    ---@param data string @字符串
    ---@return boolean, string
    Handler = function(data)
        if data == "" then
            return true, "{0,0,0}";
        end
        local ret = data:find("^{(-?%d*%.?%d+),(-?%d*%.?%d+),(-?%d*%.?%d+)}$"); -- 尝试匹配 数值,数值 这个格式
        if ret == nil then
            ret = data:find("^%[(-?%d*%.?%d+),(-?%d*%.?%d+),(-?%d*%.?%d+)%]$"); -- 尝试匹配 数值,数值 这个格式
            if ret == nil then
                -- 格式不对
                return false, "可用格式为： {x,y,z} 兼容 [x,y,z] (都是数字,中间是半角逗号)\n备注:不能有多余的空格";
            end
            data = "{" .. data:sub(2,-2) .. "}";
        end

        return true, data;
    end,
    TypeStr = {
        ---@param field Sheet.CField | LuaField
        C = function (field)
            return field._Vec3.luaUseTable and "number[]" or "Vector3"
        end,
        J = "double[]",
        PB = "pb_vec3",
    },
    DefaultValue = {
        C = "Vector3.zero",
        J = "{0.0,0.0,0.0}"
    },
    Exporter = {
        ---@param str string @字符串
        ---@param field Sheet.CField | LuaField
        ---@return string
        C = function(str, recIdx, field)
            if not Works.ExportPbFlag then
                if field._Vec3.luaUseTable then
                    return str;
                end

                if str == "{0,0,0}" or str == "" then
                    return 'Vector3.zero'
                end
                local tempStr = str:sub(2, -2)
                return 'Vector3('..tempStr..')';
			else
				local posV3 = {}
                string.gsub(str, "^{(-?%d*%.?%d+),(-?%d*%.?%d+),(-?%d*%.?%d+)}$", function(x, y, z)
                    --print("x:"..x.." y:"..y)
                    posV3.x = tonumber(x)
                    posV3.y = tonumber(y)
                    posV3.z = tonumber(z)
                    return str
                end )

                return posV3;
			end
        end,
        ---@param str string @字符串
        ---@return string
        E = function(str)
            return str;
        end,
        J = function(str)
            if str == "" then
                return "new double[] { 0, 0, 0 }"
            end

            local tempStr = str:sub(2, -2)
            return "new double[] { " .. tempStr .. " }"
        end,
    }
};
