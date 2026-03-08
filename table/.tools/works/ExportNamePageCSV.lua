---生成数数维度表，用来查询ID到名字的关系
---
---物品表
local function doItemCsv(tb, qualityNameF, funtypeName)
    local tableName = tb:GetGroupCode("E")
    local file = mgr:CreateOutFile("../.ss_csv/"..tableName.."_id.csv")
    -- 关键：写入 UTF-8 BOM 头（让 Excel 识别为 UTF-8 编码）
    file:Out(string.char(239, 187, 191))
    -- 写入标题行
    file:Out("id,name,quality,type\r\n")
    for i = 1, tb.recCount do
        -- local name = tb:GetRecName(i)
        local id = tb:GetRecID(i)
        local name = tb:GetValue(i, "name")
        local quality = tb:GetValue(i, "quality")
        local funType = tb:GetValue(i, "fun_type")
        local qualityStr = qualityNameF:GetValue(quality)
        local funTypeStr = funtypeName[funType]
        file:Out(id,",",name,",",qualityStr,",",funTypeStr, '\r\n')
    end
    mgr:CloseOutFile(file)
end

--- 充值表
local function doRechargeCsv(tb, rechargeStallNameF)
    local tableName = tb:GetGroupCode("E")
    local file = mgr:CreateOutFile("../.ss_csv/"..tableName.."_id.csv")
    -- 关键：写入 UTF-8 BOM 头（让 Excel 识别为 UTF-8 编码）
    file:Out(string.char(239, 187, 191))
    -- 写入标题行
    file:Out("id,name,recharge_stall\r\n")
    for i = 1, tb.recCount do
        -- local name = tb:GetRecName(i)
        local id = tb:GetRecID(i)
        local name = tb:GetValue(i, "name")
        local rechargeStall = tb:GetValue(i, "recharge_stall")
        local rechargeStallStr = rechargeStallNameF:GetValue(rechargeStall)
        if rechargeStallStr then
            name = name.."（"..rechargeStallStr.."）"
        end
        file:Out(id,",",name,",",rechargeStallStr,'\r\n');
    end
    mgr:CloseOutFile(file)
end

--- 建筑表
local function doBuildingCsv(tb)
    local tableName = tb:GetGroupCode("E")
    local file = mgr:CreateOutFile("../.ss_csv/"..tableName.."_id.csv")
    -- 关键：写入 UTF-8 BOM 头（让 Excel 识别为 UTF-8 编码）
    file:Out(string.char(239, 187, 191))
    -- 写入标题行
    file:Out("id,name\r\n")
    for i = 1, tb.recCount do
        -- local name = tb:GetRecName(i)
        local id = tb:GetRecID(i)
        local name = tb:GetValue(i, "build_name")
        file:Out(id,",",name,'\r\n');
    end
    mgr:CloseOutFile(file)
end

--- 弟子表
local function doHeroCsv(tb, qualityNameF, heroTypeNameF)
    local tableName = tb:GetGroupCode("E")
    local file = mgr:CreateOutFile("../.ss_csv/"..tableName.."_id.csv")
    -- 关键：写入 UTF-8 BOM 头（让 Excel 识别为 UTF-8 编码）
    file:Out(string.char(239, 187, 191))
    -- 写入标题行
    file:Out("id,name,quality,type\r\n")
    for i = 1, tb.recCount do
        -- local name = tb:GetRecName(i)
        local id = tb:GetRecID(i)
        local showName = tb:GetValue(i, "name")
        local quality = qualityNameF:GetValue(tb:GetValue(i, "quality"))
        local type = heroTypeNameF:GetValue(tb:GetValue(i, "type"))

        file:Out(id,",",showName,",",quality,",",type,'\r\n');
    end
    mgr:CloseOutFile(file)
end

