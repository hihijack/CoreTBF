// 库引入
const { promisify } = require("util");
const { exec } = require("child_process");
const execAsync = promisify(exec);
const { VK, isDown } = require("./kits/keyDown");
const { formatXml } = require("./kits/fmtXML");
const { prepareDiffTool, getDiffCmd } = require("./kits/tortoiseGitHelper");
const { toLineXML } = require("./kits/fmt2lineXML");
const { writeFileSync, rmSync } = require("fs");
const { dirname } = require("path");

// 运行参数获取
const [, , base, mine, bname, yname] = process.argv;

async function main() {
    if (isDown(VK.Z)) {
        // 按下Z就不进行格式化，比原来的
        await prepareDiffTool();
    } else if (isDown(VK.L)) {
        console.log("ok")
        // 进行格式化操作
        await Promise.all([
            toLineXML(base),
            toLineXML(mine),
            prepareDiffTool()
        ]);
    } else {
        // 进行格式化操作
        await Promise.all([
            formatXml(base),
            formatXml(mine),
            prepareDiffTool()
        ]);
    }

    // 生成比较用的命令行
    let diffCmd = getDiffCmd(base, mine, bname, yname);
    if (diffCmd) {
        // 记录最后一次比较的文件名（供另两个指令知道当前在比较的文件是什么）
        let oping = dirname(process.execPath) + "\\.oping.json";
        writeFileSync(oping, JSON.stringify([base, mine]));
        // 进行比较
        try {
            await execAsync(diffCmd);
        } catch (e) {
        }
        // 删除最后一次比较的文件名
        rmSync(oping, { force: true });
    }
}

// 开工
main();