.pragma library

var DEFAULT_ORDER = ["tray", "record", "focus", "mirror", "btdevices", "volume", "battery", "bluetooth", "wifi", "keyboard", "spotlight", "controlcenter", "ai", "clock"]

var DEFAULT_HIDDEN = ["focus", "mirror", "keyboard"]

function isKnown(id) {
    return DEFAULT_ORDER.indexOf(id) !== -1 || (id.indexOf("qc:") === 0 && id.length > 3)
}

function toArray(x) {
    var out = []
    if (x === null || x === undefined || typeof x === "string" || typeof x.length !== "number") return out
    for (var i = 0; i < x.length; i++) out.push(String(x[i]))
    return out
}

function normalize(order) {
    var out = []
    var src = toArray(order)
    for (var i = 0; i < src.length; i++) {
        var id = String(src[i])
        if (isKnown(id) && out.indexOf(id) === -1) out.push(id)
    }
    for (var j = 0; j < DEFAULT_ORDER.length; j++) {
        if (out.indexOf(DEFAULT_ORDER[j]) === -1) out.push(DEFAULT_ORDER[j])
    }
    return out
}

function visibleOrder(order, hidden) {
    var h = toArray(hidden)
    return normalize(order).filter(function (id) { return h.indexOf(id) === -1 })
}

function move(order, id, delta) {
    var list = normalize(order)
    var i = list.indexOf(id)
    if (i === -1) return list
    var j = Math.max(0, Math.min(list.length - 1, i + delta))
    if (i === j) return list
    list.splice(i, 1)
    list.splice(j, 0, id)
    return list
}

function toggleHidden(hidden, id, hide) {
    var list = toArray(hidden).filter(function (x) { return x !== id })
    if (hide) list.push(id)
    return list
}

function isHidden(hidden, id) {
    return toArray(hidden).indexOf(id) !== -1
}

function addId(order, id) {
    var list = normalize(order)
    if (list.indexOf(id) === -1 && isKnown(id)) list.push(id)
    return list
}

function removeId(order, id) {
    return normalize(order).filter(function (x) { return x !== id })
}