--- 种族表
local function doCultivateCsv(tb, qualityNameF)
    local tableName = tb:GetGroupCode("E")
    local file = mgr:CreateOutFile("../.ss_csv/"..tableName.."_id.csv")
    -- 关键：写入 UTF-8 BOM 头（让 Excel 识别为 UTF-8 编码）
    file:Out(string.char(239, 187, 191))
    -- 写入标题行
    file:Out("id,name,quality\r\n")
    for i = 1, tb.recCount do
        -- local name = tb:GetRecName(i)
        local id = tb:GetRecID(i)
        local name = tb:GetValue(i, "show_name")
        local quality = qualityNameF:GetValue(tb:GetValue(i, "type"))

        file:Out(id,",",name,",",quality,'\r\n');
    end
    mgr:CloseOutFile(file)
end

--- 通用函数
local function doCommonCsv(tb)
    local tableName = tb:GetGroupCode("E")
    local file = mgr:CreateOutFile("../.ss_csv/"..tableName.."_id.csv")
    -- 关键：写入 UTF-8 BOM 头（让 Excel 识别为 UTF-8 编码）
    file:Out(string.char(239, 187, 191))
    -- 写入标题行
    file:Out("id,name\r\n")
    for i = 1, tb.recCount do
        -- local name = tb:GetRecName(i)
        local id = tb:GetRecID(i)
        local name = tb:GetValue(i, "show_name")
        if not name then
            name = tb:GetValue(i, "name")
            if not name then
                name = tb:GetValue(i, "tick")
            end        
        end
        file:Out(id,",",name,'\r\n');
    end
    mgr:CloseOutFile(file)
end

--- bi日志表生成
local function doBiEvent()
    local file = mgr:CreateOutFile("../.ss_csv/bi_event_id.csv")
    -- 关键：写入 UTF-8 BOM 头（让 Excel 识别为 UTF-8 编码）
    file:Out(string.char(239, 187, 191))
    -- 写入标题行
    file:Out("id,name\r\n")
    for _, tb in ipairs(mgr:GetSheets("bi_event")) do
        for recIdx = 1, tb.recCount do
            local tid, name, code, modPath = tb:GetValue(recIdx, "tid", "name", "code", "mod_dir");
            file:Out(tid,",",name,'\r\n');
        end
    end
    mgr:CloseOutFile(file)
end

function Works.ExportNamePageCSV()
    ToolLog("生成数数ID维度表（CSV格式）...")
    ---处理通用表
    local tbQuality = mgr.name2sheet["品质表"]
    local tbFunType = mgr.name2sheet["物品功能类型表"]
    local qualityNameF = tbQuality.code2field["name"]
    local funTypeTidF = tbFunType.code2field["tid"]
    local funTypeNameF = tbFunType.code2field["show_name"]
    local funtypeName = {}
    -- ToolLog("tbFunType.recCount...%s", tbFunType.recCount)
    for i = 1, tbFunType.recCount do
        local tid = funTypeTidF:GetValue(i)
        funtypeName[tid] = funTypeNameF:GetValue(i)
    end
    local tbRecharge = mgr.name2sheet["充值档位表"]
    local rechargeStallNameF = tbRecharge.code2field["stall"]

    local tbHeroType = mgr.name2sheet["弟子类型表"]
    local heroTypeNameF = tbHeroType.code2field["name"]
    --- bi日志表生成
    doBiEvent()
    -- 读取数据并暂存
    for _, tb in ipairs(mgr:GetSheets("NameExportCSV")) do
        local tableName = tb:GetGroupCode("E")
        if tableName == "item" then
            doItemCsv(tb, qualityNameF, funtypeName)
        elseif tableName == "recharge" then
            doRechargeCsv(tb, rechargeStallNameF)
        elseif tableName == "building" then
            doBuildingCsv(tb)
        elseif tableName == "hero" then
            doHeroCsv(tb, qualityNameF, heroTypeNameF)
        elseif tableName == "cultivate_handbook" then
            doCultivateCsv(tb, qualityNameF)
        else
            doCommonCsv(tb)
        end
    end
    
    return true;
end