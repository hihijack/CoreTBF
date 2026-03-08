--- 导出物品信息，给平台发奖励用

-- 宏定义：把物品类型和tid，拼接成一个唯一tid
local TYPE_BIT = 1000 -- 注意：这个数值改动的话goods.erl里的TYPE_BIT也要跟着一起改动

function Works.ExportItemJS()
    ToolLog("开始生成item.js文件")

    local file = mgr:CreateOutFile(PATH.DIR_ERL_ITEM_JS .. "item.js");
    
     -- 获取奖励解析类型表，建立有序的类型映射
     local awardParseTypeTb = mgr.name2sheet["奖励解析类型"]
     local orderedTables = {}  -- 按顺序存储表格信息 {name, id}
     
      if awardParseTypeTb then
          for i = 1, awardParseTypeTb.recCount do
              local tableName = awardParseTypeTb:GetValue(i, "table")
              local tableId = awardParseTypeTb:GetRecID(i)
              local isExportItem = awardParseTypeTb:GetValue(i, "is_export_item")
              
              -- 只有表名不为空且is_export_item为true的才加入有序列表
              if tableName and tableName ~= "" and isExportItem == true then
                  table.insert(orderedTables, {name = tableName, id = tableId})
              end
          end
      else
          ToolLog("警告：未找到奖励解析类型表，将使用默认ID规则")
      end
      
      -- 生成物品映射对象
     file:Out("var _Item = {\r\n");
     
     local allItemsData = {}  -- 收集所有物品数据
     local totalItems = 0
     
     -- 按顺序处理表格
     for _, tableInfo in ipairs(orderedTables) do
         local tableName = tableInfo.name
         local typeId = tableInfo.id
         local tb = mgr.name2sheet[tableName]
         if tb then
             for i = 1, tb.recCount do
                 local name = tb:GetValue(i, "name")
                 local originalId = tb:GetRecID(i)
                 local newId = originalId * TYPE_BIT + typeId
                 table.insert(allItemsData, {name = name, id = newId})
                 totalItems = totalItems + 1
             end
         else
             ToolLog("警告：未找到表格 " .. tableName)
         end
     end
    
    -- 输出所有物品数据
    for idx, item in ipairs(allItemsData) do
        if idx == #allItemsData then
            file:Out('\t"', item.name, '[', item.id,']', '":"', item.id, '"\r\n');  -- 最后一行不加逗号
        else
            file:Out('\t"', item.name, '[', item.id,']', '":"', item.id, '"', ',\r\n');  -- 非最后一行加逗号
        end
    end
    
    file:Out('};\r\n\r\n');

    -- 恢复充值映射对象
    file:Out("var _Recharge = {\r\n");

    local rechargeTb = mgr.name2sheet["充值表"]
    if rechargeTb then
        for i = 1, rechargeTb.recCount do
            local name = rechargeTb:GetValue(i, "name")
            local originalId = rechargeTb:GetRecID(i)
            local newId = originalId
            
            if i == rechargeTb.recCount then
                file:Out('\t"', name, '":"', newId, '"\r\n');  -- 最后一行不加逗号
            else
                file:Out('\t"', name, '":"', newId, '"', ',\r\n');  -- 非最后一行加逗号
            end
        end
    else
        ToolLog("警告：未找到充值表")
    end
    file:Out('};');

    mgr:CloseOutFile(file);
    return true
end