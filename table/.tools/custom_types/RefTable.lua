---
--- 引用表格类型
---

require("custom_types/kit/Kit")

CustomType.RefTable = {
	SrcValueType = Sheet.EFVT_String,
	ResultValueType = Sheet.EFVT_String,
	Init = function()
		return true
	end,

	---@param field Sheet.CField
	Start = function(field)
		--if not field.isArray then
		--	return false, "本列必须是数组列"
		--end
		return true
	end,

	---@param data string
	---@param recIdx number
	---@param field Sheet.CField
	---@return boolean,string
	Handler = function(str, recIdx, subIdx, field)
		if str == '' then
			return true, str;
		end

		---@type Sheet.CSheet
		local refTab = mgr.name2sheet[str];
		-- 引用表不存在
		if not refTab then
			return false, string.format("引用的表[%s]不存在", str);
		end
		if not refTab:GetGroupCode('C') then
			return false, string.format("引用的表[%s]没有C列", str);
		end
		return true, str
	end,
	TypeStr = {
		C = "string",
        E = "string"
	},

	Exporter = {
		C = function(str)
			if not str or str == "" then
				return "";
			end
            ---@type Sheet.CSheet
            local refTab = mgr.name2sheet[str];
			local tab = refTab:GetGroupCode('C') .. "Table"
			return '"'..tab..'"'
		end,

		E = function(str)
			if not str or str == "" then
				return "";
			end
            ---@type Sheet.CSheet
            local refTab = mgr.name2sheet[str];
            local tab = refTab:GetGroupCode('E')
			return "tb_"..tab
		end,
	},
	DefaultValue = {
		C = '""',
	},
}