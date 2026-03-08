const { formatXml } = require("./kits/fmtXML");

try {
    require("../.oping.json").forEach(formatXml)
} catch (e) { }