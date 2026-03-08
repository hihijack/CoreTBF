const {execSync } = require("child_process");
const { dirname } = require("path");

let e = dirname(process.execPath) + "\\tools\\windows-trash.exe";
exports.sendToTrash = function (paths) {
    let args = paths.join(" ")
    execSync(e + " " + args, { windowsHide: true });
}