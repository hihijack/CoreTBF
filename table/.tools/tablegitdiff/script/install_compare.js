// 库引入
const { setSZ } = require("./kits/winReg");
const { dirname } = require("path");
const { REG_PATH } = require("./kits/tortoiseGitHelper");
const { execSync } = require("child_process");

const TOOL_DIR = dirname(process.execPath)

async function main() {
    // console.log("设置 .jztb 文件关联");
    // execSync(`assoc .jztb=jztablefile&& ftype jztablefile="${TOOL_DIR}\\node16.exe" "${TOOL_DIR}\\script\\open.js" "%1"`)
    console.log("设置 .jztab 比较工具:", await setSZ(REG_PATH.DIFF_TOOLS, ".jztb", `"${TOOL_DIR}\\node16.exe" "${TOOL_DIR}\\script\\diff.js" %base %mine %bname %yname`));
    console.log("设置 .jztab 合并工具:", await setSZ(REG_PATH.MERGE_TOOLS, ".jztb", `"${TOOL_DIR}\\node16.exe" "${TOOL_DIR}\\script\\merge.js" %merged %theirs %mine %base %mname %tname %yname %bname`));
    console.log("设置 .xml 比较工具:", await setSZ(REG_PATH.DIFF_TOOLS, ".xml", `"${TOOL_DIR}\\node16.exe" "${TOOL_DIR}\\script\\diff.js" %base %mine %bname %yname`));
    console.log("设置 .xml 合并工具:", await setSZ(REG_PATH.MERGE_TOOLS, ".xml", `"${TOOL_DIR}\\node16.exe" "${TOOL_DIR}\\script\\merge.js" %merged %theirs %mine %base %mname %tname %yname %bname`));
}

main();