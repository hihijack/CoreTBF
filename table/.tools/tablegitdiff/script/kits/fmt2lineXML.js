// by shanggjm@jzyx.com
// 格式化配置表文件,每条记录为一行
// 使用ExcelXmlTool.exe进行操作

const { chmod, stat, readFile, fstat, writeFile } = require("fs");
const { promisify } = require("util");
const { exec } = require("child_process");
const { dirname } = require("path");
const execAsync = promisify(exec);
const chmodAsync = promisify(chmod);
const statAsync = promisify(stat);
const readFileAsync = promisify(readFile);
const writeFileAsync = promisify(writeFile);

/** 工具所在路径 */
const EXCEL_XML_TOOL = dirname(process.execPath) + "\\tools\\XMLFmtor.exe"

/**
 * 格式化 xml 配置文件
 * 如果文件只读，会先把只读标记去掉，简化后再还原回去
 * @param {string} xmlFile 
 */
exports.toLineXML = async function (xmlFile) {
    let lastMode = null;
    let stat = await statAsync(xmlFile);
    try {
        if ((stat.mode & 0666) !== 0666) { // 没有写权限
            lastMode = stat.mode & 0777;
            await chmodAsync(xmlFile, 0666)
        }
        await execAsync(`"${EXCEL_XML_TOOL}" ${xmlFile}`)

        let FMT_TAG = "<!--Formated-->"
        let strs = (await readFileAsync(xmlFile, "utf-8")).split(/\r?\n/);
        if (!strs[0].endsWith(FMT_TAG)) {
            throw("no format yet!!");
        }
        strs[0] = strs[0].slice(0, -FMT_TAG.length)
        let newStrs = [];
        let inRow = false;
        let rowData = [];
        for (let str of strs) {
            if (inRow) {
                rowData.push(str.trimStart());
                if (str.endsWith("</Row>")) {
                    newStrs.push(rowData.join(" "));
                    rowData.length = 0;
                    inRow = false;
                }
                continue;
            } else if (str.startsWith("   <Row />")) {
                str = str.replace("<Row />", ()=>(newStrs.push("   <Row />"),""));
            }
            if(str.startsWith("   <Row")) {
                rowData.push(str);
                inRow = true;
                if (str.endsWith("</Row>")) {
                    newStrs.push(rowData.join(" "));
                    rowData.length = 0;
                    inRow = false;
                }
            } else if (str !== "   ") {
                newStrs.push(str);
            }
        }
        await writeFileAsync(xmlFile, newStrs.join("\r\n"));
    } catch (e) {
    }
    if (lastMode !== null) {
        await chmodAsync(xmlFile, lastMode)
    }
}
