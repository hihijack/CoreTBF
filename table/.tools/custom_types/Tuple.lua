--- Tuple
--- 配置时，类型使用 @Tuple:列代码1,列代码2
--- lua 导出 Table， 服务器导出 Tuple
---@author hzh

---复用的文本拼接
local reuse = LTC.CreateStrBuilder();
local fOut = Sheet.COutFile.Out;
local GROUP_NAME_J = "J";

CustomType.Tuple = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_String,
    ---@param field Sheet.CField
    Start = function (field)
        if field._Tuple ~= nil then
            return true;
        end
        local codes = {};
        field.typeName:gsub("([^,]+)", function(str)
            codes[#codes+1] = str;
        end);
        if #codes == 0 then
            return false, "需要指定列的代码，格式为：@Tuple:key1,key2,key3";
        end
        local fields = {};
        for i = 1, #codes do
            local f = field.sheet.code2field[codes[i]];
            if f == nil then
                return false, "指定了无效的列代码["..codes[i].."]";
            end
            fields[i] = f;
            -- 增加导出引用关联
            field:AddExportRef(f);
        end
        field._Tuple = {
            ---@type Sheet.CField[]
            fields = fields,
            codes = codes,
        };
        return true;
    end,
    Handler = function(str)
        return true, str;
    end,
    TypeStr = {
        C = function (field)
            ---@type Sheet.CField[]
            local fields = field._Tuple.fields;
            local str = {};
            for i = 1, #fields do
                local f = fields[i];
                str[#str + 1] = f.code .. ":" .. f:GetTypeStr("C") .. (f.isArray and "[]" or "");
            end
            return "{" .. table.concat(str, ",") .. "}";
        end,
        J = function(field)
            return "F" .. field.code:upperFirst();
        end
    },
    DefaultValue = {
        C = "{}",
        J = "null"
    },
    Exporter = {
        ---@param _ string
        ---@param recIdx number
        ---@param field Sheet.CField
        E = function (_, recIdx, field)
            local funL = field._Tuple.parseE;
            if funL == nil then
                funL = {};
                local fields = field._Tuple.fields;
                for i = 1, #fields do
                    funL[i] = fields[i]:GetValueParseFun("E");
                end
                field._Tuple.parseE = funL;
            end
            local cnt = #funL;
            if cnt == 0 then return "{}" end;

            reuse.Reset().Push("{", funL[1](recIdx, true));
            for i = 2, cnt do
                reuse.Push(",", funL[i](recIdx, true));
            end
            reuse.Push("}");
            return reuse.Str();
        end,
        ---@param _ string
        ---@param recIdx number
        ---@param field Sheet.CField
        C = function (_, recIdx, field)
            if not Works.ExportPbFlag then
                ---导出给lua，是字符串
                local funL = field._Tuple.parseC;
                if funL == nil then
                    funL = {};
                    local fields = field._Tuple.fields;
                    for i = 1, #fields do
                        funL[i] = fields[i]:GetValueParseFun("C");
                    end
                    field._Tuple.parseC = funL;
                end
                local cnt = #funL;
                if cnt == 0 then return "{}" end;

                reuse.Reset().Push("{", funL[1](recIdx, true));
                for i = 2, cnt do
                    reuse.Push(", ", funL[i](recIdx, true));
                end
                reuse.Push("}");
                return reuse.Str();
            else
                ---导出给cs
                print("Tuple导出到cs还未实现！")
            end
        end,
        ---@param _ string
        ---@param recIdx number
        ---@param field Sheet.CField
        J = function (_, recIdx, field)
            local cfg = field._Tuple;
            if not cfg.ClassName then
                local GroupCode = field.sheet:GetGroupCode("J");
                cfg.ClassName = GroupCode:upperFirst() .. "Table.F"..field.code:upperFirst();
            end
            local funL = cfg.parseJ;
            local devValues= cfg.defValuesJ;
            if funL == nil then
                funL = {};
                devValues = {};
                local fields = cfg.fields;
                for i = 1, #fields do
                    local field = fields[i];
                    funL[i] = field:GetValueParseFun("J");
                    if field.isArray then
                        devValues[i] = "new " .. field:GetTypeStr("J") .. "[] {  }";
                    else
                        devValues[i] = field:GetDefaultValue("J");
                    end
                end
                cfg.parseJ = funL;
                cfg.defValuesJ = devValues;
            end
            local cnt = #funL;
            if cnt == 0 then return cfg.ClassName .. "._Def" end;

            reuse.Reset().Push(cfg.ClassName, ".builder()");
            local realCnt = 0;
            for i = 1, cnt do
                local v = funL[i](recIdx, true);
                if (v ~= devValues[i]) then
                    reuse.Push(".", cfg.fields[i].code, "(", v, ")");
                    realCnt = realCnt + 1;
                end
            end
            reuse.Push(".build()");
            if realCnt == 0 then
                return cfg.ClassName .. "._Def";
            end
            return reuse.Str();
        end,
    },

    Action = {
        ---生成并写出JAVA类定义
        ---@param field Sheet.CField
        ---@param file Sheet.COutFile
        OutJavaClass = function(field, file)
            local cfg = field._Tuple;
            -- 生成结构
            fOut(file, "\t// Tuple<", cfg.codes, "," ,">\r\n",
                    "\t@Builder\r\n",
                    "\tpublic static class F", field.code:upperFirst(), "{\r\n",
                    "\t\tpublic static final F", field.code:upperFirst(), " _Def = F", field.code:upperFirst(), ".builder().build();\r\n");

            for _, vField in ipairs(cfg.fields) do
                if vField.isArray then
                    fOut(file, "\t\t@Builder.Default\r\n",
                            "\t\tpublic ", vField:GetTypeStr(GROUP_NAME_J), "[] ", vField.code, " = {}; // ", vField.name, "\r\n");
                else
                    fOut(file, "\t\t@Builder.Default\r\n",
                            "\t\tpublic ", vField:GetTypeStr(GROUP_NAME_J), " ", vField.code, " = ", vField:GetDefaultValue(GROUP_NAME_J),"; // ", vField.name, "\r\n");
                end
            end
            fOut(file, "\t}\r\n");
        end
    }
};
