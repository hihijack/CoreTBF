--- Ext列是对 _Ext 表的实际使用列，它需要关联一个 key列和一个value列
---  使用本类型的表，需要有同名的 _Ext 表，允许有一条关联列
---  key列和value列，要求是 @string 的数组
--- 使用方法：
---  1. @Ext:key,value
--- 值：
---  指定行使用的LuaField[]
---@author shanggjm

local fmt = string.format;
local str_find = string.find;
local tb_insert = table.insert;
local EMPTY_LIST = {};

---检查两个列的定义是否一致(描述表最多可能有一列和原表里一样）
---@param f1 Sheet.CField
---@param f2 Sheet.CField
local function checkFieldSame(f1, f2)
    if f1.name ~= f2.name then return false, "列名不一致" end
    if f1.type ~= f2.type then return false, "类型不一致" end
    if f1.enums then
        if f2.enums == nil or #f1.enums ~= #f2.enums then return false, "枚举定义不一致" end;
        for i, e1 in ipairs(f1.enums) do
            local e2 = f2.enums[i];
            if e1.name ~= e2.name or e1.code ~= e2.code or e1.value ~= e2.value then
                return false, "枚举定义不一致"
            end
        end
    end
    if f1.relationName ~= f2.relationName then return false, "关联的表名不一致！" end
    if f1.customTypeName ~= f2.customTypeName then return false, "自定义类型不一致！" end
    return true;
end

---初始化FightEffectKey表配置
---先收集所有的Key
---最后2列为指定key,value的值,其他为辅助的Key
---@param sheet Sheet.CSheet
---@return boolean,LuaFieldGroup[]|string, Sheet.CField, table<any, LuaFieldGroup>
function Works.LoadExt(sheet) -- 只能由 Desc 自定义类型调用
    local tbSrc = sheet;
    ---@type Sheet.CSheet
    local tbExt = mgr.name2sheet[tbSrc.name.."_Ext"];
    if not tbExt then
        return false, fmt("未找到表[%s]的描述表[%s_Ext]", tbSrc.name, tbSrc.name);
    end
    if tbExt.recCount == 0 then
        return false, fmt("描述表[%s_Ext]中没有记录，请补充！", tbSrc.name);
    end
    ---@type Sheet.CField
    local extRelField; -- 描述表中和源表进行值关联的列
    ---@type Sheet.CField
    local srcRelField; -- 源表中的同名列（如果有关联列才有值）

    local nameField = tbExt.code2field["_name"];
    local codeField = tbExt.code2field["_code"];
    local typeField = tbExt.code2field["_type"];
    local groupField = tbExt.code2field["_group"];
    local mustFillField = tbExt.code2field["_must_fill"];
    if tbExt.fields[2] ~= nameField then -- Ext表的第二列，要么Name列，要么关联列
        extRelField = tbExt.fields[2];
        srcRelField = tbSrc.code2field[tbExt.fields[2].code];
    end

    ---@type table<LuaField, {recIdx:number, name:string, code:string, type:string, group:string}>
    local field2firstInfo = {}; -- 查相同字段要有相同定义用的
    ---@type table<number, LuaFieldGroup>   ---可用这个relV2Group生成pb结构 by linh
    local relV2Group;
    ---全部额外列
    ---@type LuaField[]
    local fields = {};
    ---代码到额外列
    ---@type table<string,LuaField>
    local code2field = {};
    ---名字到额外列
    ---@type table<string,LuaField>
    local name2field = {};
    ---@type LuaFieldGroup
    local singleGroup;

    ---如果有关联列，则需要按关联列每个值建字段组
    if extRelField then
        if extRelField.customTypeName then
            local valueType = CustomType[extRelField.customTypeName].ResultValueType;
            if valueType ~= Sheet.EFVT_String or valueType ~= Sheet.EFVT_Bool or valueType ~= Sheet.EFVT_Int or valueType ~= Sheet.EFVT_Float then
                return false, fmt("Ext表[%s_Ext]中的关联列[%s]使用了自定义数据类型，并且该类型的值不是基础类型，请联系程序同学处理!", tbSrc.name, extRelField.code)
            end
        end
        if extRelField.isArray then
            return false, fmt("Ext表[%s_Ext]中的关联列[%s]不能为数组，请联系程序同学处理!", tbSrc.name, extRelField.code)
        end
        if not srcRelField then
            return false, fmt("Ext表[%s_Ext]中的关联列[%s]在源表[%s]中不存在!", tbSrc.name, extRelField.code, tbSrc.name)
        end
        if srcRelField.isArray then
            return false, fmt("Ext表[%s_Ext]中在原表中的的关联列[%s]不能为数组，请联系程序同学处理!", tbSrc.name, extRelField.code)
        end
        local same, reason = checkFieldSame(extRelField, srcRelField);
        if not same  then
            return false, fmt("Ext表[%s_Ext]中的关联列[%s]和原表中定义不一样：%s", tbSrc.name, extRelField.code, reason)
        end
        relV2Group = {};
    else
        ---没有关联列，默认创建一个 LuaDesc加列表里
        singleGroup = CreateLuaFieldGroup();
    end

    for recIdx = 1, tbExt.recCount do
        local code = codeField:GetValue(recIdx);
        if str_find(code, "^[a-zA-Z][a-zA-Z0-9_]+$") == nil then
            local cell,page = codeField:GetCellAddr(recIdx);
            return false, fmt("表[%s]位置[%s]代码[%s]格式有误,只能是字母数字下划线（数字不能放开头）", page, cell, code);
        end
        local name = nameField:GetValue(recIdx);
        if name == "" then
            local cell,page = nameField:GetCellAddr(recIdx);
            return false, fmt("表[%s]位置[%s]名字不允许放空！", page, cell);
        end
        local typeDeclare = typeField:GetValue(recIdx);
        if typeDeclare == "" then
            local cell,page = typeField:GetCellAddr(recIdx);
            return false, fmt("表[%s]位置[%s]类型不允许放空！", page, cell);
        end
        local groupStr = groupField:GetValue(recIdx);
        local mustFill = mustFillField:GetValue(recIdx);

        -- 不同分组间定义的同名，同代码的字段，它全的定义除了【必填】外都必须一样
        -- 这个限制对于C#导出是没有意义的  by linh
        local luaField = code2field[code];
        if luaField then
            local firstInfo = field2firstInfo[luaField];
            if firstInfo.name ~= name then return false, fmt("表[%s]同代码[%s]的字段名字不一样，见位置[%s]和位置[%s]！", tbExt.name, code, nameField:GetCellAddr(recIdx), nameField:GetCellAddr(firstInfo.recIdx)) end;
            if firstInfo.type ~= typeDeclare then return false, fmt("表[%s]同代码的[%s]字段类型定义不一样，见位置[%s]和位置[%s]！", tbExt.name, code, typeField:GetCellAddr(recIdx), typeField:GetCellAddr(firstInfo.recIdx)) end;
            if firstInfo.group ~= groupStr then return false, fmt("表[%s]同代码[%s]的字段名字不一样，见位置[%s]和位置[%s]！", tbExt.name, code, groupField:GetCellAddr(recIdx), groupField:GetCellAddr(firstInfo.recIdx)) end;
        elseif name2field[name] then
            local firstInfo = field2firstInfo[name2field[name]];
            return false, fmt("表[%s]同名[%s]的字段代码不一样，见位置[%s]和位置[%s]！", tbExt.name, name, nameField:GetCellAddr(recIdx), nameField:GetCellAddr(firstInfo.recIdx));
        else
            -- print("CreateLuaField", name, code, typeDeclare, groupStr)
            local ret, luaFieldOrErrStr = CreateLuaField(
                name,
                code,
                typeDeclare,
                groupStr);
            if not ret then
                local cell,page = typeField:GetCellAddr(recIdx);
                return false, fmt("表[%s]位置[%s]%s", page, cell, luaFieldOrErrStr);
            end
            luaField = luaFieldOrErrStr;

            -- 新加的列，不能和正常的列重名
            if tbSrc.code2field[luaField.code] ~= nil then
                local cell,page = codeField:GetCellAddr(recIdx);
                return false, fmt("表[%s]位置[%s]的列代码[%s]和已在原表[%s]中定义，请更换！", page, cell, code, tbSrc.name);
            end
            if tbSrc.name2field[luaField.name] ~= nil then
                local cell,page = codeField:GetCellAddr(recIdx);
                return false, fmt("表[%s]位置[%s]的列名字[%s]和已在原表[%s]中定义，请更换！", page, cell, name, tbSrc.name);
            end

            field2firstInfo[luaField] = {
                recIdx = recIdx,
                name = name,
                code = code,
                type = typeDeclare,
                group = groupStr
            };
            tb_insert(fields, luaField);
            code2field[code] = luaField;
            name2field[name] = luaField;
        end

        ---@type LuaFieldGroup
        local fieldGroup;

        if extRelField then -- 有关联列，用关联列的值进行缓存
            local relValue = extRelField:GetValue(recIdx);
            fieldGroup = relV2Group[relValue];
            if not fieldGroup then
                fieldGroup = CreateLuaFieldGroup();
                relV2Group[relValue] = fieldGroup;
            end
        else
            fieldGroup = singleGroup;
        end

        local ret, str = fieldGroup:AddLuaField(luaField, mustFill);
        if not ret then
            local cell,page = nameField:GetCellAddr(recIdx);
            return false, fmt("表[%s]位置[%s]所在的记录：%s", page, cell, str)
        end
    end

    ---每条记录对应的配置
    ---@type LuaFieldGroup[]
    local recIdx2Group = {};
    if srcRelField then
        for recIdx = 1, tbSrc.recCount do
            local relV = srcRelField:GetValue(recIdx);
            recIdx2Group[recIdx] = relV2Group[relV];
        end
    else
        for recIdx = 1, tbSrc.recCount do
            recIdx2Group[recIdx] = singleGroup;
        end
    end

    return true, fields, code2field, name2field, recIdx2Group;
end

CustomType.ExtKey = {
    SrcValueType = Sheet.EFVT_String,
    ResultValueType = Sheet.EFVT_String,
    ---@param field Sheet.CField
    Start = function (field)
        if not field.isArray then
            return false, "@ExtKey必须使用数组形式"
        end

        ---@type Sheet.CSheet
        local tb = field.sheet;
        local ret, luaFields, code2LuaField, name2LuaField, recIdx2Group = Works.LoadExt(tb);
        if not ret then
            return false, luaFields; -- 出错时，第二个返回值是错误内容
        end

        if tb._Ext ~= nil then
            return false, "每个表只能有一列 @Ext 列，请检查";
        end

        field._Ext ={
            ---每行配置关联的配置集
            ---@type LuaFieldGroup[]
            recIdx2Group = recIdx2Group;
            ---某行实际使用了哪些额外列
            ---@type table<number,LuaField[]>
            recIdx2Fields = {};
        };


        tb._Ext = {
            ---每行配置关联的配置集
            ---@type LuaFieldGroup[]
            recIdx2Group = recIdx2Group,
            ---某行实际使用了哪些额外列
            ---@type table<number,LuaField[]>
            recIdx2Fields = field._Ext.recIdx2Fields;
            ---全部额外列
            ---@type LuaField[]
            fields = luaFields;
            ---代码到额外列
            ---@type table<string,LuaField>
            code2field = code2LuaField;
            ---名字到额外列
            ---@type table<string,LuaField>
            name2field = name2LuaField;
            ---值列
            ---@type Sheet.CField
            keyField = field;
            ---值列
            ---@type Sheet.CField
            valueField = nil;
        }

        return true;
    end,

    ---@param name string
    ---@param recIdx number
    ---@param field Sheet.CField
    ---@return boolean, string
    Handler = function(name, recIdx, subIdx, field)
        local cfg = field._Ext;

        local luaFieldGroup = cfg.recIdx2Group[recIdx];
        if luaFieldGroup == nil then
            return false, string.format("无效的字段[%s]，该关联类型下没有配置数据集，请联系程序同学", name);
        end
        if subIdx == 1 then
            cfg.recIdx2Fields[recIdx] = {};
        end

        local luaField = luaFieldGroup.name2field[name];
        if luaField == nil then
            return false, string.format("配置集下不存在属性[%s]", name);
        end
        cfg.recIdx2Fields[recIdx][subIdx] = luaField;

        return true, luaField.code;
    end,

    ---@param field Sheet.CField
    End = function (field)
        local cfg = field._Ext;
        local recIdx2Fields = cfg.recIdx2Fields;
        local recIdx2Group = cfg.recIdx2Group;
        local emptyList = {};
        -- 检查每行是否有重复的字段，必填项是否都有填写
        for recIdx = 1, field.sheet.recCount do
            local fields = recIdx2Fields[recIdx] or emptyList;
            local group = recIdx2Group[recIdx];
            -- group==nil 但 fields 不为空的情况，在Handler中已处理
            -- 这里只需要处理有 group fields却不对的情况
            if group then
                local ret, str, subIdx = group:CheckFields(fields);
                if not ret then
                    subIdx = subIdx or 1;
                    local addr, page = field:GetCellAddr(recIdx, subIdx);
                    return false, fmt("表[%s]位置[%s]配置有误：%s", page, addr, str), false;
                end
            end
        end
        return true;
    end,

    TypeStr = {
    },
    Exporter = {
        C = function (str)
            return '"' .. str .. '"';
        end,
        E = function (str)
            return str;
        end,
        J = function (str)
            return str;
        end
    },
    DefaultValue = {
        C = "nil",
    },

};

---获取所有描述表中的枚举列
---@return LuaField[]
function Sheet.CSheet:GetExtEnumFields(groupName)
    if self._Ext == nil then
        return EMPTY_LIST;
    end

    local fields = {};
    for _, luaField in ipairs(self._Ext.fields) do
        if luaField.enums ~= nil and luaField:HasGroup(groupName) then
            tb_insert(fields, luaField);
        end
    end
    return fields;
end

---获取所有扩展列
---@return LuaField[]
function Sheet.CSheet:GetExtFields(groupName)
    if self._Ext == nil then
        return EMPTY_LIST;
    end

    local fields = {};
    for _, luaField in ipairs(self._Ext.fields) do
        if luaField:HasGroup(groupName) then
            tb_insert(fields, luaField);
        end
    end
    return fields;
end

---获取指定记录实际使用了哪些扩展列
---@return LuaField[]
function Sheet.CSheet:GetRecExtFields(recIdx)
    if self._Ext == nil then
        return EMPTY_LIST;
    end
    return self._Ext.recIdx2Fields[recIdx] or EMPTY_LIST;
end

