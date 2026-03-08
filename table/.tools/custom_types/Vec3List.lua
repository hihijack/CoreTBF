--- Vec3List

CustomType.Vec3List = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_LuaData,
    ---@param data string @字符串
    ---@return boolean, string[]
    Handler = function(data)
        if data == "" then
            return true, nil;
        end
        local vecs = {};
        local ret = data:gsub("%{((-?%d*%.?%d+),(-?%d*%.?%d+),(-?%d*%.?%d+))%},?", function (xyz)
            table.insert(vecs, xyz)
			return "";
        end);
        if ret ~= "" then
            -- 格式不对
            return false, "可用格式为： {x,y,z},{x,y,z},...  (都是数字,中间是半角逗号)\n备注:不能有多余的空格";
        end

        return true, vecs;
    end,
    TypeStr = {
        C = "Vector3[]",
        PB = "repeated pb_vec3"
    },
    Exporter = {
        ---@param vecs string[] @字符串
        ---@return string
        C = function(vecs)
            if not Works.ExportPbFlag then
                if vecs == nil then return "{}" end
                local strs = {};
                for _, s in ipairs(vecs) do
                    if s == "0,0,0" then
                        strs[#strs+1] = 'Vector3.zero'
                    else
                        strs[#strs+1] = 'Vector3('..s..')';
                    end
                end
                return "{" .. table.concat(strs, ", ").."}"
            else
                if vecs == nil then return {} end
                local pb_vec3_list = {}
                for _, s in ipairs(vecs) do
                    local posV3 = {}
                    string.gsub(str, "^{(-?%d*%.?%d+),(-?%d*%.?%d+),(-?%d*%.?%d+)}$", function(x, y, z)
                        --print("x:"..x.." y:"..y)
                        posV3.x = tonumber(x)
                        posV3.y = tonumber(y)
                        posV3.z = tonumber(z)
                        return str
                    end)
                    pb_vec3_list[#pb_vec3_list+1] = posV3
                end
                return pb_vec3_list
            end
        end,
        ---@param vecs string[] @字符串
        ---@return string
        E = function(vecs)
            if vecs == nil then return "" end
            return "{" .. table.concat(vecs, ", ").."}"
        end,
    },
    DefaultValue = {
        C = "{}",
    },
};
