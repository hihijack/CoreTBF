-----------------------------------------------------------------------
-- Created by hucy on 23. 七月 2019 14:17
--
-- @Description 富文本简化标签导出
-----------------------------------------------------------------------

function Works.ExportBuffType()
	ToolLog("生成BuffType...");
	local tb = mgr.name2sheet["增益类型"];
	if not tb then
		ToolLog("未找到表[增益类型]，请联系程序同学");
		return false;
	end

	local file = mgr:CreateOutFile(PATH.DIR_ERL_SRC .. "tb_buff_type.erl")
	file:OutErlHeader(tb);
	file:Out("-module(tb_buff_type).\r\n");
	file:Out("-export([relation/2]).\r\n");

	for recIdx = 1, tb.recCount do
		local tid, name, relation = tb:GetValue(recIdx, "tid", "name", "relation");
		for i, value in ipairs(relation) do
			if value > 0 then
				file:Out("relation(", tid, ", ", i, ") -> ", value, ";\r\n");
			end
		end
	end

	file:Out("relation(_, _) -> 0.\r\n");
	-- 关闭文件
	if not mgr:CloseOutFile(file) then
		return false;
	end
	return true
end