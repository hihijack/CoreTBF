local fmt = string.format;
local tb_insert = table.insert;
--================================================================================
-- LuaFieldGroup
--================================================================================
---目前 LuaField 由 LuaFieldGroup 持有（每个LuaFieldGroup是Ext表中某个类型下所有字段的集合）
---@class LuaFieldGroup
LuaFieldGroup = {};
local mtLuaDesc = { __index = LuaFieldGroup };

---@param luaField LuaField
---@param mustFill boolean 是否必填
function LuaFieldGroup:AddLuaField(luaField, mustFill)
	if self.name2field[luaField.name] ~= nil then
		return false, fmt("同个分组下配置了重复的字段名字[%s]", luaField.name);
	end
	tb_insert(self.fields, luaField);
	self.name2field[luaField.name] = luaField;

	if mustFill then
		-- 当前字段是必填，则补在必填里
		tb_insert(self.mustFillNames, luaField.name)
	end
	return true;
end

---@param luaFields LuaField[]
---@return boolean,string,number
function LuaFieldGroup:CheckFields(luaFields)
	local usedFieldMap = {};

	for subIdx, luaField in ipairs(luaFields) do
		local name = luaField.name
		if self.name2field[name] == nil then
			return false, fmt("使用了不支持的配置项:[%s]", luaField.name), subIdx;
		end
		if usedFieldMap[name] then
			return false, fmt("使用了重复的配置项:[%s]", luaField.name), subIdx;
		end
		usedFieldMap[name] = true;
	end

	-- 必填列是否都有值
	local lackNames = {};
	for _, mustName in ipairs(self.mustFillNames) do
		if not usedFieldMap[mustName] then
			tb_insert(lackNames, mustName);
		end
	end
	if #lackNames > 0 then
		return false, fmt("该行缺少必填项:[%s]", table.concat(lackNames, ","));
	end
	return true;
end

---创建一个字段组,每个EXT表由一个或多个字段组组成
---同一个Ext表下，有关联列会创建多个字段组
function CreateLuaFieldGroup()
	---@type LuaFieldGroup
	local luaDesc = setmetatable({}, mtLuaDesc);
	---@type table<string, LuaField>
	luaDesc.name2field = {};
	---Key为属性
	---@type LuaField[]
	luaDesc.fields = {};
	---必有key列表
	---@type string[]
	luaDesc.mustFillNames = {};

	return luaDesc;
end

--================================================================================
-- LuaField
--================================================================================

local BoolValues = {
	["true"] = true,
	["TRUE"] = true,
	["是"] = true,
	["1"] = true,
	["false"] = false,
	["FALSE"] = false,
	["否"] = false,
	["0"] = false,
};

local BaseParse = {
	---@param srcRecIdx number
	---@param luaField LuaField
	[Sheet.EFT_RelID] = function(str, luaField, srcRecIdx, subIdx)
		local id = luaField.relationSheet:GetIdByName(str, luaField, srcRecIdx, subIdx);
		if id == nil then
			return false, fmt("目标表中没有名字为[%s]的记录", str);
		end
		return true, id;
	end,
	[Sheet.EFT_Int] = function(str)
		local v = tonumber(str);
		if v == nil or v ~= math.floor(v + 0.00001) then
			return false, "数据不是整数";
		end
		return true, v;
	end,
	[Sheet.EFT_Float] = function(str)
		local v = tonumber(str);
		if v == nil then
			return false, "数据不是数字";
		end
		return true, v;
	end,
	[Sheet.EFT_String] = function(str)
		return true, str;
	end,
	[Sheet.EFT_Enum] = function(str, luaField)
		local value = luaField.enumName2Value[str];
		if value == nil then
			return false, fmt("无效的枚举定义:%s", str);
		end
		return true, value;
	end,
	[Sheet.EFT_EnumBit] = function(strBits, luaField)
		local strList = strBits:split(",");
		local bits = 0;
		for _, str in ipairs(strList) do
			local value = luaField.enumName2Value[str];
			if value == nil then
				return false, fmt("无效的枚举定义:%s", str);
			end
			bits = bit.bor(bits, bit.lshift(1, value))
		end
		return true, tonumber(bits);
	end,
	[Sheet.EFT_Bool] = function(str)
		local value = BoolValues[str];
		if value == nil then
			return false, "数据不是布尔值";
		end
		return true, value;
	end
};

