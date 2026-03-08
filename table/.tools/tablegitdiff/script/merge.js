// 库引入
const { promisify } = require("util");
const { exec } = require("child_process");
const execAsync = promisify(exec);
const { VK, isDown } = require("./kits/keyDown");
const { formatXml } = require("./kits/fmtXML");
const { prepareMergeTool, getMergeCmd } = require("./kits/tortoiseGitHelper");
const { dirname } = require("path");
const { writeFileSync, rmSync } = require("fs");
const { toLineXML } = require("./kits/fmt2lineXML");

const [, , merged, theirs, mine, base, mname, tname, yname, bname] = process.argv;

async function main() {
    if (isDown(VK.Z)) {
        // 按下Z就不进行格式化，比原来的
        await prepareMergeTool();
    } else if (isDown(VK.L)) {
        // 进行格式化并行化操作
        await Promise.all([
            toLineXML(theirs),
            toLineXML(mine),
            toLineXML(base),
            prepareMergeTool()
        ]);
    } else {
        // 进行格式化操作，并行处理工具路径
        await Promise.all([
            formatXml(theirs),
            formatXml(mine),
            formatXml(base),
            prepareMergeTool()
        ]);
    }

    // 生成合并用的命令行
    let mergeCmd = getMergeCmd(merged, theirs, mine, base, mname, tname, yname, bname);
    if (mergeCmd) {
        let oping = dirname(process.execPath) + "\\.oping.json";
        writeFileSync(oping, JSON.stringify([merged, theirs, mine, base]));
        try {
            await execAsync(mergeCmd);
        } catch (e) {
            
        }
        rmSync(oping, { force: true });
    }
}

// 开工
main();