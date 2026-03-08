// by shanggjm@jzyx.com
// win32注册表读写函数
// 使用REG命令进行操作
const { promisify } = require("util");
const { exec } = require("child_process");
const execAsync = promisify(exec);

/**
 * 读取文本数据
 * @param {string} regPath 
 * @param {string} key 
 * @returns {Promise<string|null>}
 */
exports.getSZ = async function (regPath, key) {
    try {
        let ret = await execAsync(`reg query "${regPath}" /v "${key}"`);
        for (let line of ret.stdout.split(/[\r\n]+/)) {
            let regRet = /    \S+\s+\S+\s+([^$]+)/.exec(line);
            if (regRet) {
                return regRet[1];
            }
        }
    } catch (e) {
        // console.error(e)
    }
    return null;
}

/**
 * 设置文本数据
 * @param {string} regPath 
 * @param {string} key 
 * @returns {Promise<string|null>}
 */
exports.setSZ = async function (regPath, key, str) {
    try {
        await execAsync(`reg add "${regPath}" /f /v "${key}" /t REG_SZ /d "${str.replace(/"/g, "\\\"")}"`);
        return true;
    } catch (e) {
        console.error(e)
    }
    return false;
}
/**
 * 删除文本数据
 * @param {string} regPath 
 * @param {string} key 
 * @returns {Promise<string|null>}
 */
exports.deleteSZ = async function (regPath, key) {
    try {
        await execAsync(`reg delete "${regPath}" /f /v "${key}"`);
        return true;
    } catch (e) {
        console.error(e)
    }
    return false;
}