---根据自定义类型的源类型，需要先对值进行一次解析
local CustomSrcParse = {
	[Sheet.EFVT_Int] = BaseParse[Sheet.EFT_Int];
	[Sheet.EFVT_Float] = BaseParse[Sheet.EFT_Float];
	[Sheet.EFVT_String] = BaseParse[Sheet.EFT_String];
	[Sheet.EFVT_Bool] = BaseParse[Sheet.EFT_Bool];
}

--================================================================================
-- LuaField
--================================================================================
---@class LuaField
---@field name string
---@field code string
---@field groupNameMap table<string, boolean>
---@field type number
---@field valueType number
---@field typeName string
---@field typeComment string
---@field customTypeName string
---@field sheet Sheet.CSheet
---@field field Sheet.CField
---@field isArray boolean
---@field enums DescEnum[]
---@field enumName2Value table<string, number>
---@field relationSheet Sheet.CSheet
---@field relationName string
---@field relationRootName string
---@field params table<string, string>
LuaField = {}
local mtLuaField = { __index = LuaField };

--- 对虚拟列，绑定一个实际列,用于数据的读取
--- @param field Sheet.CField
--- @return string,string,string
function LuaField:BindField(field)
	self.sheet = field.sheet;
	self.field = field;
end

--- 获取该列指定记录的格子地址，所在表页名，所在文件名（如果是分表中没有该列，则地址值是 nopos）
--- @overload fun(recIdx:number):string,string,string
--- @param recIdx number
--- @return string,string,string
function LuaField:GetCellAddr(recIdx, subIdx)
	return self.sheet:GetCellAddr(recIdx, self.field.code, subIdx);
end

function LuaField:AddExportRef()
	error("LuaField不允许使用该接口!")
end

function LuaField:HasGroup(groupName)
	return self.groupNameMap == nil or self.groupNameMap[groupName] == true;
end

---LuaField不像 Sheet.CField会被其他列引用，因此它的逻辑和HasGroup一样
function LuaField:HasExportRef(groupName)
	return self.groupNameMap == nil or self.groupNameMap[groupName] == true;
end

--- 获取这个列，在哪些记录上有值
function LuaField:GetUsedRecIdx()
	return self.__recIdxList;
end

---从原始文本解析出值，自定义类型先从文本解析到自定义类型的原始值类型，再用自定义类型解析一次
function LuaField:OriginParseValue(str, recIdx, srcSubIdx)
	self.__valuesInSrcSubIdx[recIdx] = srcSubIdx;

	local customType = self.customType;
	local value;
	if self.isArray then
		if str:sub(1, 1) == "[" and str:sub(-1, -1) == "]" then
			value = str:sub(2, -2):split(self.__arraySep); -- 分离出数组
		else
			value = str:split(self.__arraySep); -- 分离出数组
		end
		for i, s in ipairs(value) do
			if customType then
				local ret, parseValue = CustomSrcParse[customType.SrcValueType](s, self, recIdx, i);
				if not ret then
					return false, parseValue;
				end
				ret, parseValue = customType.Handler(parseValue, recIdx, i, self);
				if not ret then
					return false, parseValue;
				end
				value[i] = parseValue;
			else
				local ret, parseValue = BaseParse[self.type](s, self, recIdx, i);
				if not ret then
					return false, parseValue;
				end
				value[i] = parseValue;
			end
		end
	else
		if customType then
			local ret, parseValue = CustomSrcParse[customType.SrcValueType](str, self, recIdx, 1);
			if not ret then
				return false, parseValue;
			end
			ret, parseValue = customType.Handler(parseValue, recIdx, 1, self);
			if not ret then
				return false, parseValue;
			end
			value = parseValue;
		else
			local ret, parseValue = BaseParse[self.type](str, self, recIdx, 1);
			if not ret then
				return false, parseValue;
			end
			value = parseValue;
		end
	end
	table.insert(self.__recIdxList, recIdx);
	self.__values[recIdx] = value;
	return true, value;
end

---这里有一个情况是。每个Lua列在表里每行记录最多只有一个值
function LuaField:GetValue(recIdx, subIdx)
	if self.isArray then
		if subIdx ~= nil then
			return self.__values[recIdx][subIdx];
		else
			local values = {};
			for i, v in ipairs(self.__values[recIdx]) do
				values[i] = v;
			end
			return values;
		end
	else
		return self.__values[recIdx];
	end
end

