--- 工具函数
---@author huangsq

Kit = {}
local fn = {}

ErrorType = {
	ARG_LENGTH_NOT_MATCH = 1, -- 参数长度与需求不匹配
	MUST_NOT_SURE_ARGS = 2, -- 必须要不定参
	FORBIDDEN_NOT_SURE_ARGS = 3, -- 禁止用不定参
	EXCEL_NOT_EXIST = 4, -- 表格不存在
	NAME_NOT_FOUND = 5, -- 名字未找到对应的行
	ARG_TYPE_NOT_MATCH = 6, -- 参数类型不匹配
	BOOL_TYPE_NOT_MATCH = 7, -- 布尔类型不匹配
}

--- 数组拼接
---@param list string[] @待拼接数组
---@param tag string @拼接符号
---@return string
function Kit.ListJoin(list, tag)
	local result
	tag = tag or ','
	for _, v in ipairs(list) do
		if result == nil then
			result = v
		else
			result = string.format('%s%s%s', result, tag, v)
		end
	end
	return result
end

--- 检查所有参数类型是否均匹配
---@param conArgStr string @需解析的字符串
---@param argTypes string[] @要求的参数类型列表
---@param srcField Sheet.CField
function Kit.CheckArgTypes(conArgStr, argTypes, srcField, srcRecIdx, srcSubIdx)
	local args = {};
	-- 这个试了一下不行，不知道这个"|"为啥不能用
	--for s in conArgStr:gmatch("({[^}]*})|([^,]+)") do
	--end

	--- 切割参数
	local SepCommaFun = function(str)
		for s in str:gmatch("[^,]+") do
			table.insert(args, s);
		end
	end
	for s0 in conArgStr:gmatch("[^[]+") do
		local ret, _, inArray, outArray = s0:find("^([^]]+)]([^]]*)$")
		if ret == nil then
			SepCommaFun(s0)
		else
			local temp = {};
			-- 不定参部分添加
			for inS in inArray:gmatch("[^,]+") do
				table.insert(temp, inS)
			end
			table.insert(args, temp)
			SepCommaFun(outArray)
		end
	end

	if (#argTypes ~= #args) then
		return false, ErrorType.ARG_LENGTH_NOT_MATCH, {#args, #argTypes};
	end

	for i, argType in ipairs(argTypes) do
		local value = args[i]
		local ret, result, errorArgs = fn.CheckArgType(value, argType, srcField, srcRecIdx, srcSubIdx)
		if ret == false then
			return false, result, errorArgs
		end
		args[i] = result
	end
	return true, args;
end

--- 判断是不是不定参 顺便把[]去掉
fn.IsNotSureArgs = function(string)
	if string:sub(#string) == ']' then
		local resString = string:sub(0, #string - 2)       --这么处理一下把[]去掉
		return true, resString
	end
	return false, string
end

--- 检查参数是否符合类型要求
---@param srcField Sheet.CField
fn.CheckArgType = function(value, argType, notSureArgsFlag, srcField, srcRecIdx, srcSubIdx)
	if notSureArgsFlag == nil then
		notSureArgsFlag, argType = fn.IsNotSureArgs(argType)
	end
	-- 如果是不定参，这边匹配后进入循环，判断每个参数的类型匹配
	if notSureArgsFlag then
		if type(value) == 'table' then
			for i in ipairs(value) do
				local forReturn, forResult, forErrorArgs = fn.CheckArgType(value[i], argType, false, srcField, srcRecIdx, srcSubIdx)
				if forReturn == false then
					return forReturn, forErrorArgs
				end
				value[i] = forResult
			end
			return true, value
		else
			return false, ErrorType.MUST_NOT_SURE_ARGS, {argType}
		end
	else
		-- 是单个参数，则进行具体的类型匹配
		if type(value) ~= 'table' then
			if argType:sub(1, 1) == "$" then
				-- 表格引用
				local relTb = mgr.name2sheet[argType:sub(2)];
				if not relTb then
					return false, ErrorType.EXCEL_NOT_EXIST, {argType}
				end
				local relId = relTb:GetIdByName(value, srcField, srcRecIdx, srcSubIdx);
				if relId == nil then
					return false, ErrorType.NAME_NOT_FOUND, {value, argType}
				end
				return true, relId;
			elseif argType == "整型" then
				-- 整型数据
				if tonumber(value) == nil then
					return false, ErrorType.ARG_TYPE_NOT_MATCH, {value, argType}
				end
				return true, tonumber(value)
			elseif argType == "字符串" then
				-- 字符串
				return true, "\"" .. value .. "\""
			elseif argType == "布尔值" then
				-- 布尔值
				if tonumber(value) then
					value = tonumber(value)
					if value == 1 then
						return true, "true"
					elseif value == 0 then
						return true, "false"
					else
						return false, ErrorType.BOOL_TYPE_NOT_MATCH, {value, argType}
					end
				else
					value = string.lower(value)
					if value == "true" then
						return true, "true"
					elseif value == "false" then
						return true, "false"
					else
						return false, ErrorType.BOOL_TYPE_NOT_MATCH, {value, argType}
					end
				end
			end
		else
			return false, ErrorType.FORBIDDEN_NOT_SURE_ARGS, {argType}
		end
	end
end
