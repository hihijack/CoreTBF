--- 导出计数器表的特殊索引

function Works.ExportCounterIndex()
	ToolLog("生成CounterIndex...")
	local tb = mgr.name2sheet["计数器表"];
	if not tb then
		ToolLog("未找到[计数器表]，请联系程序同学");
		return false;
	end
	local file = mgr:CreateOutFile(PATH.DIR_ERL_SRC .. "tb_counter_index.erl")

	file:OutErlHeader(tb);
	file:Out("-module(tb_counter_index).\r\n");
	file:Out("-export([get_id_list/1]).\r\n");

	local handle2idList = {};
	local handleKeys = {};

	for recIdx = 1, tb.recCount do
		local tid, handle = tb:GetValue(recIdx, "tid", "handle")
		local _, _, handleKey = handle:find("{([^,]+), {[^}]*}}")
		if not handle2idList[handleKey] then
			handle2idList[handleKey] = { tid };
			handleKeys[#handleKeys + 1] = handleKey;
		else
			table.insert(handle2idList[handleKey], tid);
		end
	end

	for _, handleKey in ipairs(handleKeys) do
		local idList = handle2idList[handleKey];
		file:Out("get_id_list(", handleKey, ") -> [", table.concat(idList, ", "), "];\r\n");
	end

	file:Out("get_id_list(_) -> [].\r\n");
	-- 关闭文件
	return mgr:CloseOutFile(file);
end