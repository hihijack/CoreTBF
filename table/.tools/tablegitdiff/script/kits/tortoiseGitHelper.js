// by shanggjm@jzyx.com
// TortoiseGit工具路径获取
// 使用REG命令进行操作
const { getSZ } = require("./winReg");

/**@type {string} 差异工具路径，使用前先preprare */
let diffTool = null;
/**@type {string} 差异工具路径，使用前先preprare */
let mergeTool = null;

/**
 * 注册表路径
 */
const REG_PATH = {
    /** TortoiseGit的注册表路径 */
    APP: "HKEY_CURRENT_USER\\Software\\TortoiseGit",
    /** TortoiseGit比较工具的注册表路径 */
    DIFF_TOOLS: "HKEY_CURRENT_USER\\Software\\TortoiseGit\\DiffTools",
    /** TortoiseGit合并工具的注册表路径 */
    MERGE_TOOLS: "HKEY_CURRENT_USER\\Software\\TortoiseGit\\MergeTools",
}

exports.REG_PATH = REG_PATH;

/**
 * 使用默认比较工具时，用这个函数获取
 */
async function getDefaultDiffTools(args) {
    // 直接借助现有的 .dll 类型的比较配置，来得到默认比较工具的路径
    let dllCfg = await getSZ(REG_PATH.DIFF_TOOLS, ".dll");
    if (!dllCfg) {
        return null;
    }

    let regRet = /wscript.exe \"([^$]+)\\Diff-Scripts/.exec(dllCfg);
    if (regRet) {
        return `"${regRet[1]}\\bin\\TortoiseGitMerge.exe" ${args}`;
    }
    return null;
}

/**
 * 准备比较工具相关路径信息
 */
exports.prepareDiffTool = async function () {
    try {
        let diff = await getSZ(REG_PATH.APP, "diff");
        // 没有这个字段，或是注释掉了，则用它开头
        if (!diff || diff.startsWith("#")) {
            diffTool = await getDefaultDiffTools("/base:%base /mine:%mine");
        } else {
            diffTool = diff;
            if (diffTool.indexOf("%base") === -1) {
                diffTool += " %base %mine"
            }
        }
    } catch (e) {
        console.error(e);
    }
}

/**
 * 生成比较文件的命令行
 * @param {string} mine 
 * @param {string} theirs
 * @returns {string|null}
 */
exports.getDiffCmd = function (base, mine, bname, yname) {
    if (!diffTool) return null;
    let param = { base, mine, bname, yname };
    return diffTool.replace(/%(base|mine|bname|yname)/g, (_, str) => `"${param[str]}"`);
}

/**
 * 准备合并工具相关路径信息
 */
exports.prepareMergeTool = async function () {
    try {
        let merge = await getSZ(REG_PATH.APP, "merge");
        // 没有这个字段，或是注释掉了，则用它开头
        if (!merge || merge.startsWith("#")) {
            mergeTool = await getDefaultDiffTools("/mine:%mine /theirs:%theirs /base:%base /merged:%merged /basename:%bname /theirsname:%tname /minename:%yname /mergedname:%mname");
        } else {
            mergeTool = merge;
            if (mergeTool.indexOf("%base") === -1) {
                mergeTool += " %mine %theirs %base %merged /title1=%yname /title2=%tname /title3=%bname /title4=%mname"
            }
        }
    } catch (e) {
        console.error(e);
    }
}

/**
 * 生成合并用的命令行
 * @param {string} merged
 * @param {string} theirs
 * @param {string} mine 
 * @param {string} base
 * @returns {string|null}
 */
exports.getMergeCmd = function (merged, theirs, mine, base, mname, tname, yname, bname) {
    if (!mergeTool) return null;
    let param = { merged, theirs, mine, base, mname, tname, yname, bname };
    return mergeTool.replace(/%(merged|theirs|mine|base|mname|tname|yname|bname)/g, (_, str) => `"${param[str]}"`);
}
