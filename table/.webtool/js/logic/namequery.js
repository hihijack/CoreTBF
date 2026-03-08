/*global tb, $, BaseInfo, alert,makePy,_Item,_Card,_Equipment,_YuanShen, cons, ui*/

var nameQuery = (function () {
    "use strict";

    var obj = {};

    obj.ui_init = function () {
        var tf = $("dmQuery"),
            info = $("dmQret"),
            tbs = $("dmTbs"),
            type = {},
            pycache = {},
            value = "",
            filterFn,
            somefun,
            joinTb,
            tbInfo;

        _NameTypes.forEach(function (typeName, i){
           type[i] = typeName;
        });

        somefun = function (v) {
            return v.indexOf(value) !== -1;
        };
        filterFn = function (id) {
            if (value === "") {
                return true;
            }
            return pycache[id].some(somefun);
        };

        tbInfo = tb.create(info, {
            "ID": tb.str(),
            "名字": tb.str(),
            "来源表": tb.list(type)
        }, {pageSize: 12, sorter: {0: true}});

        tf.onkeyup = function () {
            value = $.trimStr(tf.value).toUpperCase();
            tbInfo.setFilter("py", filterFn);
        };

        joinTb = function (type, tb) {
            var name, id, key, spell;
            for (name in tb) {
                id = tb[name];
                key = type + "_" + id;
                spell = makePy(name).concat(name);
                pycache[key] = spell;
                tbInfo.updateRow(key, [id, name, type]);
            }
        };

        _NameTypes.forEach(function (typeName, i){
            joinTb(i, _Names[typeName]);
        });

        tbs.innerHTML = "支持查询的表：" + _NameTypes.join(",");
    };

    return obj;
}());