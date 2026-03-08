---生成网页，用来查询ID到名字的关系
function Works.ExportNamePage()
    ToolLog("生成ID查询表...")
    local file = mgr:CreateOutFile("../.webtool/names.js");
    file:Out("var _Names = {\r\n");

    local typeNames = {};
    for _, tb in ipairs(mgr:GetSheets("NameExport")) do
        typeNames[#typeNames + 1] = '"' .. tb.name .. '"';
        file:Out(' ["', tb.name, '"]: {', "\r\n");
        for i = 1, tb.recCount do
            local name, id = tb:GetRecName(i), tb:GetRecID(i);
            file:Out('  ["', name , '[',id,']"]: ', id, ',\r\n');
        end
        file:Out('  },');
    end
    file:Out("};\r\n\r\n",
        "var _NameTypes = [",
        typeNames, ",",
        "];\r\n");

    return mgr:CloseOutFile(file);
end