--- 读取指定记录中某列的值，并进行结果的格式化
---@overload fun(recIdx:number, groupName:string):string | string[]
---@param recIdx number @记录索引
---@param groupName string @分组名
---@param parseArray boolean @将数组值进行格式化成文本
---@param userData table @userData
---@return string | string[] @是否数组，如果是数组则返回字符串列表
function LuaField:GetParsedValue(recIdx, groupName, parseArray, userData)
	local parseFun = self.__parseFunctions[groupName] or self:GetValueParseFun(groupName);
	return parseFun(recIdx, parseArray, userData);
end

---直接借用 Field 的实现
function LuaField:GetValueParseFun(groupName)
	return Sheet.CField.GetValueParseFun(self, groupName);
end

---获取这个Lua列，在原列里的某列的实际下标值
function LuaField:GetSubIdxInField(srcRecIdx)
	return self.__valuesInSrcSubIdx[srcRecIdx];
end

--- 获取类型的函数,直接借用 Field 的实现
function LuaField:GetTypeStr(groupName)
	return Sheet.CField.GetTypeStr(self, groupName);
end

--- 获取类型的默认值,直接借用 Field 的实现
function LuaField:GetDefaultValue(groupName)
	return Sheet.CField.GetDefaultValue(self, groupName);
end

