--- CodeName
--- 客户端导出后，会导到表格里，key对应Value
--- 服务器待处理
---@author shanggjm

--- 老的表格路径，用来生成老表的名字关联
CustomType.CodeName = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_String,
    ---@param field Sheet.CField
    Start = function (field)
        ---@type Sheet.CSheet
        local tb = field.sheet;
        if tb.codeNameField ~= nil then
            return false, string.format("该表中已存在另一个CodeName列[%s]", tb.codeNameField.name);
        end
        if field.isArray then
            return false, "CodeName列不能是数组!"
        end
        ---代码列名,有CodeName列的表才有
        ---@type Sheet.CField
        tb.codeNameField = field;

        ---程序代码关联ID
        field._CodeName = {
            ---代码到ID
            ---@type table<string, number>
            code2id = {},
            ---代码到行索引
            ---@type table<string, number>
            code2recIdx = {},
            ---本列所有的代码及关联的ID
            ---@type {code:string, id:number, recIdx:number, name:string}[]
            list = {}
        };

        ---该列是否代码列
        field.isCodeName = true;
        return true;
    end,
    ---@param str string
    ---@param recIdx number
    ---@param field Sheet.CField
    ---@return boolean, string
    Handler = function(str, recIdx, _, field)
        if str == "" then
            return true, str;
        end

        if not str:find("^[A-Za-z_][A-Za-z0-9_]*$") then
            return false, "代码名格式有误，必须是非数字开头的变量名！";
        end

        local cfg = field._CodeName;
        if cfg.code2id[str] ~= nil then
            return false, "该代码名已存在";
        end

        ---@type Sheet.CSheet
        local tb = field.sheet;
        local recID = tb:GetRecID(recIdx);
        local recName = tb:GetRecName(recIdx);

        cfg.code2id[str] = recID;
        cfg.code2recIdx[str] = recIdx;
        if field.typeName == "bit" then
            cfg.list[#cfg.list + 1] = {code = str, recIdx = recIdx, id = tonumber(bit.lshift(1ULL, recID)), name = recName};
        else
            cfg.list[#cfg.list + 1] = {code = str, recIdx = recIdx, id = recID, name = recName};
        end
        return true, str;
    end
};
