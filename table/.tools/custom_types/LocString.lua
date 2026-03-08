--- LocString 多语言文本支持
--- 使用这个类型的列，内容将被收集到多语言文本中
--- 用法：
--- 1. @LocString 导出为： 文本ID --[[原始文本]]
--- 2。 @LocString:UseString 导出为： Localize.Text(文本ID)  --[[原始文本]]
--- 推荐1用法，使用文本ID进行处理
---@author shanggjm

---多语言收集器
LocStringCollector = CreateStrCollector();

CustomType.LocString = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_String,
    Init = function()
        LocStringCollector:LoadLocFile(PATH.LOC_STRING);
        return true;
    end,
    TypeStr = {
        C = function(field)
            return field.typeName == "UseString" and "string" or "LocId";
        end,
        PB = function(field) return field.typeName == "UseString" and "string" or "int32"  end,    -- "string",
    },
    ---@param field Sheet.CField
    Start = function (field)
        field._LocString = {useString = field.typeName == "UseString"};
        return true;
    end,
    ---@param data string @字符串
    ---@return boolean, string
    Handler = function(data)
        return true, data;
    end,
    Exporter = {
        ---@param str string @字符串
        ---@param recIdx number
        ---@param field Sheet.CField
        ---@return string
        C = function(str, recIdx, field)
            if not Works.ExportPbFlag then
                if CustomType.LocString.disabled then
                    return '"'..str..'"';
                end
                if str == '' then
                    return '""';
                end
                if not field._LocString.useString then
                    local id, showStr = LocStringCollector:GenId(str);
                    LocStringCollector:SetShellInfo(str, field.sheet);
                    --return id .. '--[[' .. showStr .. ']]';
                    return id;
                end
                local id, showStr = LocStringCollector:GenId(str);
                LocStringCollector:SetShellInfo(str, field.sheet);

                --return 'Localize.Text(' .. id .. ')--[[' .. showStr .. ']]';
                return 'Localize.Text(' .. id .. ')';
			else
				if CustomType.LocString.disabled then
                    return '"'..str..'"';
                end
                if str == '' then
                    if not field._LocString.useString then
                        return 0-- 表示没有文本
                    end
                    return '""';
                end
                if not field._LocString.useString then
                    local id, showStr = LocStringCollector:GenId(str);
                    LocStringCollector:SetShellInfo(str, field.sheet);
                    --return id .. '--[[' .. showStr .. ']]'; -- 旧的因为需要一个显示值
                    return id --tostring(id)
                end
                local id, showStr = LocStringCollector:GenId(str);
                LocStringCollector:SetShellInfo(str, field.sheet);
                --return 'Localize.Text(' .. id .. ')--[[' .. showStr .. ']]'; -- 旧的给lua用的，运行时计算
                -- C#直接字符串写入
                return showStr
			end

            
        end,
        ---@param str string @字符串
        ---@param recIdx number
        ---@param field Sheet.CField
        ---@return string 翻译表中的导出内容
        TR = function(str, recIdx, field)
            if str == '' then
                return '""';
            end
            if not field._LocString.useString then
                local id = LocStringCollector:GenId(str);
                LocStringCollector:SetShellInfo(str, field.sheet);
                return tostring(id);
            end
            local id = LocStringCollector:GenId(str);
            LocStringCollector:SetShellInfo(str, field.sheet);
            return 'Localize.Text('..id..')';
        end,
    },
    DefaultValue = {
        C = '""',
    },
};

CustomType.LocString.disabled = false;
function CustomType.LocString.Disable()
    CustomType.LocString.disabled = true;
end
function CustomType.LocString.Enable()
    CustomType.LocString.disabled = false;
end