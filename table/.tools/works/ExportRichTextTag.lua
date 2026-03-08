-----------------------------------------------------------------------
-- Created by hucy on 23. 七月 2019 14:17
--
-- @Description 富文本简化标签导出
-----------------------------------------------------------------------

function Works.ExportRichTextTag()
    ToolLog("生成富文本简化标签配置...")
    local tb = mgr.name2sheet["富文本标签表"];
    if not tb then
        ToolLog("未找到表[富文本标签表]，请联系程序同学");
        return false;
    end
    local path = PATH.DIR_RES_CONFIG .."RichText/text_sample_tag.txt"
    local file = mgr:CreateOutFile(path)

    for recIdx = 1, tb.recCount do
        local code, tag = tb:GetValue(recIdx, "code", "tag")
        file:Out(code, "=", tag, "\r\n");
    end

    -- 关闭文件
    if not mgr:CloseOutFile(file) then
        return false;
    end
    return true
end