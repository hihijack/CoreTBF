---
--- Created by hzh.
--- DateTime: 2022/4/2 17:59
---
--- RepeatKVMap Key可以重复的List
--- 配置时，类型使用 @TupleList:列代码1,列代码2,列代码3,...
--- lua 导出 嵌套Table， 服务器导出 TupleList

---复用的文本拼接
local reuse = LTC.CreateStrBuilder();
local fOut = Sheet.COutFile.Out;
local GROUP_NAME_J = "J";

CustomType.TupleList = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_String,
    ---@param field Sheet.CField
    Start = function (field)
        local codes = field.typeName:split(",");
        if #codes == 0 then
            return false, "TupleList必须关联其他列，用法 @TupleList:code1,code2,...";
        end
        if field.isArray then
            return false, "TupleList列不能是数组";
        end
        local fields = {}
        ---@type Sheet.CSheet
        local tb = field.sheet;
        for i, code in ipairs(codes) do
            local f = tb.code2field[code];
            if not f then
                return false, string.format("关联的列[%s]不存在", code);
            end
            if not f.isArray then
                return false, string.format("关联的列[%s]必须是数组", code);
            end
            fields[i] = f
            -- 增加导出引用关联
            field:AddExportRef(f);
        end

        field._TupleList ={
            ---@type Sheet.CField[]
            fields = fields,
            ---@type string[]
            codes = codes,
        };
        return true;
    end,
    ---@param str string
    ---@return boolean, string
    Handler = function(str)
        return true, str;
    end,
    TypeStr = {
        C = "any[]";
        ---@param field Sheet.CField
        J = function(field)
            return "F" .. field.code:upperFirst() .. "[]";
        end,
        PB = function(field)
            local tbName = field.sheet:GetGroupCode("C")
            local protoName = Works.CamelFormat(tbName)
            local tuplePbName = protoName..field.code:upperFirst().."Tuple"
            local tupleDefine = string.format("repeated %s", tuplePbName)
            return tupleDefine
        end,
        ---类似TupleList这种自定义字段，还需要导出一个特殊的子PB类型定义
        PBSubTypeDefine = function(field)
            ---Tuple直接生成一个对应的message类
            local fields = field._TupleList.fields
            local tbName = field.sheet:GetGroupCode("C")
            local protoName = Works.CamelFormat(tbName)
            local tuplePbName = protoName..field.code:upperFirst().."Tuple"
            local tuplePbDefine = {}
            table.insert(tuplePbDefine, "\n//【"..field.sheet.name.."】的["..field.name.."]字段的TupleList对应PB定义\nmessage "..tuplePbName.."\n{\n")
            for i, f in ipairs(fields) do
                if f.CustomTypeName ~= nil and f.CustomTypeName == "Fun" then
                    ---函数的导出
                    table.insert(tuplePbDefine, "\tint "..f.code.." = "..i..";\n")
                else
                    local pbType = f:GetTypeStr("PB")
                    table.insert(tuplePbDefine, "\t"..pbType.." "..f.code.." = "..i..";\n")
                end
            end
            table.insert(tuplePbDefine, "}\n")
            local tuplePbDefineStr = table.concat(tuplePbDefine, "")
            return tuplePbDefineStr
        end,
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
            local cfg = field._TupleList;
            local fieldCnt = #cfg.fields;
            local values = {};
            for i, f in ipairs(cfg.fields) do
                values[i] = f:GetParsedValue(recIdx, "E");
            end

            reuse.Reset().Push("[");
            for i, firstV in ipairs(values[1]) do
                reuse.Push("{", firstV);
                for fieldIdx = 2, fieldCnt do
                    local v = values[fieldIdx][i];
                    if v == "" or v == nil then
                        v = "undefined"
                    end
                    reuse.Push(", ", v);
                end
                reuse.Push("}", ", ");
            end
            reuse.PopEq(", ").Push("]");
            return reuse.Str();
        end,
        ---@param _ string
        ---@param recIdx number
        ---@param field Sheet.CField
        C = function (_, recIdx, field)

            if not Works.ExportPbFlag then
                local cfg = field._TupleList;
                local vL = cfg.fields
                local ElementLen = #vL -- 元素长度

                local strList = {}
                if ElementLen > 0 then
                    local len = #(vL[1]:GetParsedValue(recIdx, "C"))
                    for i = 1, len do
                        local tupleStr = {}
                        local lastNotNil = 0;
                        for j = 1, ElementLen do
                            tupleStr[j] = vL[j]:GetParsedValue(recIdx, "C")[i]
                            if (tupleStr[j] ~= nil and tupleStr[j] ~= "nil") then lastNotNil = j end;
                        end
                        -- 客户端的 lua table,最后面的 nil 没有意义
                        -- {1,2,nil,nil} 导出为 {1,2} 即可
                        if lastNotNil == 0 then
                            strList[i] = "{}";
                        else
                            strList[i] = "{" .. table.concat(tupleStr, ",", 1, lastNotNil) .. "}"
                        end
                    end
                end
                return "{" .. table.concat(strList, ",") .. "}";
            else
                --------------------------------
                ---导出成cs版本的TupleList
                --------------------------------
                local cfg = field._TupleList;
                local vL = cfg.fields
                local ElementLen = #vL -- 元素长度

                local tupleList = {}
                if ElementLen > 0 then
                    --假设配置 TupleList:val1, val2, val3...
                    --其中val1, val2, val3...均是{V}数组配置
                    --最终会生成为:
                    -- {{val1[0], val1[0], val1[0],...},
                    --  {val1[1], val1[1], val1[1],...},
                    --  {val1[2], val1[2], val1[2],...},}
                    --val1 字段的数组长度
                    local len = #(vL[1]:GetParsedValue(recIdx, "C"))
                    for i = 1, len do
                        local tupleOne = {}
                        local lastNotNil = 0
                        --val1, val2, val3, val4...总共几个val
                        for j = 1, ElementLen do
                            local valInList = vL[j]
                            local key = valInList.code
                            local val = valInList:GetParsedValue(recIdx, "C", true)[i]
                            if val ~= nil then
                                tupleOne[key] = val
                                lastNotNil = j
                            end
                        end
                        -- 客户端的 lua table,最后面的 nil 没有意义
                        -- {1,2,nil,nil} 导出为 {1,2} 即可
                        if lastNotNil ~= 0 then
                            tupleList[i] = tupleOne
                        end
                    end
                end
                return tupleList
            end
        end,

        ---@param _ string
        ---@param recIdx number
        ---@param field Sheet.CField
        J = function (_, recIdx, field)
            local cfg = field._TupleList;
            if not cfg.ClassName then
                local GroupCode = field.sheet:GetGroupCode("J");
                cfg.ClassName = GroupCode:upperFirst() .. "Table.F"..field.code:upperFirst();
            end
            local vFields = cfg.fields
            local vFieldCnt = #vFields -- 元素长度

            if vFieldCnt == 0 then
                return;
            end
            local values = {}
            for i = 1, vFieldCnt do
                values[i] = vFields[i]:GetParsedValue(recIdx, "J");
            end
            local len = #(values[1]);
            if len == 0 then
                return "";
            end

            reuse.Reset().Push("new ", cfg.ClassName, "[]{ ");
            for vi = 1, len do
                reuse.Push(cfg.ClassName, ".builder()");
                for fi = 1, vFieldCnt do
                    if (values[fi][vi] ~= nil) then
                        reuse.Push(".", vFields[fi].code, "(", values[fi][vi], ")");
                    end
                end
                reuse.Push(".build()", ",")
            end
            reuse.PopEq(",").Push(" }")
            return reuse.Str();
        end,
    },

    Action = {
        ---生成并写出JAVA类定义
        ---@param field Sheet.CField
        ---@param file Sheet.COutFile
        OutJavaClass = function(field, file)
            local cfg = field._TupleList;
            local valueFields = cfg.fields;
            local valueFieldCodes = cfg.codes;
            -- 生成结构
            fOut(file, "\t// TupleList<", valueFieldCodes, "," ,">\r\n",
                "\t@Builder\r\n",
                "\tpublic static class F", field.code:upperFirst(), "{\r\n"
            );
            for _, vField in ipairs(valueFields) do
                fOut(file, "\t\tpublic ", vField:GetTypeStr(GROUP_NAME_J), " ", vField.code, "; // ", vField.name, "\r\n");
            end
            fOut(file, "\t}\r\n");
        end
    }
};
