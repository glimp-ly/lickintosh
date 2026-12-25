pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "EmojiData.js" as Data

Singleton {
    id: root

    readonly property var all: Data.list()

    function search(query, limit) {
        var q = String(query || "").trim().toLowerCase()
        var max = limit && limit > 0 ? limit : 60
        var out = []
        var src = root.all
        for (var i = 0; i < src.length && out.length < max; i++) {
            var row = src[i]
            if (q === "" || row[1].indexOf(q) !== -1 || row[2].indexOf(q) !== -1) {
                out.push(row)
            }
        }
        return out
    }

    function cdnUrl(emoji) {
        if (!emoji || emoji === "") return ""
        var codes = []
        var s = String(emoji)
        for (var i = 0; i < s.length; i++) {
            var hi = s.charCodeAt(i)
            var cp = hi
            if (hi >= 0xD800 && hi <= 0xDBFF && i + 1 < s.length) {
                var lo = s.charCodeAt(i + 1)
                if (lo >= 0xDC00 && lo <= 0xDFFF) {
                    cp = ((hi - 0xD800) << 10) + (lo - 0xDC00) + 0x10000
                    i++
                }
            }
            if (cp === 0xFE0F) continue
            codes.push(cp.toString(16))
        }
        return "https://cdn.jsdelivr.net/npm/emoji-datasource-apple@15.1.2/img/apple/64/" + codes.join("-") + ".png"
    }
}