---创建Lua字段，目前服务于 Ext 表
---@param name string 中文名
---@param code string 代码
---@param groupStr string 分组（C,E,J)，放空则不限
---@param typeDeclare string
function CreateLuaField(name, code, typeDeclare, groupStr)
	if name == "" then
		return false, "名字不能为空";
	end
	if code == "" then
		return false, "代码不能为空";
	end
	if typeDeclare == "" then
		return false, "类型定义不能为空";
	end

	--if self.valueType ~= Sheet.EFVT_String then
	--    return false, fmt("表[%s]列[%s](%s)类型不是文本，不能用于创建LuaField!", self.sheet.name, self.code, self.naem);
	--end
	local groupNameMap;
	if groupStr ~= "" then
		groupNameMap = {};
		for _, group in ipairs(groupStr:split(",")) do
			groupNameMap[group] = true
		end
	end
	--解析字段类型
	--这里支持：
	-- 1.枚举 enum 多行（name:code:value）
	-- 2.$表名[]  关联表，可以是数组
	-- 3.类型[]:额外说明
	local sFirstLine = typeDeclare;
	local sOtherLines = "";
	local firstLNPos = sFirstLine:find("\n");
	if firstLNPos ~= nil then
		sOtherLines = sFirstLine:sub(firstLNPos + 1)
		sFirstLine = sFirstLine:sub(1, firstLNPos - 1);
	end
	local firstDotSplits = sFirstLine:split(":");

	-- 以下数据解析    @      string     [] 或 [|] 或 [;]
	-- 以下数据解析           string     [] 或 [|] 或 [;]
	-- 以下数据解析    $      表名       [] 或 [|] 或 [;]
    local sRet, _, sHeader, sType, sArrStr = firstDotSplits[1]:find("^([@$]?)([^%[:\n]+)(%[?.?%]?)$");
	-- print("sRet: ", sRet, ", sHeader: ", sHeader, ", sType: ", sType, ", sArrStr: ", sArrStr)
	if sType == "Fun{}" or sType == "Fun" then
		---Ext字段是接口函数
		sType = "Fun"
	else
		if sRet == nil or (sArrStr ~= "[]" and sArrStr ~= "[|]" and sArrStr ~= "[;]" and sArrStr ~= "") or (sHeader ~= "@" and sHeader ~= "$" and sHeader ~= "") then
			return false, fmt("配置的类型有误：\n%s", typeDeclare);
		end
	end

	local arrSep = ",";
	if sArrStr == "[|]" then
		arrSep = "|"
	elseif sArrStr == "[;]" then
		arrSep = ";"
	end ;

	---@type LuaField
	local luaField = setmetatable({}, mtLuaField);
	---表示是LuaField类型，在和 Sheet.CField混用时，用这个标识来区分
	luaField.isLuaField = true;
	---类型名
	---@type string
	luaField.name = name or code;
	luaField.code = code;
	luaField.groupNameMap = groupNameMap;
	luaField.type = Sheet.EFT_Int;
	luaField.valueType = Sheet.EFVT_Int;
	luaField.typeName = firstDotSplits[2] or "";
	luaField.typeComment = firstDotSplits[3] or "";
	luaField.customTypeName = nil;
	---LuaField实际要解析的数据所在的表(在LuaField:BindField时设置）
	luaField.sheet = nil;
	---LuaField实际所解析的数据所在的列(在LuaField:BindField时设置）
	luaField.field = nil;
	luaField.isArray = sArrStr ~= "";
	---类型数据，只有 enum 才有值
	---@type DescEnum[]|nil
	luaField.enums = nil; -- enumList;
	---@type table<string, number>
	luaField.enumName2Value = nil;
	---@type Sheet.CSheet 关联表
	luaField.relationSheet = nil;
	---@type string
	luaField.relationName = nil;
	---@type string
	luaField.relationRootName = nil;
	--- 扩展字段与导表脚本匹配
	luaField.params = nil; -- = extendList
	--- 数组分隔符
	luaField.__arraySep = arrSep;
	--- 这一列的解析值，下标是 recIdx (LuaField在每一行有且只有一个值）
	luaField.__values = {};
	--- 这一列的解析值，下标是 recIdx 的哪个源值
	luaField.__valuesInSrcSubIdx = {};
	--- 模拟 Field 的取值函数机制
	luaField.__parseFunctions = {};
	--- 这个列在哪些记录上有值
	luaField.__recIdxList = {};
	--- 取值函数，取失败返回空，数组如果有一个失败，也返回空
	---@type fun(value:string, recIdx:number, subIdx:number, field:LuaField):any
	luaField.getValueFun = nil;
	--- 将值转为导出文本的函数
	---@type table<string, fun(value:string):any>
	luaField.parseValueFuns = nil;

	if sHeader == "$" then
		-- 关联表
		local relTable = mgr.name2sheet[sType]; --被关联的表
		if not relTable or (relTable.nameField == nil and relTable.idField.relationRootName == nil) then
			return false, fmt("配置的关联表名[%s]不存在或没有[@name]名字列", sType);
		end
		luaField.type = Sheet.EFT_RelID;
		luaField.relationSheet = relTable;
		luaField.relationName = sType;
		luaField.relationRootName = relTable.idField.relationRootName or sType;

	elseif sHeader == "" or sHeader == "@" then
		if sType == "enum" or sType == "enumbit" then
			local isEnum = sType == "enum";
			local vStrL = sOtherLines:split("\n")
			local enumList = {};
			local enumMap = {};
			local lastValue = isEnum and 0 or 1;
			for enId = 1, #vStrL do
				if vStrL[enId] ~= nil then
					local subEnum = vStrL[enId]:split(":");
					if subEnum[3] ~= nil then
						lastValue = tonumber(subEnum[3]) or lastValue;
					end
					---@class DescEnum
					local descEnum = {
						---@type string 枚举名
						name = subEnum[1];
						---@type string 枚举类型
						code = subEnum[2];
						---@type number 枚举值
						value = isEnum and lastValue or tonumber(bit.lshift(1, lastValue));
					}
					enumList[#enumList + 1] = descEnum;
					enumMap[descEnum.name] = descEnum.value;
					lastValue = lastValue + 1;
				end
			end
			luaField.type = isEnum and Sheet.EFT_Enum or Sheet.EFT_EnumBit;
			luaField.enums = enumList;
			luaField.enumName2Value = enumMap;

		elseif sType == "bool" then
			luaField.type = Sheet.EFT_Bool;
			luaField.valueType = Sheet.EFVT_Bool;

		elseif sType == "int" then

		elseif sType == "float" then
			luaField.type = Sheet.EFT_Float;
			luaField.valueType = Sheet.EFVT_Float;

		elseif sType == "string" then
			luaField.type = Sheet.EFT_String;
			luaField.valueType = Sheet.EFVT_String;

		elseif CustomType[sType] then
			local customType = CustomType[sType];
			if customType.SupportLuaField ~= true then
				return false, fmt("配置的自定义类型[%s]不支持Desc表使用，请联系程序同学处理", sType);
			end
			luaField.type = Sheet.EFT_Custom;
			luaField.valueType = customType.ResultValueType;
			luaField.customTypeName = sType;
			---自定义数据类型对象
			luaField.customType = customType;
			if customType.Start ~= nil then
				local ret, str = customType.Start(luaField);
				if not ret then
					return false, str;
				end
			end
		else
			return false, fmt("配置了无效的类型[%s]", sType);
		end
	end

	local typeNameList = string.split(sOtherLines, "\n")
	--- 获取字段扩展属性
	local extendList = {}
	for k = 1, #typeNameList do
		local keyString = typeNameList[k]
		if string.find(keyString, "/") then
			local kv = string.split(keyString, ":")
			local param = string.gsub(kv[1], "/", "")
			extendList[param] = #kv >= 2 and kv[2] or ""
		end
	end

	luaField.params = extendList;

	return true, luaField;
end
