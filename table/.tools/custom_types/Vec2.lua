--- Vec2

CustomType.Vec2 = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_String,
    ---是否支持LuaField使用此类型
    SupportLuaField = true,
    ---@param data string @字符串
    ---@return boolean, string
    Handler = function(data)
        if data == "" then
            return true, "{0,0}";
        end
        local ret = data:find("^{(-?%d*%.?%d+),(-?%d*%.?%d+)}$"); -- 尝试匹配 数值,数值 这个格式
        if ret == nil then -- 格式不对
            return false, "可用格式为： {x,y}  (都是数字,中间是半角逗号)\n备注:不能有多余的空格";
        end

        return true, data;
    end,
    TypeStr = {
        C = "number[]",
        PB = "pb_vec2",
    },
    Exporter = {
        ---@param str string @字符串
        ---@return string
        C = function(str)
            if not Works.ExportPbFlag then
                local tempStr = str:sub(2, -2)
                return 'UE.Vector2('..tempStr..')';
			else
				--print("vec2:"..str)

                local posV2 = {}
                string.gsub(str, "^{(-?%d*%.?%d+),(-?%d*%.?%d+)}$", function(x, y)
                    --print("x:"..x.." y:"..y)
                    posV2.x = tonumber(x)
                    posV2.y = tonumber(y)
                    return str
                end )
    
                return posV2;
			end
        end,
        ---@param str string @字符串
        ---@return string
        E = function(str)
            return str;
        end,
    },
    DefaultValue = {
        C = "UE.Vector2(0,0)",
    },
};
