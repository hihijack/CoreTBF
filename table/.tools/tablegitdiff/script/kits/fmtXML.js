// by shanggjm@jzyx.com
// 格式化配置表文件
// 使用ExcelXmlTool.exe进行操作

const { chmod, stat } = require("fs");
const { promisify } = require("util");
const { exec } = require("child_process");
const { dirname } = require("path");
const execAsync = promisify(exec);
const chmodAsync = promisify(chmod);
const statAsync = promisify(stat);

/** 工具所在路径 */
const EXCEL_XML_TOOL = dirname(process.execPath) + "\\tools\\XMLFmtor.exe" 
//const EXCEL_XML_TOOL = "D:\\UnityProject\\XMLFmtor\\Product\\XMLFmtor.exe"

/**
 * 格式化 xml 配置文件
 * 如果文件只读，会先把只读标记去掉，简化后再还原回去
 * @param {string} xmlFile 
 */
exports.formatXml = async function (xmlFile) {
    let lastMode = null;
    let stat = await statAsync(xmlFile);
    try {
        if ((stat.mode & 0666) !== 0666) { // 没有写权限
            lastMode = stat.mode & 0777;
            await chmodAsync(xmlFile, 0666)
        }
        await execAsync(`"${EXCEL_XML_TOOL}" ${xmlFile}`)
    } catch (e) {
        if (e.code !== 1) {  // 1是需要格式化，并格式化成功
            console.log(e);
        }
    }
    if (lastMode !== null) {
        await chmodAsync(xmlFile, lastMode)
    }
}
