// 库引入
const { deleteSZ } = require("./kits/winReg");
const { REG_PATH } = require("./kits/tortoiseGitHelper");
const { execSync } = require("child_process");

async function main() {
    console.log("移除.jztb比较工具:", await deleteSZ(REG_PATH.DIFF_TOOLS, ".jztb"));
    console.log("移除.jztb合并工具:", await deleteSZ(REG_PATH.MERGE_TOOLS, ".jztb"));
    console.log("移除.xml比较工具:", await deleteSZ(REG_PATH.DIFF_TOOLS, ".xml"));
    console.log("移除.xml合并工具:", await deleteSZ(REG_PATH.MERGE_TOOLS, ".xml"));
}

main();