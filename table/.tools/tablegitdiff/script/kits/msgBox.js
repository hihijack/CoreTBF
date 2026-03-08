const { exec } = require("child_process")
exports.msgBox = function (msg = "提示内容", title = "提示", duration=-1) {
    exec(`mshta "javascript:var sh=new ActiveXObject("WScript.Shell"); sh.Popup("${msg}", ${duration}, "${title}", 16 );close()"`);
};