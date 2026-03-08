--- Color 颜色配置r,g,b,a(表里要求要用 r,g,b,a 四个临时列)
---@author hucy

CustomType.Color = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_String,
    ---@param field Sheet.CField
    Start = function (field)
        ---@type Sheet.CSheet
        local tb = field.sheet;
        if tb.code2field.r == nil or
            tb.code2field.g == nil  or
            tb.code2field.b == nil  or
            tb.code2field.a == nil then
            return false, "请确保表里有 r,g,b,a 四个列名"
        end
        return true;
    end,
    Handler = function(str)
        return true, str;
    end,
    TypeStr = {
        C = "{r:number, g:number, b:number, a:number}",
        PB = "pb_color",
    },
    Exporter = {
        ---@param _ string
        ---@param recIdx number
        ---@param field Sheet.CField
        C = function (_, recIdx, field)
            if not Works.ExportPbFlag then
                local r,g,b,a = field.sheet:GetValue(recIdx, "r", "g", "b", "a");
                -- 转换为小数，并保留5位有效数字
                r = math.ceil(r / 255 * 100000) / 100000;
                g = math.ceil(g / 255 * 100000) / 100000;
                b = math.ceil(b / 255 * 100000) / 100000;
                a = math.ceil(a / 255 * 100000) / 100000;
                return "UE.Color("..r..", "..g..", "..b..", "..a..")";
            else
                local r,g,b,a = field.sheet:GetValue(recIdx, "r", "g", "b", "a");
                -- 转换为小数，并保留5位有效数字
                r = math.ceil(r / 255 * 100000) / 100000;
                g = math.ceil(g / 255 * 100000) / 100000;
                b = math.ceil(b / 255 * 100000) / 100000;
                a = math.ceil(a / 255 * 100000) / 100000;
                return {r=r,g=g,b=b,a=a}--"UE.Color("..r..", "..g..", "..b..", "..a..")";
            end
            
        end,
    },
    DefaultValue = {
        C = 'UE.Color(0,0,0,0)',
    },
};