const { toLineXML } = require("./kits/fmt2lineXML");

try {
    require("../.oping.json").forEach(toLineXML)
} catch (e) { }