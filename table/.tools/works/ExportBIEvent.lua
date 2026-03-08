--- 导出bi changereason信息
--- 服务端头文件
local OutModFile

function Works.ExportBIEvent()
	---@type table<string, {tb:Sheet.CSheet, recIdx:number}>
	local codeMap = {};
	-- 收集每个模块的数据
	local modMap = {}; -- <mod, [{code = code, name = name, tid = tid}]>

	-- 导出数据到各文件中
	for _, tb in ipairs(mgr:GetSheets("bi_event")) do
		for recIdx = 1, tb.recCount do
			local tid, name, code, modPath = tb:GetValue(recIdx, "tid", "name", "code", "mod_dir");
			if code == "" then
				ToolLog("%s: 变量不能为空！[%s]位置[%s]", tb.fileName, tb.name, tb:GetCellAddr(recIdx, "code"));
				return false;
			end

			if not string.find(code, "^[A-Z0-9_]*$") then
				ToolLog("%s: 表[%s]位置[%s]变量[%s]格式有误，只能用大写字母、数字、下划线！", tb.fileName, tb.name, tb:GetCellAddr(recIdx, "code"), code);
				return false;
			end

			if codeMap[code] ~= nil then
				local data = codeMap[code];
				ToolLog("[%s]表[%s]位置[%s]常量值代码[%s]重复！ 见\n[%s]表[%s]位置[%s]", tb.fileName, tb.name,
					tb:GetCellAddr(recIdx, "code"), code,
					data.tb.fileName, data.tb.name, data.tb:GetCellAddr(data.recIdx, "code"));
				return false;
			end
			codeMap[code] = { tb = tb, recIdx = recIdx };

			local et = modMap[modPath] or {}
			table.insert(et, { code = code, name = name, tid = tid })
			modMap[modPath] = et
		end
	end

	for i, v in pairs(modMap) do
		if not OutModFile(i, v) then
			return false
		end
	end
	return true;
end

OutModFile = function(modPath, etList)
	local modName = string.gsub(modPath, ".+/(.+)$", "%1") .. "_bi"
	local path = PATH.DIR_ERL_ROOT .. modPath .. "/include/"
	lfs.EnsureDir(path)

	-- 创建服务端头文件，写出文件头
	local hrlFile = mgr:CreateOutFile(path .. modName .. ".hrl");
	hrlFile:OutErlHeader();
	hrlFile:Out('-description("', modName, '").\r\n',
		'-copyright({jzyx, \'www.jzyx.com\'}).\r\n',
		'-author(tools).\r\n',
		'-vsn(1).\r\n\r\n',
		'-ifndef(__INCLUDE_' .. modName:upper() .. '_H__).\r\n',
		'-define(__INCLUDE_' .. modName:upper() .. '_H__, 1).\r\n\r\n');

	-- 写入数据
	for _, v in ipairs(etList) do
		hrlFile:Out("-define(", v.code, ", ", v.tid, ").  %% ", v.name, "\r\n");
	end

	-- 写结尾
	hrlFile:Out("\r\n-endif.\r\n");

	-- 关闭并保存文件
	if not mgr:CloseOutFile(hrlFile) then
		return false;
	end

	return true;
end