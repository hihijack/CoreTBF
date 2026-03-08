// 库引入
const {exec, execSync} = require("child_process");
const {formatXml} = require("./kits/fmtXML");
const {existsSync, openSync, statSync, closeSync, copyFileSync, chmodSync, rmSync, mkdirSync} = require("fs");
const {dirname, basename, extname} = require("path");
const {msgBox} = require("./kits/msgBox");
const {sendToTrash} = require("./kits/recycleBin");
const util = require('util');
const execAsync = util.promisify(require('child_process').exec);
const fs = require('fs');

/** Cache目录 */
const ROOT_CACHE_DIR = dirname(process.execPath) + "\\.cache\\"
/** 缓存 xml 文件的目录 */
let CACHE_DIR = ""

/**
 * 展示消息并使用指定的退出码退出
 * @param {number} exitCode
 * @param {string} msg
 */
async function msgAndExit(exitCode, msg, time = 1000) {
    console.log(msg);
    await sleep(time);
    // process.exit(exitCode);
}

/**
 * 延时指令时间
 * @param {number} ms - 时间（毫秒)
 * @returns {Promise.<void>}
 */
function sleep(ms) {
    return new Promise(cb => setTimeout(cb, ms));
}

function checkFileWritableSync(file) {
    try {
        closeSync(openSync(file, "r+"))
        return true;
    } catch (e) {
        return false;
    }
}

/**
 * 检查文件是否有可写权限
 * @param {string} file - 文件时间
 * @returns {number}
 */
let condition = true

async function checkFileWritable(file) {
    try {
        closeSync(openSync(file, "r+"));
        await sleep(10);
        condition = true;
    } catch (e) {
        await sleep(10);
        condition = false;
    }
}

function bakFileName(file) {
    let ext = extname(file);
    return file.slice(0, -ext.length) + "_bak" + ext;
}

//通过文件大小分档，等待不同时间
async function waiting(size) {
    if (size > 5) {
        await sleep(3000);
    } else if (size > 2) {
        await sleep(2500);
    } else if (size > 1) {
        await sleep(1500);
    } else {
        await sleep(500);
    }
}

/**
 * 获取文件的最后修改时间
 * @param {string} file - 文件时间
 * @returns {number}
 */
function getLastMTime(file) {
    return statSync(file).mtime.getTime();
}

function getTableDir(fullPath) {
    // 查找 'table/' 在路径中的起始位置
    const index = fullPath.indexOf('table');
    if (index !== -1) {
        // 截取从开始到 'int/table/' 结束的部分路径
        return fullPath.slice(0, index + 'table'.length);
    }
    return null;
}

