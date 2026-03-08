/*global document, md5, alert, prompt*/

var $ = function (id) {
    "use strict";
    return (typeof id === "string") ? document.getElementById(id) : id;
};
$.v = function (id) {
    "use strict";
    return $(id).value;
};
$.vi = function (id) {
    "use strict";
    return parseInt($(id).value || "0", 10);
};
$.trimStr = function (str) {
    "use strict";
    return str.replace(/(^\s*)|(\s*$)/g, "");
};
$.visible = function (id, visible) {
    "use strict";
    if (typeof id === "string") {
        $(id).style.display = visible ? "" : "none";
    } else {
        id.style.display = visible ? "" : "none";
    }
};
$.vHide = function (id) {
    "use strict";
    $.visible(id, false);
};
$.setTip = function (str) {
    "use strict";
    $("tip").innerHTML = str || "";
};
$.setVerbose = function (str) {
    "use strict";
    $("verbose").innerHTML = str || "";
};
$.query = function (method, param, cb) {
    "use strict";
    $.setTip();
    var xhrObj = new XMLHttpRequest();
    $.setVerbose("/control?" + "method=" + method + "&json=" + JSON.stringify(param));

    xhrObj.open("POST", "/control");
    xhrObj.responseType = "json";
    xhrObj.setRequestHeader("Content-Type", "application/x-www-form-urlencoded");
    xhrObj.onreadystatechange = function () {
        if (xhrObj.readyState === 4) {
            if (xhrObj.status === 200) {
                $.setTip(JSON.stringify(xhrObj.response));
                if (cb) {
                    cb(0, xhrObj.response);
                }
                return;
            }
            if (xhrObj.status === 404) {
                $.setTip("error:404");
                if (cb) {
                    cb(404);
                }
            }
        }
    };

    xhrObj.onerror = function () {
        $.setTip("error:other");
        if (cb) {
            cb(-1);
        }
    };
    xhrObj.send("method=" + method + "&json=" + JSON.stringify(param));
};

$.commonInitData = function (data, fnuList) {
    "use strict";
    var lists = [], i, fnu;
    for (i = 0; i < fnuList.length; ++i) {
        lists[i] = [];
        fnu = fnuList[i];
        if (data[fnu[0]]) {
            lists[i] = data[fnu[0]].map(Function.prototype.apply.bind(fnu[1], null));
        }
    }
    for (i = 0; i < fnuList.length; ++i) {
        fnu = fnuList[i];
        lists[i].forEach(fnu[2]);
    }
};

(function () {
    "use strict";

    var parseDNum = function (v) {
        return v < 10 ? ("0" + v) : v;
    };

    $.getDetailTime = function (sec) {
        var date = new Date(sec * 1000);
        return date.getFullYear() + "/" + parseDNum(date.getMonth() + 1) + "/" + parseDNum(date.getDate()) + " " + parseDNum(date.getHours()) + ":" + parseDNum(date.getMinutes());
    };

    $.getDetailDate = function (sec) {
        var date = new Date(sec * 1000);
        return date.getFullYear() + "/" + parseDNum(date.getMonth() + 1) + "/" + parseDNum(date.getDate());
    };

    $.getDayIndex = function (sec) {
        return Math.floor((sec + 28800 + 86400) / 86400);
    };
    $.getDayIndexDate = function (dayIndex) {
        var sec = dayIndex * 86400 - 86400 - 28800,
            date = new Date(sec * 1000);
        return date.getFullYear() + "/" + parseDNum(date.getMonth() + 1) + "/" + parseDNum(date.getDate());
    };
}());

$.ensureList = function (list) {
    "use strict";

    var ret, i;
    if ((typeof list) === 'string') {
        ret = [];
        for (i = 0; i < list.length; ++i) {
            ret.push(list.charCodeAt(i));
        }
        return ret;
    }
    return list;
};

$.parseTimeValue = function (value) {
    "use strict";

    var result = Date.parse(value);
    if (!result || $.getDetailTime(result / 1000) !== value) {
        alert("时间格式有误！格式为： yyyy/mm/dd hh:MM");
        return 0;
    }

    return result / 1000;
};
$.parseDateValue = function (value) {
    "use strict";

    var result = Date.parse(value);
    if (!result || $.getDetailDate(result / 1000) !== value) {
        alert("日期格式有误！格式为： yyyy/mm/dd");
        return;
    }

    return result;
};
$.parseDayIndex = function (value) {
    "use strict";
    var result = Date.parse(value);
    if (!result || $.getDayIndexDate($.getDayIndex(result / 1000)) !== value) {
        alert("日期格式有误！格式为： yyyy/mm/dd");
        return;
    }
    return $.getDayIndex(result / 1000);
};
$.makeName = function (obj, def) {
    "use strict";
    return obj ? "[" + obj.id + "]" + obj.name : def;
};
$.makePwdTf = function (id) {
    "use strict";
    var tf = $(id);
    tf.onfocus = function () {
        tf.value = "";
    };
    tf.onblur = function () {
        tf.value = tf.value ? md5(tf.value) : tf.value;
    };
    tf.onchange = function () {
        tf.blur();
    };
};
$.makeExt = function (node, content, initOpen) {
    "use strict";
    var div = document.createElement("div");
    div.onclick = function () {
        div.opened = !div.opened;
        if (typeof content === "function") {
            content(div.opened);
        } else {
            $.visible(content, div.opened);
        }
        div.className = "plus_minus_click " + (div.opened ? "btn_minus" : "btn_plus");
    };
    div.opened = !initOpen;
    div.onclick();
    node.parentNode.insertBefore(div, node);
    node.close = function () {
        if (div.opened) {
            div.onclick();
        }
    };
    node.open = function () {
        if (!div.opened) {
            div.onclick();
        }
    };
    return div;
};

(function () {
    "use strict";
    var tmpParams,
        mapFun = function (src, n) {
            var index = parseInt(n, 10);
            if (index < tmpParams.length) {
                return tmpParams[index];
            }
            return src;
        };

    $.format = function (str, params) {
        if (params !== undefined) {
            tmpParams = params;
            str = str.replace(/\{(\d+)\}/g, mapFun);
            tmpParams = undefined;
        }
        return str;
    };
}());
