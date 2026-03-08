/*global document, $, ui, setTimeout, Option*/

var tb = {
    str: function () {
        "use strict";

        return function () {
            var nd = document.createElement("span");
            nd.fmtSet = function (v) {
                nd.innerText = v;
            };
            return nd;
        };
    },
    num: function () {
        "use strict";

        return function () {
            var nd = document.createElement("span");
            nd.fmtSet = function (v) {
                nd.innerText = v;
            };
            return nd;
        };
    },
    html: function () {
        "use strict";

        return function () {
            var nd = document.createElement("span");
            nd.fmtSet = function (v) {
                nd.innerHTML = v;
            };
            return nd;
        };
    },
    stredit: function (changed) {
        "use strict";
        return function () {
            var rootNode = document.createElement("div"),
                nd = document.createElement("span"),
                tf = document.createElement("input"),
                id;
            tf.type = "text";

            rootNode.appendChild(nd);
            rootNode.appendChild(tf);
            $.visible(tf, false);

            nd.onclick = function () {
                if (ui.lock) {
                    return;
                }
                tf.value = tf._value;
                $.visible(nd, false);
                $.visible(tf, true);
                tf.focus();
            };

            tf.onchange = function () {
                tf.blur();
            };

            tf.onblur = function () {
                var value = tf.value;
                $.visible(tf, false);
                $.visible(nd, true);
                if (value !== tf._value) {
                    tf.value = tf._value;
                    changed(id, value);
                }
            };

            rootNode.fmtSet = function (v) {
                nd.innerHTML = v + ' <img src="img/edit.gif">';
                tf._value = v;
                tf.style.width = Math.max(60, nd.offsetWidth + 14) + "px";
            };
            rootNode.setID = function (nId) {
                id = nId;
            };
            return rootNode;
        };
    },
    dateeditquery: function (query, changed) {
        "use strict";

        return function () {
            var rootNode = document.createElement("div"),
                btn = document.createElement("input"),
                nd = document.createElement("span"),
                tf = document.createElement("input"),
                id;
            tf.type = "text";
            btn.type = "button";
            btn.value = "获取";
            btn.onclick = function () {
                query.call(btn, id);
            };
            rootNode.appendChild(btn);
            rootNode.appendChild(nd);
            rootNode.appendChild(tf);
            $.visible(btn, false);
            $.visible(tf, false);
            $.visible(nd, false);

            nd.onclick = function () {
                if (ui.lock) {
                    return;
                }
                tf.value = tf._value || $.getDetailTime(Date.now() / 1000);
                $.visible(nd, false);
                $.visible(tf, true);
                tf.focus();
            };

            tf.onchange = function () {
                tf.blur();
            };

            tf.onblur = function () {
                var value = tf.value, result;
                $.visible(tf, false);
                $.visible(nd, true);
                if (value !== tf._value) {
                    result = $.parseTimeValue(value);
                    if (!result) {
                        return;
                    }

                    tf.value = tf._value;
                    changed(id, result);
                }
            };

            rootNode.fmtSet = function (v) {
                var hasValue = v !== undefined, title;
                $.visible(tf, false);
                $.visible(nd, hasValue);
                $.visible(btn, !hasValue);
                if (hasValue) {
                    title = v === 0 ? "未设定" : $.getDetailTime(v);
                    nd.innerHTML = title + ' <img src="img/edit.gif">';
                    tf._value = v ? $.getDetailTime(v) : "";
                    tf.style.width = Math.max(60, nd.offsetWidth + 14) + "px";
                }
            };
            rootNode.setID = function (nId) {
                id = nId;
            };
            return rootNode;
        };
    },
    combo: function (obj, changed) {
        "use strict";
        return function () {
            var s = document.createElement("select"), key, opt, id;
            s.fmtSet = function (v) {
                s.value = v;
            };
            s.setID = function (nId) {
                id = nId;
            };
            for (key in obj) {
                if (obj.hasOwnProperty(key)) {
                    opt = new Option(key, obj[key]);
                    s.options.add(opt);
                }
            }

            if (changed) {
                s.onchange = function () {
                    changed(id, s.value);
                };
            }

            return s;
        };
    },
    list: function (list) {
        "use strict";
        return function () {
            var nd = document.createElement("span");
            nd.fmtSet = function (v) {
                nd.innerHTML = list[v];
            };
            return nd;
        };
    },
    check: function (changed) {
        "use strict";

        return function () {
            var box = document.createElement("input"), id;
            box.type = "checkbox";
            box.fmtSet = function (v) {
                box.checked = v;
            };
            box.setID = function (nId) {
                id = nId;
            };
            if (changed) {
                box.onchange = function () {
                    changed(id, box.checked);
                };
            }
            return box;
        };
    },
    checklist: function (obj, namePre, changed) {
        "use strict";
        var performChange = function (btns, id) {
            var list = [], i;
            for (i = 0; i < btns.length; ++i) {
                if (btns[i].checked) {
                    list.push(btns[i].value);
                }
            }
            changed(id, list);
        };

        return function () {
            var nd = document.createElement("div"), key, btns = [], btn, label, id;
            for (key in obj) {
                if (obj.hasOwnProperty(key)) {
                    btn = document.createElement("input");
                    btn.type = "checkbox";
                    btn.value = obj[key];
                    nd.appendChild(btn);
                    label = document.createElement("label");
                    label.htmlFor = btn.id;
                    label.innerText = key;
                    nd.appendChild(label);

                    if (changed) {
                        btn.onchange = function () {
                            performChange(btns, id);
                        };
                    }
                    btns.push(btn);
                }
            }
            nd.fmtSet = function (v) {
                var i;
                for (i = 0; i < btns.length; ++i) {
                    btns[i].checked = v.indexOf(parseInt(btns[i].value, 10)) !== -1;
                }
            };
            nd.setID = function (nId) {
                id = nId;
                btns.forEach(function (btn) {
                    btn.id = namePre + "_" + id + "_" + btn.value;
                });
            };
            return nd;
        };
    },
    ops: function (ops) {
        "use strict";

        return function () {
            var div = document.createElement("div"), op, btn, id, btns = [];

            for (op in ops) {
                if (ops.hasOwnProperty(op)) {
                    btn = document.createElement("input");
                    btn.type = "button";
                    btn.value = op;
                    if (ops[op].check) {
                        btn._check = ops[op].check;
                        btn._func = ops[op].run;
                    } else {
                        btn._func = ops[op];
                    }
                    btn.onclick = function () {
                        this._func.call(this, id);
                    };
                    btns.push(btn);
                    div.appendChild(btn);
                }
            }

            div.fmtSet = function () {
                return;
            };

            div.setID = function (nId) {
                id = nId;
                var i;
                for (i = 0; i < btns.length; ++i) {
                    if (btns[i]._check) {
                        $.visible(btns[i], btns[i]._check.call(btns[i], id));
                    }
                }
            };
            return div;
        };
    },
    dateStr: function () {
        "use strict";

        return function () {
            var nd = document.createElement("span");
            nd.fmtSet = function (v) {
                nd.innerText = $.getDetailTime(v);
            };
            return nd;
        };
    },
    dayIndexStr: function () {
        "use strict";

        return function () {
            var nd = document.createElement("span");
            nd.fmtSet = function (v) {
                nd.innerText = $.getDayIndexDate(v);
            };
            return nd;
        };
    },
    serverList: function () {
        "use strict";
        var sorter = function (a, b) {
            return b - a;
        };
        return function () {
            var nd = document.createElement("div"),
                tx = document.createElement("span"),
                cut = false,
                str = "",
                plus,
                updateStr = function () {
                    if (str.length > 30) {
                        tx.innerText = cut ? str.substr(0, 30) : str;
                        if (plus) {
                            $.visible(plus, true);
                        }
                    } else {
                        tx.innerText = str;
                        if (plus) {
                            $.visible(plus, false);
                        }
                    }
                };
            nd.fmtSet = function (v) {
                str = v.sort(sorter).join(",");
                updateStr();
            };
            nd.appendChild(tx);
            plus = $.makeExt(tx, function (opened) {
                cut = !opened;
                updateStr();
            }, false);
            return nd;
        };
    },
    createPager: function (pageChanged) {
        var dc = document.createElement.bind(document),
            root = dc("div"),
            first = dc("div"),
            prev = dc("div"),
            nd = document.createElement("div"),
            tf = document.createElement("input"),
            next = dc("div"),
            last = dc("div"),

            pageIdx = 0,
            pageCount = 0;

        root.appendChild(first);
        root.appendChild(prev);
        root.appendChild(nd);
        root.appendChild(tf);
        root.appendChild(next);
        root.appendChild(last);
        first.innerHTML = "<<";
        prev.innerHTML = "<";
        next.innerHTML = ">";
        last.innerHTML = ">>";
        nd.className = "pgiput";
        tf.className = "pgiput";
        tf.type = "text";
        nd.onclick = function () {
            tf.value = pageIdx + 1;
            $.visible(nd, false);
            $.visible(tf, true);
            tf.focus();
            tf.select();
        };
        tf.onchange = function () {
            tf.blur();
        };
        tf.onblur = function () {
            var num = parseInt(tf.value, 10);
            $.visible(tf, false);
            $.visible(nd, true);
            if (!isNaN(num) && num - 1 !== pageIdx) {
                pageChanged(num - 1);
            }
        };
        first.onclick = function () {
            if (pageIdx > 0) {
                pageIdx = 0;
                pageChanged(pageIdx);
            }
        };
        prev.onclick = function () {
            if (pageIdx > 0) {
                --pageIdx;
                pageChanged(pageIdx);
            }
        };
        last.onclick = function () {
            if (pageIdx < pageCount - 1) {
                pageIdx = pageCount - 1;
                pageChanged(pageIdx);
            }
        };
        next.onclick = function () {
            if (pageIdx < pageCount - 1) {
                ++pageIdx;
                pageChanged(pageIdx);
            }
        };

        $.visible(tf, false);
        root.setPage = function (idx, count) {
            count = Math.max(count, 0);
            idx = Math.max(0, Math.min(idx, count));

            pageIdx = idx;
            pageCount = count;

            first.className = pageIdx > 0 ? "pager pgon" : "pager pgoff";
            prev.className = pageIdx > 0 ? "pager pgon" : "pager pgoff";
            next.className = pageIdx < pageCount - 1 ? "pager pgon" : "pager pgoff";
            last.className = pageIdx < pageCount - 1 ? "pager pgon" : "pager pgoff";

            nd.innerHTML = (pageIdx + 1) + " / " + pageCount;
        };
        return root;
    },
    create: function (parent, config, options) {
        "use strict";

        // options
        options = options || {};
        options.pageSize = options.pageSize || 10;

        var obj = {},
            dc = document.createElement.bind(document),
            names = Object.keys(config).filter(function (str) {return !!config[str]; }),
            fmts = names.map(function (str) {
                return config[str];
            }),
            doUpdateView,
            updateFlag = false,
            updateView = function () {
                if (updateFlag) {
                    return;
                }
                updateFlag = true;
                setTimeout(doUpdateView, 0);
            },
            pager,
            datamap = {},
            idlist = [],
            pageIdx = 0,
            tmpsorter = options.sorter ? (Array.isArray(options.sorter) ? options.sorter : [options.sorter]) : [],
            sortCol = options.sorter && tmpsorter.map(function (ob) {return parseInt(Object.keys(ob)[0], 10); }),
            sortAsc = sortCol && sortCol.map(function (col, i) { return tmpsorter[i][col]; }),
            defaultDesc = sortCol && sortCol[0] === 0 && !sortAsc[0],
            pushSortCol,
            filterRunFn,
            filterFns = [],
            filterFno = {},
            updateSortFun,
            sortFn,
            columns = names.length,
            rowPool = [],
            rowView = [],
            createRow = function () {
                if (rowPool.length > 0) {
                    return rowPool.pop();
                }
                var row = dc("tr"), col, i;
                for (i = 0; i < columns; ++i) {
                    col = dc("td");
                    col.v = fmts[i]();
                    col.appendChild(col.v);
                    row.appendChild(col);
                }
                row.className = "rows";
                return row;
            },
            returnRow = function (row) {
                row.remove();
                rowPool.push(row);
            },
            table = dc("table"),
            thead = dc("thead"),
            tbody = dc("tbody"),
            tfoot = dc("tfoot"),
            textHeaders = [];

        obj.updateRow = function (id, items) {
            if (!datamap[id]) {
                idlist.push(id);
            }
            datamap[id] = items;
            updateView();
        };

        obj.setFilter = function (name, fn) {
            var oldFn = filterFno[name]
            if (oldFn === fn) {
                updateView();
                return;
            }
            if (oldFn) {
                filterFns.splice(filterFns.indexOf(oldFn), 1);
                delete filterFno[name];
            }

            if (fn) {
                filterFns.push(fn);
                filterFno[name] = fn;
            }
            updateView();
        };

        obj.clearFilters = function () {
            filterFno = {};
            filterFns = [];
            updateView();
        };

        obj.setPage = function (idx) {
            pageIdx = idx;
            updateView();
        };

        obj.deleteRow = function (id) {
            if (datamap[id]) {
                delete datamap[id];
                idlist.splice(idlist.indexOf(id), 1);
                updateView();
            }
        };

        obj.clearAll = function () {
            datamap = {};
            idlist = [];
            updateView();
        };

        filterRunFn = function (id) {
            var i;
            for (i = 0; i < filterFns.length; ++i) {
                if (!filterFns[i](id, datamap[id])) {
                    return false;
                }
            }
            return true;
        };

        doUpdateView = function () {
            updateFlag = false;

            if (sortFn) {
                idlist.sort(sortFn);
            }

            var showlist = filterFns.length > 0 ? idlist.filter(filterRunFn) : idlist,
                count = showlist.length,
                pageCount,
                pageStart,
                pageItemCount,
                i,
                idx,
                row,
                data,
                id,
                children,
                child;

            if (options.pageSize > 0) {
                pageCount = Math.ceil(count / options.pageSize);
                pageIdx = Math.max(0, Math.min(pageIdx, pageCount - 1));
                pageStart = pageIdx * options.pageSize;
                pageItemCount = Math.min(options.pageSize, count - pageStart);
            } else {
                pageCount = count ? 1 : 0;
                pageIdx = 0;
                pageStart = 0;
                pageItemCount = count;
            }

            if (pageItemCount > rowView.length) {
                for (idx = rowView.length; idx < pageItemCount; ++idx) {
                    row = createRow();
                    rowView.push(row);
                    table.appendChild(row);
                }
            } else if (pageItemCount < rowView.length) {
                for (idx = pageItemCount; idx < rowView.length; ++idx) {
                    returnRow(rowView[idx]);
                }
                rowView.splice(pageItemCount);
            }

            for (idx = 0; idx < pageItemCount; ++idx) {
                id = showlist[pageStart + idx];
                data = datamap[id];
                row = rowView[idx];
                row._id = id;
                children = row.children;
                for (i = 0; i < columns; ++i) {
                    child = children[i];
                    if (child.v.setID) {
                        child.v.setID(id);
                    }
                    child.v.fmtSet(data[i]);
                }
            }

            if (pager) {
                pager.setPage(pageIdx, pageCount);
                $.visible(tfoot, pageCount > 1);
            }
        };
        pushSortCol = function (col) {
            var idx = sortCol.indexOf(col);
            if (idx === 0) {
                sortAsc[0] = !sortAsc[0];
            } else if (idx !== -1) {
                sortCol.splice(idx, 1);
                sortAsc.splice(idx, 1);
                sortCol.unshift(col);
                sortAsc.unshift(true);
            } else if (sortCol.length >= 3) {
                sortCol.pop();
                sortAsc.pop();
                sortCol.unshift(col);
                sortAsc.unshift(true);
            } else {
                sortCol.unshift(col);
                sortAsc.unshift(true);
            }
            updateSortFun();
            updateView();
        };
        updateSortFun = function () {
            if (!sortCol) {
                return;
            }

            var sortstm = sortCol.map(function (col, i) {
                return "if(d1[" + col + "]!==d2[" + col + "]) return d1[" + col + "]" + (sortAsc[i] ? ">" : "<") + "d2[" + col + "]?1:-1;";
            }), idx;
            if (sortCol.indexOf("0") === -1) {
                sortstm.push("return d1[0]" + (defaultDesc ? "<" : ">") + "d2[0]?1:-1;");
            }
            sortFn = eval([
                "sortFn = function(id1, id2){",
                "var d1=datamap[id1], d2=datamap[id2];"
            ].concat(sortstm).concat([
                "}"
            ]).join(""));

            for (idx = 0; idx < textHeaders.length; ++idx) {
                textHeaders[idx].textContent = names[idx];
            }
            textHeaders[sortCol[0]].textContent += sortAsc[0] ? "↑" : "↓";
        };

        obj.root = function () {
            return table;
        };

        // uiinit
        table.appendChild(thead);
        table.appendChild(tbody);
        (function () {
            var tr = dc("tr"), th, i, text;
            thead.appendChild(tr);
            for (i = 0; i < names.length; ++i) {
                th = dc("th");
                if (sortCol && options.clickSort !== false) {
                    th.className = "tbth";
                    th.onclick = pushSortCol.bind(null, i);
                }
                text = document.createTextNode(names[i]);
                textHeaders.push(text);
                th.appendChild(text);
                tr.appendChild(th);
            }
        }());
        // pager
        (function () {
            if (options.pageSize < 0) {
                return;
            }
            pager = tb.createPager(obj.setPage);
            var tr = dc("tr"),
                td = dc("td");
            td.colSpan = names.length.toString();
            td.appendChild(pager);
            tr.appendChild(td);
            tfoot.appendChild(tr);
            $.visible(tfoot, false);
            table.appendChild(tfoot);
        }());
        parent.appendChild(table);

        updateSortFun();
        updateView();

        return obj;
    }
};
