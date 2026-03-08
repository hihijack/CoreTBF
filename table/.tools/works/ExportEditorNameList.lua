local GROUP_NAME = "EDITOR_NAME";

local function isEmptyOrNil(str)
    return not str or string.len(str) == 0
end

function Works.ExportEditorNameList()
    local sheets = mgr:GetSheets()

    -- 有codeName才导出
    --写出文本的CodeName
    local filePath = PATH.U3D_JZXML .. "nameList.txt";
    local f = mgr:CreateOutFile(filePath);
    -- 写出文件头


    --{
    --    "names": [
    --      {
    --        "table": "地块表",
    --        "names": [
    --          "第一氏族区",
    --          "魔穴区",
    --          "魔煞之地"
    --          ]
    --      }
    --  ]
    --}
    local sheetLen = #sheets
    f:Out("{\r\n",

            '\t"names":[\r\n');

    local flagFirst = true

    for i = 1, sheetLen do
        local sheet = sheets[i]
        local hasCodeName = sheet.codeNameField ~= nil and sheet.codeNameField:HasGroup("C") and #sheet.codeNameField._CodeName.list > 0;
        local hasName = sheet.nameField ~= nil --是否有名字列
        local isTRTable = sheet:GetGroupCode('TR')

        if hasName and not isTRTable then

            if not flagFirst then
                f:Out(',\r\n')
            else
                flagFirst = false
            end

            f:Out('\t{\r\n')
            f:Out('\t\t"table":"', sheet.name, '",\r\n')
            f:Out('\t\t"files":[')
            for i, fileName in ipairs(sheet.fileNames) do
                f:Out(string.format("\"%s\"", fileName))
                f:Out(i == #sheet.fileNames and '' or ',')
            end
            f:Out('],\r\n')

            f:Out('\t\t"c":"', sheet:GetGroupCode('C'), '",\r\n')

            f:Out('\t\t"records":[')

            local dicIDCode
            if hasCodeName then
                dicIDCode = {}
                for _, obj in ipairs(sheet.codeNameField._CodeName.list) do
                    dicIDCode[obj.id] = obj.code
                end
            end

            for recIdx = 1, sheet.recCount do
                f:Out('\r\n{')
                local id = sheet:GetRecID(recIdx)
                f:Out('"id":',id)
                f:Out(',"name":"', sheet:GetRecName(recIdx), '"');
                local codeDesc = dicIDCode and dicIDCode[id] or ''
                if not isEmptyOrNil(codeDesc)  then
                    f:Out(',"code":"', codeDesc, '"');
                end
                f:Out('}', recIdx == sheet.recCount and '' or ',')
            end
            f:Out(']\r\n')
            f:Out('\t}')
        end
    end

    f:Out("],\r\n");

    local libTb = mgr.name2sheet['函数库']

    local apiSheet = mgr.name2sheet['接口表']

    f:Out('\t"funs":[\r\n')


    local lstTidOfLibs = libTb:GetIdList()

    local count = #lstTidOfLibs

    for idx, id in ipairs(lstTidOfLibs) do
        local libName = libTb:GetNameById(id)
        local lstIDOfLib = libTb:GetValue(idx, "list")
        local count2 = #lstIDOfLib
        for i, id in ipairs(lstIDOfLib) do
            local recidx = apiSheet:GetRecIdx(id)

            local name, lib, fundesc, argdesc, retdesc, param, ret = apiSheet:GetValue(
                    recidx, "name", "lib", "fundesc", "argdesc", "retdesc", "param", "ret")
            argdesc = argdesc:gsub('[^,]+', function(str)
                return '"' .. str .. '"'
            end)
            param = param:gsub('[^,]+', function(str)
                return '"' .. str .. '"'
            end)
            f:Out('\t{\r\n')
            f:Out('\t\t"id":', id, ',\r\n')
            f:Out('\t\t"name":"', name, '",\r\n')
            f:Out('\t\t"lib":"', libName, '",\r\n')
            f:Out('\t\t"desc":"', fundesc, '",\r\n')
            f:Out('\t\t"argdesc":[', argdesc, '],\r\n')
            f:Out('\t\t"param":[', param, '],\r\n')
            f:Out('\t\t"retdesc":"', retdesc, '",\r\n')
            f:Out('\t\t"ret":"', ret, '"\r\n')
            f:Out('\t}',  (idx < count or i < count2) and ',' or '', '\r\n')
        end
    end

    --local worldLibId = libTb:GetIdByName('小世界接口');
    --local baseLibId = libTb:GetIdByName('基础接口');
    --local worldLib = libTb:GetValue(libTb:GetRecIdx(worldLibId), "list")
    --local baseLib = libTb:GetValue(libTb:GetRecIdx(baseLibId), "list")
    --for i, v in ipairs(baseLib) do
    --    table.insert(worldLib,v)
    --end


    f:Out("\t]\r\n");

    f:Out("}");
    -- 关闭文件
    if not mgr:CloseOutFile(f) then
        return false;
    end

    return true
end
