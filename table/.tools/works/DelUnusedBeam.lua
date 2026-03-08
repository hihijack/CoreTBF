--- 删除本工具导出的代码编译生成的符合以下条件的beam文件
--- 1. 没有对应erl文件的beam
--- 2. 日期大于当前系统时间的beam
function Works.DelUnusedBeam()
    local codeDir, beamDir = PATH.DIR_ERL_SRC, PATH.DIR_ERL_TABLE_BEAM;
    local nowSecond = os.time();
    local beams = {};
    if lfs.ExistDir(codeDir) then
        for _, file in lfs.Files(codeDir, true, "erl") do
            beams[file:sub(1, -4).. "beam"] = true;
        end;
    end
    if lfs.ExistDir(beamDir) then
        for related, file in lfs.Files(beamDir, true) do
            local filePath = beamDir..related..file;
            if not beams[file] or lfs.GetFileInfo(filePath, lfs.FileAttr.modification) > nowSecond then
                os.remove(filePath);
            end
        end;
    end
    return true;
end
