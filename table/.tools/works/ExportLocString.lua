local GROUP_NAME = "TR";

--- 导出多语言集合
function Works.ExportLocString()
	-- 生成各翻译文件
	local sheets = mgr:GetSheets(GROUP_NAME)
	-- 检查导出名是否重复
	local checker = LTC.CreateCheckSet();
	local code2id = {};
	for _, tb in ipairs(sheets) do
		-- 导出名是否重复
		---@type Sheet.CSheet
		local failTb = checker.Add(tb:GetGroupCode(GROUP_NAME), tb);
		if failTb then
			ToolLog("%s: 表[%s]配置的翻译表导出名[%s]与\n%s: 表[%s]重复", tb.fileName, tb.name, tb:GetGroupCode(GROUP_NAME), failTb.fileName, failTb.name);
			return false;
		end

		-- 是否有必要的列：名字列+text列
		-- text列不能是数组
		local nameField = tb.nameField;
		if not nameField then
			ToolLog("%s\n表[%s]必须有名字列", tb.fileName, tb.name);
			return false;
		end
		local strField = tb.code2field["text"];
		if not strField then
			ToolLog("%s\n表[%s]必须有文本列(列代码:text)", tb.fileName, tb.name);
			return false;
		end
		if strField.isArray then
			ToolLog("%s\n表[%s]的文本列（text)不能是数组", tb.fileName, tb.name);
			return false;
		end
		if strField.type ~= Sheet.EFT_Custom or strField.customTypeName ~= "LocString" then
			ToolLog("%s\n表[%s]的文本列（text)类型必须是 @LocString", tb.fileName, tb.name);
			return false;
		end

		-- 导出数据，导出过程中要检查代码名的规范
		local groupCode = tb:GetGroupCode(GROUP_NAME)
		local f = mgr:CreateOutFile(PATH.DIR_LUA_TBD .. groupCode .. "Loc.lua.txt");
		f:OutLuaHeader(tb);
		f:Out("--- ", tb.name, "\r\n");
		f:Out("Tb.", groupCode, "Loc = {\r\n");
		for recIdx = 1, tb.recCount do
			local code = nameField:GetValue(recIdx);
			if not code:find("^[A-Za-z_][A-Za-z0-9_]*$") then
				ToolLog("%s\n表[%s]位置[%s]的文本代码命名有误，必须是非数字开头的变量名！", tb.fileName, tb.name, tb:GetCellAddr(recIdx, nameField.code));
				return false;
			end
			-- 使用文本源值做为注释
			local comment = strField:GetValue(recIdx);
			-- 使用多语言转换过的文本做为值
			local value = strField:GetParsedValue(recIdx, GROUP_NAME);
			f:Out("\t--- ", comment:gsub("\n", "\\n"), "\r\n",
				"\t", code, " = ", value, ",\r\n");

			-- 临时代码
			if (groupCode == "Temp") then
				code2id[#code2id + 1] = {code, LocStringCollector:GetId(comment)}
			else
				code2id[#code2id + 1] = { groupCode .. "." .. code, LocStringCollector:GetId(comment) }
			end
		end
		f:Out("}\r\n");
		if not mgr:CloseOutFile(f) then
			return false;
		end
	end

	-- 生成 text_zh_cn
	ToolLog("生成翻译文本...");
	local ids, strs = LocStringCollector:GetList();
	local file = mgr:CreateOutFile(PATH.LOC_STRING);
	for i, id in ipairs(ids) do
		file:Out(id, "=", strs[i], "\n");
	end
	if not mgr:CloseOutFile(file) then
		return false;
	end

	--导出text_key文件
	file = mgr:CreateOutFile(PATH.LOC_STRING_KEY);
	for _, data in ipairs(code2id) do
		file:Out(data[1], "=", data[2], "\r\n");
	end
	if not mgr:CloseOutFile(file) then
		return false;
	end

	return true
end