async function main() {
    /** 源文件 */
    let srcFile = process.argv[2];
    let tableRootDir = getTableDir(srcFile);
    CACHE_DIR = tableRootDir + "\\.tools\\tablegitdiff\\.cache\\.temp\\";

    /** 源文件名 */
    let baseName = basename(srcFile);
    console.log("==============本界面不要手动关闭==================")

    console.log(`正在打开 ${baseName} ...`);

    /** 源文件的读写标记 */
    let srcMode = statSync(srcFile).mode;
    if ((srcMode & 0666) != 0666) { // 这里表示源文件目前是只读状态
        return msgAndExit(0, "打开失败，请检查该表是否已打开或是未正常关闭！\n若是未正常关闭，请手动在该表文件属性中去除【只读】前面的打钩再重试", 3000);
    }
    /**
     * 创建缓存临时文件夹
     */
    if (!existsSync(ROOT_CACHE_DIR)) {
        mkdirSync(ROOT_CACHE_DIR);
    }

    if (!existsSync(CACHE_DIR)) {
        mkdirSync(CACHE_DIR);
    }
    /** 对应的缓存文件 */
    let cacheFile = CACHE_DIR + baseName + ".xml";
    checkFileWritable(cacheFile);
    if (existsSync(cacheFile) && !condition) { // 缓存文件已存在并不可写（已被其他进程占用）
        // 这里是否考虑，如果因为没有正常关闭，导致的缓存文件没清理，再次打开时，是否将原来的文件改个名当备份？
        return msgAndExit(0, "已打开同名的表格，请检查后重试！", 3000);
    }

    try {
        // 复制文件到缓存目录下
        copyFileSync(srcFile, cacheFile);

        //创建文本信息文件
        fs.writeFile(CACHE_DIR + baseName + ".txt", srcFile, function (err) {
            if (err) {
                console.log(err);
            } else {
                console.log('写入成功');
            }
        });

    } catch (e) {
        return msgAndExit(0, "表格拷贝失败，请重试", 3000);
    }

    let size = 0
    try {
        let stats = statSync(cacheFile);
        size = stats.size / (1024 * 1024);
        ;
    } catch (err) {
        size = 0;
    }

    /** 缓存文件的最后修改时间 */
    let lastMTime = getLastMTime(cacheFile);
    /** 源文件的最后修改时间 */
    let lastSrcMTime = getLastMTime(srcFile);
    /** 备份模式！ */
    let bakMode = false;

    // 把源文件改为只读
    chmodSync(srcFile, 0444);

    // 异步执行打开指令
    execAsync(cacheFile, {windowsHide: true}, err => {
        if (err) {
            chmodSync(srcFile, srcMode);
            return msgAndExit(0, `无法打开该表，是检查是否有某个表格处于输入状态！${err}, ${cacheFile}`);
        }
    });

    // 这里先确定文件被打开（有时打开比较久）
    while (condition) {
        //通过文件大小分档，等待不同时间
        await waiting(size);
        await checkFileWritable(cacheFile);
    }

    console.log(`成功打开 ${baseName} !`);
    condition = false;
    // 在文件打开期间，每2秒检查文件是否变化，有变化就处理一下
    while (!condition) {
        await sleep(1000);
        try {
            if (!bakMode) {
                let srcMTime = getLastMTime(srcFile);
                if (lastSrcMTime !== srcMTime) {
                    console.log(`${baseName} 已失效!本文件后续保存将保存在 ${bakFileName(srcFile)} 中!`);
                    msgBox(`文件【${baseName}】已失效，请重新打开文件。此次保存内容将被放入回收站!!!`);
                    bakMode = true;
                }
            }
            let mTime = getLastMTime(cacheFile);
            if (mTime != lastMTime) {
                if (!bakMode) {
                    // 文件有变，先把源文件只读状态改回去，复制、格式化后再改只读
                    chmodSync(srcFile, srcMode);
                    copyFileSync(cacheFile, srcFile);
                    await formatXml(srcFile);
                    chmodSync(srcFile, 0444);
                    lastSrcMTime = getLastMTime(srcFile);
                    console.log(`检测到文件变化 ${baseName} !`);
                } else {
                    let bakFile = bakFileName(srcFile);
                    copyFileSync(cacheFile, bakFile);
                    await formatXml(bakFile);

                    console.log(`${baseName} 已失效!本文件后续保存将保存在 ${bakFileName(srcFile)} 中!`);
                    msgBox(`文件【${baseName}】已失效，请重新打开文件。此次保存内容将被放入回收站!!!`);
                }
                lastMTime = mTime;
            }
            await checkFileWritable(cacheFile);
            if (condition) {
                //通过文件大小分档，等待不同时间
                await waiting(size);
                await checkFileWritable(cacheFile);
            }
        } catch (e) {
            msgBox(`update listen error: ${e}`);
        }

    }
    // 文件关闭后，还原文件的读写标记
    chmodSync(srcFile, srcMode);
    // 如果关闭时还有保存，在这里处理
    if (getLastMTime(cacheFile) != lastMTime) {
        if (!bakMode) {
            let srcMTime = getLastMTime(srcFile);
            if (lastSrcMTime !== srcMTime) {
                console.log(`${baseName} 已失效!本文件后续保存将保存在 ${bakFileName(srcFile)} 中!`);
                msgBox(`文件【${baseName}】已失效，请重新打开文件。此次保存内容将被放入回收站!!!`);
                bakMode = true;
            }
        }

        let fileName = bakMode ? bakFileName(srcFile) : srcFile;
        try {
            copyFileSync(cacheFile, fileName);
            await formatXml(fileName);
        } catch (e) {
            msgBox(`close listen error: ${e}`);
        }
    }
    try {
        // 删除缓存文件，这步可以考虑是否不要，万一编辑出问题，这里面还有
        rmSync(cacheFile);
        console.log(`删除缓存文件！`);
        // 将备份文件移到回收站
        if (bakMode) {
            sendToTrash([bakFileName(srcFile)]);
        }
    } catch (e) {
        msgBox(`delete listen error: ${e}`);
    }

    await msgAndExit(0, "表格已关闭");
    process.exit(0);
}

main();
