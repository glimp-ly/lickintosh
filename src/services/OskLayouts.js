.pragma library


const defaultLayout = "English (US)";
const byName = {
    "English (US)": {
        name_short: "US",
        description: "QWERTY - Full",
        comment: "Like physical keyboard",
        keys: [
            [
                { keytype: "normal", label: "Esc", shape: "fn", keycode: 1 },
                { keytype: "normal", label: "F1", shape: "fn", keycode: 59 },
                { keytype: "normal", label: "F2", shape: "fn", keycode: 60 },
                { keytype: "normal", label: "F3", shape: "fn", keycode: 61 },
                { keytype: "normal", label: "F4", shape: "fn", keycode: 62 },
                { keytype: "normal", label: "F5", shape: "fn", keycode: 63 },
                { keytype: "normal", label: "F6", shape: "fn", keycode: 64 },
                { keytype: "normal", label: "F7", shape: "fn", keycode: 65 },
                { keytype: "normal", label: "F8", shape: "fn", keycode: 66 },
                { keytype: "normal", label: "F9", shape: "fn", keycode: 67 },
                { keytype: "normal", label: "F10", shape: "fn", keycode: 68 },
                { keytype: "normal", label: "F11", shape: "fn", keycode: 87 },
                { keytype: "normal", label: "F12", shape: "fn", keycode: 88 },
                { keytype: "normal", label: "PrtSc", shape: "fn", keycode: 99 },
                { keytype: "normal", label: "Del", shape: "fn", keycode: 111 }
            ],
            [
                { keytype: "normal", label: "`", labelShift: "~", shape: "normal", keycode: 41 },
                { keytype: "normal", label: "1", labelShift: "!", shape: "normal", keycode: 2 },
                { keytype: "normal", label: "2", labelShift: "@", shape: "normal", keycode: 3 },
                { keytype: "normal", label: "3", labelShift: "#", shape: "normal", keycode: 4 },
                { keytype: "normal", label: "4", labelShift: "$", shape: "normal", keycode: 5 },
                { keytype: "normal", label: "5", labelShift: "%", shape: "normal", keycode: 6 },
                { keytype: "normal", label: "6", labelShift: "^", shape: "normal", keycode: 7 },
                { keytype: "normal", label: "7", labelShift: "&", shape: "normal", keycode: 8 },
                { keytype: "normal", label: "8", labelShift: "*", shape: "normal", keycode: 9 },
                { keytype: "normal", label: "9", labelShift: "(", shape: "normal", keycode: 10 },
                { keytype: "normal", label: "0", labelShift: ")", shape: "normal", keycode: 11 },
                { keytype: "normal", label: "-", labelShift: "_", shape: "normal", keycode: 12 },
                { keytype: "normal", label: "=", labelShift: "+", shape: "normal", keycode: 13 },
                { keytype: "normal", label: "Backspace", shape: "expand", keycode: 14 }
            ],
            [
                { keytype: "normal", label: "Tab", shape: "tab", keycode: 15 },
                { keytype: "normal", label: "q", labelShift: "Q", shape: "normal", keycode: 16 },
                { keytype: "normal", label: "w", labelShift: "W", shape: "normal", keycode: 17 },
                { keytype: "normal", label: "e", labelShift: "E", shape: "normal", keycode: 18 },
                { keytype: "normal", label: "r", labelShift: "R", shape: "normal", keycode: 19 },
                { keytype: "normal", label: "t", labelShift: "T", shape: "normal", keycode: 20 },
                { keytype: "normal", label: "y", labelShift: "Y", shape: "normal", keycode: 21 },
                { keytype: "normal", label: "u", labelShift: "U", shape: "normal", keycode: 22 },
                { keytype: "normal", label: "i", labelShift: "I", shape: "normal", keycode: 23 },
                { keytype: "normal", label: "o", labelShift: "O", shape: "normal", keycode: 24 },
                { keytype: "normal", label: "p", labelShift: "P", shape: "normal", keycode: 25 },
                { keytype: "normal", label: "[", labelShift: "{", shape: "normal", keycode: 26 },
                { keytype: "normal", label: "]", labelShift: "}", shape: "normal", keycode: 27 },
                { keytype: "normal", label: "\\", labelShift: "|", shape: "expand", keycode: 43 }
            ],
            [
                { keytype: "spacer", label: "", shape: "empty" },
                { keytype: "spacer", label: "", shape: "empty" },
                { keytype: "normal", label: "a", labelShift: "A", shape: "normal", keycode: 30 },
                { keytype: "normal", label: "s", labelShift: "S", shape: "normal", keycode: 31 },
                { keytype: "normal", label: "d", labelShift: "D", shape: "normal", keycode: 32 },
                { keytype: "normal", label: "f", labelShift: "F", shape: "normal", keycode: 33 },
                { keytype: "normal", label: "g", labelShift: "G", shape: "normal", keycode: 34 },
                { keytype: "normal", label: "h", labelShift: "H", shape: "normal", keycode: 35 },
                { keytype: "normal", label: "j", labelShift: "J", shape: "normal", keycode: 36 },
                { keytype: "normal", label: "k", labelShift: "K", shape: "normal", keycode: 37 },
                { keytype: "normal", label: "l", labelShift: "L", shape: "normal", keycode: 38 },
                { keytype: "normal", label: ";", labelShift: ":", shape: "normal", keycode: 39 },
                { keytype: "normal", label: "'", labelShift: '"', shape: "normal", keycode: 40 },
                { keytype: "normal", label: "Enter", shape: "expand", keycode: 28 }
            ],
            [
                { keytype: "modkey", label: "Shift", labelShift: "Shift", labelCaps: "Caps", shape: "shift", keycode: 42 },
                { keytype: "normal", label: "z", labelShift: "Z", shape: "normal", keycode: 44 },
                { keytype: "normal", label: "x", labelShift: "X", shape: "normal", keycode: 45 },
                { keytype: "normal", label: "c", labelShift: "C", shape: "normal", keycode: 46 },
                { keytype: "normal", label: "v", labelShift: "V", shape: "normal", keycode: 47 },
                { keytype: "normal", label: "b", labelShift: "B", shape: "normal", keycode: 48 },
                { keytype: "normal", label: "n", labelShift: "N", shape: "normal", keycode: 49 },
                { keytype: "normal", label: "m", labelShift: "M", shape: "normal", keycode: 50 },
                { keytype: "normal", label: ",", labelShift: "<", shape: "normal", keycode: 51 },
                { keytype: "normal", label: ".", labelShift: ">", shape: "normal", keycode: 52 },
                { keytype: "normal", label: "/", labelShift: "?", shape: "normal", keycode: 53 },
                { keytype: "modkey", label: "Shift", labelShift: "Shift", labelCaps: "Caps", shape: "expand", keycode: 54 }
            ],
            [
                { keytype: "modkey", label: "Ctrl", shape: "control", keycode: 29 },
                { keytype: "modkey", label: "Alt", shape: "normal", keycode: 56 },
                { keytype: "normal", label: "Space", shape: "space", keycode: 57 },
                { keytype: "modkey", label: "Alt", shape: "normal", keycode: 100 },
                { keytype: "normal", label: "Menu", shape: "normal", keycode: 139 },
                { keytype: "modkey", label: "Ctrl", shape: "control", keycode: 97 }
            ]
        ]
    },
    "German": {
        name_short: "DE",
        description: "QWERTZ - Full",
        comment: "Keyboard layout commonly used in German-speaking countries",
        keys: [
            [
                { keytype: "normal", label: "Esc", shape: "fn", keycode: 1 },
                { keytype: "normal", label: "F1", shape: "fn", keycode: 59 },
                { keytype: "normal", label: "F2", shape: "fn", keycode: 60 },
                { keytype: "normal", label: "F3", shape: "fn", keycode: 61 },
                { keytype: "normal", label: "F4", shape: "fn", keycode: 62 },
                { keytype: "normal", label: "F5", shape: "fn", keycode: 63 },
                { keytype: "normal", label: "F6", shape: "fn", keycode: 64 },
                { keytype: "normal", label: "F7", shape: "fn", keycode: 65 },
                { keytype: "normal", label: "F8", shape: "fn", keycode: 66 },
                { keytype: "normal", label: "F9", shape: "fn", keycode: 67 },
                { keytype: "normal", label: "F10", shape: "fn", keycode: 68 },
                { keytype: "normal", label: "F11", shape: "fn", keycode: 87 },
                { keytype: "normal", label: "F12", shape: "fn", keycode: 88 },
                { keytype: "normal", label: "Druck", shape: "fn", keycode: 99 },
                { keytype: "normal", label: "Entf", shape: "fn", keycode: 111 }
            ],
            [
                { keytype: "normal", label: "^", labelShift: "°", labelAlt: "′", shape: "normal", keycode: 41 },
                { keytype: "normal", label: "1", labelShift: "!", labelAlt: "¹", shape: "normal", keycode: 2 },
                { keytype: "normal", label: "2", labelShift: "\"", labelAlt: "²", shape: "normal", keycode: 3 },
                { keytype: "normal", label: "3", labelShift: "§", labelAlt: "³", shape: "normal", keycode: 4 },
                { keytype: "normal", label: "4", labelShift: "$", labelAlt: "¼", shape: "normal", keycode: 5 },
                { keytype: "normal", label: "5", labelShift: "%", labelAlt: "½", shape: "normal", keycode: 6 },
                { keytype: "normal", label: "6", labelShift: "&", labelAlt: "¬", shape: "normal", keycode: 7 },
                { keytype: "normal", label: "7", labelShift: "/", labelAlt: "{", shape: "normal", keycode: 8 },
                { keytype: "normal", label: "8", labelShift: "(", labelAlt: "[", shape: "normal", keycode: 9 },
                { keytype: "normal", label: "9", labelShift: ")", labelAlt: "]", shape: "normal", keycode: 10 },
                { keytype: "normal", label: "0", labelShift: "=", labelAlt: "}", shape: "normal", keycode: 11 },
                { keytype: "normal", label: "ß", labelShift: "?", labelAlt: "\\", shape: "normal", keycode: 12 },
                { keytype: "normal", label: "´", labelShift: "`", labelAlt: "¸", shape: "normal", keycode: 13 },
                { keytype: "normal", label: "⟵", shape: "expand", keycode: 14 }
            ],
            [
                { keytype: "normal", label: "Tab ⇆", shape: "tab", keycode: 15 },
                { keytype: "normal", label: "q", labelShift: "Q", labelAlt: "@", shape: "normal", keycode: 16 },
                { keytype: "normal", label: "w", labelShift: "W", labelAlt: "ſ", shape: "normal", keycode: 17 },
                { keytype: "normal", label: "e", labelShift: "E", labelAlt: "€", shape: "normal", keycode: 18 },
                { keytype: "normal", label: "r", labelShift: "R", labelAlt: "¶", shape: "normal", keycode: 19 },
                { keytype: "normal", label: "t", labelShift: "T", labelAlt: "ŧ", shape: "normal", keycode: 20 },
                { keytype: "normal", label: "z", labelShift: "Z", labelAlt: "←", shape: "normal", keycode: 21 },
                { keytype: "normal", label: "u", labelShift: "U", labelAlt: "↓", shape: "normal", keycode: 22 },
                { keytype: "normal", label: "i", labelShift: "I", labelAlt: "→", shape: "normal", keycode: 23 },
                { keytype: "normal", label: "o", labelShift: "O", labelAlt: "ø", shape: "normal", keycode: 24 },
                { keytype: "normal", label: "p", labelShift: "P", labelAlt: "þ", shape: "normal", keycode: 25 },
                { keytype: "normal", label: "ü", labelShift: "Ü", labelAlt: "¨", shape: "normal", keycode: 26 },
                { keytype: "normal", label: "+", labelShift: "*", labelAlt: "~", shape: "normal", keycode: 27 },
                { keytype: "normal", label: "↵", shape: "expand", keycode: 28 }
            ],
            [
                { keytype: "spacer", label: "", shape: "empty" },
                { keytype: "spacer", label: "", shape: "empty" },
                { keytype: "normal", label: "a", labelShift: "A", labelAlt: "æ", shape: "normal", keycode: 30 },
                { keytype: "normal", label: "s", labelShift: "S", labelAlt: "ſ", shape: "normal", keycode: 31 },
                { keytype: "normal", label: "d", labelShift: "D", labelAlt: "ð", shape: "normal", keycode: 32 },
                { keytype: "normal", label: "f", labelShift: "F", labelAlt: "đ", shape: "normal", keycode: 33 },
                { keytype: "normal", label: "g", labelShift: "G", labelAlt: "ŋ", shape: "normal", keycode: 34 },
                { keytype: "normal", label: "h", labelShift: "H", labelAlt: "ħ", shape: "normal", keycode: 35 },
                { keytype: "normal", label: "j", labelShift: "J", labelAlt: "", shape: "normal", keycode: 36 },
                { keytype: "normal", label: "k", labelShift: "K", labelAlt: "ĸ", shape: "normal", keycode: 37 },
                { keytype: "normal", label: "l", labelShift: "L", labelAlt: "ł", shape: "normal", keycode: 38 },
                { keytype: "normal", label: "ö", labelShift: "Ö", labelAlt: "˝", shape: "normal", keycode: 39 },
                { keytype: "normal", label: "ä", labelShift: 'Ä', labelAlt: "^", shape: "normal", keycode: 40 },
                { keytype: "normal", label: "#", labelShift: '\'', labelAlt: "’", shape: "normal", keycode: 43 },
                { keytype: "spacer", label: "", shape: "empty" },
            ],
            [
                { keytype: "modkey", label: "Shift", labelShift: "Shift ⇧", labelCaps: "Locked ⇩", shape: "shift", keycode: 42 },
                { keytype: "normal", label: "<", labelShift: ">", labelAlt: "|", shape: "normal", keycode: 86 },
                { keytype: "normal", label: "y", labelShift: "Y", labelAlt: "»", shape: "normal", keycode: 44 },
                { keytype: "normal", label: "x", labelShift: "X", labelAlt: "«", shape: "normal", keycode: 45 },
                { keytype: "normal", label: "c", labelShift: "C", labelAlt: "¢", shape: "normal", keycode: 46 },
                { keytype: "normal", label: "v", labelShift: "V", labelAlt: "„", shape: "normal", keycode: 47 },
                { keytype: "normal", label: "b", labelShift: "B", labelAlt: "“", shape: "normal", keycode: 48 },
                { keytype: "normal", label: "n", labelShift: "N", labelAlt: "”", shape: "normal", keycode: 49 },
                { keytype: "normal", label: "m", labelShift: "M", labelAlt: "µ", shape: "normal", keycode: 50 },
                { keytype: "normal", label: ",", labelShift: ";", labelAlt: "·", shape: "normal", keycode: 51 },
                { keytype: "normal", label: ".", labelShift: ":", labelAlt: "…", shape: "normal", keycode: 52 },
                { keytype: "normal", label: "-", labelShift: "_", labelAlt: "–", shape: "normal", keycode: 53 },
                { keytype: "modkey", label: "Shift", labelShift: "Shift ⇧", labelCaps: "Locked ⇩", shape: "expand", keycode: 54 },
            ],
            [
                { keytype: "modkey", label: "Strg", shape: "control", keycode: 29 },
                { keytype: "modkey", label: "Alt", shape: "normal", keycode: 56 },
                { keytype: "normal", label: "Leertaste", shape: "space", keycode: 57 },
                { keytype: "modkey", label: "Alt Gr", shape: "normal", keycode: 100 },
                { keytype: "modkey", label: "Strg", shape: "control", keycode: 97 },
                { keytype: "normal", label: "⇦", shape: "normal", keycode: 105 },
                { keytype: "normal", label: "⇨", shape: "normal", keycode: 106 },
            ]
        ]
    },
    "Russian": {
        name_short: "RU",
        description: "ЙЦУКЕН - Full",
        comment: "Standard Russian keyboard layout",
        keys: [
            [
                { keytype: "normal", label: "Esc", shape: "fn", keycode: 1 },
                { keytype: "normal", label: "F1", shape: "fn", keycode: 59 },
                { keytype: "normal", label: "F2", shape: "fn", keycode: 60 },
                { keytype: "normal", label: "F3", shape: "fn", keycode: 61 },
                { keytype: "normal", label: "F4", shape: "fn", keycode: 62 },
                { keytype: "normal", label: "F5", shape: "fn", keycode: 63 },
                { keytype: "normal", label: "F6", shape: "fn", keycode: 64 },
                { keytype: "normal", label: "F7", shape: "fn", keycode: 65 },
                { keytype: "normal", label: "F8", shape: "fn", keycode: 66 },
                { keytype: "normal", label: "F9", shape: "fn", keycode: 67 },
                { keytype: "normal", label: "F10", shape: "fn", keycode: 68 },
                { keytype: "normal", label: "F11", shape: "fn", keycode: 87 },
                { keytype: "normal", label: "F12", shape: "fn", keycode: 88 },
                { keytype: "normal", label: "PrtSc", shape: "fn", keycode: 99 },
                { keytype: "normal", label: "Del", shape: "fn", keycode: 111 }
            ],
            [
                { keytype: "normal", label: "ё", labelShift: "Ё", shape: "normal", keycode: 41 },
                { keytype: "normal", label: "1", labelShift: "!", shape: "normal", keycode: 2 },
                { keytype: "normal", label: "2", labelShift: "\"", shape: "normal", keycode: 3 },
                { keytype: "normal", label: "3", labelShift: "№", shape: "normal", keycode: 4 },
                { keytype: "normal", label: "4", labelShift: ";", shape: "normal", keycode: 5 },
                { keytype: "normal", label: "5", labelShift: "%", shape: "normal", keycode: 6 },
                { keytype: "normal", label: "6", labelShift: ":", shape: "normal", keycode: 7 },
                { keytype: "normal", label: "7", labelShift: "?", shape: "normal", keycode: 8 },
                { keytype: "normal", label: "8", labelShift: "*", shape: "normal", keycode: 9 },
                { keytype: "normal", label: "9", labelShift: "(", shape: "normal", keycode: 10 },
                { keytype: "normal", label: "0", labelShift: ")", shape: "normal", keycode: 11 },
                { keytype: "normal", label: "-", labelShift: "_", shape: "normal", keycode: 12 },
                { keytype: "normal", label: "=", labelShift: "+", shape: "normal", keycode: 13 },
                { keytype: "normal", label: "Backspace", shape: "expand", keycode: 14 }
            ],
            [
                { keytype: "normal", label: "Tab", shape: "tab", keycode: 15 },
                { keytype: "normal", label: "й", labelShift: "Й", shape: "normal", keycode: 16 },
                { keytype: "normal", label: "ц", labelShift: "Ц", shape: "normal", keycode: 17 },
                { keytype: "normal", label: "у", labelShift: "У", shape: "normal", keycode: 18 },
                { keytype: "normal", label: "к", labelShift: "К", shape: "normal", keycode: 19 },
                { keytype: "normal", label: "е", labelShift: "Е", shape: "normal", keycode: 20 },
                { keytype: "normal", label: "н", labelShift: "Н", shape: "normal", keycode: 21 },
                { keytype: "normal", label: "г", labelShift: "Г", shape: "normal", keycode: 22 },
                { keytype: "normal", label: "ш", labelShift: "Ш", shape: "normal", keycode: 23 },
                { keytype: "normal", label: "щ", labelShift: "Щ", shape: "normal", keycode: 24 },
                { keytype: "normal", label: "з", labelShift: "З", shape: "normal", keycode: 25 },
                { keytype: "normal", label: "х", labelShift: "Х", shape: "normal", keycode: 26 },
                { keytype: "normal", label: "ъ", labelShift: "Ъ", shape: "normal", keycode: 27 },
                { keytype: "normal", label: "\\", labelShift: "/", shape: "expand", keycode: 43 }
            ],
            [
                { keytype: "spacer", label: "", shape: "empty" },
                { keytype: "spacer", label: "", shape: "empty" },
                { keytype: "normal", label: "ф", labelShift: "Ф", shape: "normal", keycode: 30 },
                { keytype: "normal", label: "ы", labelShift: "Ы", shape: "normal", keycode: 31 },
                { keytype: "normal", label: "в", labelShift: "В", shape: "normal", keycode: 32 },
                { keytype: "normal", label: "а", labelShift: "А", shape: "normal", keycode: 33 },
                { keytype: "normal", label: "п", labelShift: "П", shape: "normal", keycode: 34 },
                { keytype: "normal", label: "р", labelShift: "Р", shape: "normal", keycode: 35 },
                { keytype: "normal", label: "о", labelShift: "О", shape: "normal", keycode: 36 },
                { keytype: "normal", label: "л", labelShift: "Л", shape: "normal", keycode: 37 },
                { keytype: "normal", label: "д", labelShift: "Д", shape: "normal", keycode: 38 },
                { keytype: "normal", label: "ж", labelShift: "Ж", shape: "normal", keycode: 39 },
                { keytype: "normal", label: "э", labelShift: "Э", shape: "normal", keycode: 40 },
                { keytype: "normal", label: "Enter", shape: "expand", keycode: 28 }
            ],
            [
                { keytype: "modkey", label: "Shift", shape: "shift", keycode: 42 },
                { keytype: "normal", label: "я", labelShift: "Я", shape: "normal", keycode: 44 },
                { keytype: "normal", label: "ч", labelShift: "Ч", shape: "normal", keycode: 45 },
                { keytype: "normal", label: "с", labelShift: "С", shape: "normal", keycode: 46 },
                { keytype: "normal", label: "м", labelShift: "М", shape: "normal", keycode: 47 },
                { keytype: "normal", label: "и", labelShift: "И", shape: "normal", keycode: 48 },
                { keytype: "normal", label: "т", labelShift: "Т", shape: "normal", keycode: 49 },
                { keytype: "normal", label: "ь", labelShift: "Ь", shape: "normal", keycode: 50 },
                { keytype: "normal", label: "б", labelShift: "Б", shape: "normal", keycode: 51 },
                { keytype: "normal", label: "ю", labelShift: "Ю", shape: "normal", keycode: 52 },
                { keytype: "normal", label: ".", labelShift: ",", shape: "normal", keycode: 53 },
                { keytype: "modkey", label: "Shift", shape: "expand", keycode: 54 }
            ],
            [
                { keytype: "modkey", label: "Ctrl", shape: "control", keycode: 29 },
                { keytype: "modkey", label: "Alt", shape: "normal", keycode: 56 },
                { keytype: "normal", label: "Space", shape: "space", keycode: 57 },
                { keytype: "modkey", label: "Alt", shape: "normal", keycode: 100 },
                { keytype: "normal", label: "Menu", shape: "normal", keycode: 139 },
                { keytype: "modkey", label: "Ctrl", shape: "control", keycode: 97 }
            ]
        ]
    }
}

function deriveLayout(base, shortName, desc, map) {
    const copy = JSON.parse(JSON.stringify(base));
    copy.name_short = shortName;
    copy.description = desc;
    for (const row of copy.keys) {
        for (const key of row) {
            const m = map[key.keycode];
            if (!m || key.keytype !== "normal") continue;
            key.label = m[0];
            if (m[1] === null) delete key.labelShift;
            else key.labelShift = m[1];
        }
    }
    return copy;
}

const frenchMap = {
    41: ["\u00b2", null], 2: ["&", "1"], 3: ["\u00e9", "2"], 4: ["\"", "3"], 5: ["'", "4"], 6: ["(", "5"],
    7: ["-", "6"], 8: ["\u00e8", "7"], 9: ["_", "8"], 10: ["\u00e7", "9"], 11: ["\u00e0", "0"],
    12: [")", "\u00b0"], 13: ["=", "+"],
    16: ["a", "A"], 17: ["z", "Z"], 26: ["^", "\u00a8"], 27: ["$", "\u00a3"],
    30: ["q", "Q"], 39: ["m", "M"], 40: ["\u00f9", "%"], 43: ["*", "\u00b5"],
    44: ["w", "W"], 50: [",", "?"], 51: [";", "."], 52: [":", "/"], 53: ["!", "\u00a7"]
};

const norwegianMap = {
    41: ["|", "\u00a7"], 3: ["2", "\""], 5: ["4", "\u00a4"], 7: ["6", "&"], 8: ["7", "/"],
    9: ["8", "("], 10: ["9", ")"], 11: ["0", "="], 12: ["+", "?"], 13: ["\\", "`"],
    26: ["\u00e5", "\u00c5"], 27: ["\u00a8", "^"], 39: ["\u00f8", "\u00d8"], 40: ["\u00e6", "\u00c6"],
    43: ["'", "*"], 51: [",", ";"], 52: [".", ":"], 53: ["-", "_"]
};

const canadianFrenchMap = {
    41: ["#", "|"], 3: ["2", "\""], 4: ["3", "/"], 7: ["6", "?"], 8: ["7", "&"],
    9: ["8", "*"], 10: ["9", "("], 11: ["0", ")"], 12: ["-", "_"], 13: ["=", "+"],
    26: ["^", "^"], 27: ["\u00e7", "\u00c7"], 39: [";", ":"], 40: ["\u00e8", "\u00c8"],
    43: ["\u00e0", "\u00c0"], 51: [",", "'"], 52: [".", "\""], 53: ["\u00e9", "\u00c9"]
};

const portugueseMap = {
    41: ["\\", "|"], 3: ["2", "\""], 4: ["3", "#"], 7: ["6", "&"], 8: ["7", "/"],
    9: ["8", "("], 10: ["9", ")"], 11: ["0", "="], 12: ["'", "?"], 13: ["\u00ab", "\u00bb"],
    26: ["+", "*"], 27: ["\u00b4", "`"], 39: ["\u00e7", "\u00c7"], 40: ["\u00ba", "\u00aa"],
    43: ["~", "^"], 51: [",", ";"], 52: [".", ":"], 53: ["-", "_"]
};

const arabicMap = {
    41: ["\u0630", "\u0651"],
    16: ["\u0636", "\u064e"], 17: ["\u0635", "\u064b"], 18: ["\u062b", "\u064f"], 19: ["\u0642", "\u064c"],
    20: ["\u0641", "\u0644\u0625"], 21: ["\u063a", "\u0625"], 22: ["\u0639", "`"], 23: ["\u0647", "\u00f7"],
    24: ["\u062e", "\u00d7"], 25: ["\u062d", "\u061b"], 26: ["\u062c", "<"], 27: ["\u062f", ">"],
    30: ["\u0634", "\u0650"], 31: ["\u0633", "\u064d"], 32: ["\u064a", "]"], 33: ["\u0628", "["],
    34: ["\u0644", "\u0644\u0623"], 35: ["\u0627", "\u0623"], 36: ["\u062a", "\u0640"], 37: ["\u0646", "\u060c"],
    38: ["\u0645", "/"], 39: ["\u0643", ":"], 40: ["\u0637", "\""],
    44: ["\u0626", "~"], 45: ["\u0621", "\u0652"], 46: ["\u0624", "}"], 47: ["\u0631", "{"],
    48: ["\u0644\u0627", "\u0644\u0622"], 49: ["\u0649", "\u0622"], 50: ["\u0629", "'"],
    51: ["\u0648", ","], 52: ["\u0632", "."], 53: ["\u0638", "\u061f"]
};

const koreanMap = {
    16: ["\u3142", "\u3143"], 17: ["\u3148", "\u3149"], 18: ["\u3137", "\u3138"], 19: ["\u3131", "\u3132"],
    20: ["\u3145", "\u3146"], 21: ["\u315b", "\u315b"], 22: ["\u3155", "\u3155"], 23: ["\u3151", "\u3151"],
    24: ["\u3150", "\u3152"], 25: ["\u3154", "\u3156"],
    30: ["\u3141", "\u3141"], 31: ["\u3134", "\u3134"], 32: ["\u3147", "\u3147"], 33: ["\u3139", "\u3139"],
    34: ["\u314e", "\u314e"], 35: ["\u3157", "\u3157"], 36: ["\u3153", "\u3153"], 37: ["\u314f", "\u314f"],
    38: ["\u3163", "\u3163"],
    44: ["\u314b", "\u314b"], 45: ["\u314c", "\u314c"], 46: ["\u314a", "\u314a"], 47: ["\u314d", "\u314d"],
    48: ["\u3160", "\u3160"], 49: ["\u315c", "\u315c"], 50: ["\u3161", "\u3161"]
};

const japaneseMap = {
    3: ["2", "\""], 7: ["6", "&"], 8: ["7", "'"], 9: ["8", "("], 10: ["9", ")"],
    11: ["0", null], 12: ["-", "="], 13: ["^", "~"], 26: ["@", "`"], 27: ["[", "{"],
    39: [";", "+"], 40: [":", "*"], 43: ["]", "}"]
};

const chineseMap = {};

byName["Fran\u00e7ais (AZERTY)"] = deriveLayout(byName["English (US)"], "FR", "AZERTY - Full", frenchMap);
byName["Fran\u00e7ais (Canada)"] = deriveLayout(byName["English (US)"], "CA", "QWERTY - Canada", canadianFrenchMap);
byName["Norsk"] = deriveLayout(byName["English (US)"], "NO", "QWERTY - Norsk", norwegianMap);
byName["Portugu\u00eas"] = deriveLayout(byName["English (US)"], "PT", "QWERTY - PT", portugueseMap);
byName["\u65e5\u672c\u8a9e (JP)"] = deriveLayout(byName["English (US)"], "JP", "JIS - Romaji", japaneseMap);
byName["\u4e2d\u6587 (CN)"] = deriveLayout(byName["English (US)"], "CN", "Pinyin - QWERTY", chineseMap);
byName["\ud55c\uad6d\uc5b4 (KR)"] = deriveLayout(byName["English (US)"], "KR", "2-Set Korean", koreanMap);
byName["\u0627\u0644\u0639\u0631\u0628\u064a\u0629 (AR)"] = deriveLayout(byName["English (US)"], "AR", "Arabic", arabicMap);

const autoByXkb = {
    us: "English (US)",
    fr: "Fran\u00e7ais (AZERTY)",
    ca: "Fran\u00e7ais (Canada)",
    de: "German",
    ru: "Russian",
    pt: "Portugu\u00eas",
    jp: "\u65e5\u672c\u8a9e (JP)",
    cn: "\u4e2d\u6587 (CN)",
    kr: "\ud55c\uad6d\uc5b4 (KR)",
    ara: "\u0627\u0644\u0639\u0631\u0628\u064a\u0629 (AR)",
    no: "Norsk"
};

function detectFromKeymap(name) {
    if (!name) return "";
    const s = String(name).toLowerCase();
    if (s.indexOf("norwegian") !== -1 || s.indexOf("norsk") !== -1) return "Norsk";
    if (s.indexOf("canada") !== -1 || s.indexOf("canadian") !== -1) return "Fran\u00e7ais (Canada)";
    if (s.indexOf("french") !== -1 || s.indexOf("fran\u00e7ais") !== -1) return "Fran\u00e7ais (AZERTY)";
    if (s.indexOf("german") !== -1 || s.indexOf("deutsch") !== -1) return "German";
    if (s.indexOf("russian") !== -1) return "Russian";
    if (s.indexOf("portuguese") !== -1 || s.indexOf("portugu") !== -1) return "Portugu\u00eas";
    if (s.indexOf("japanese") !== -1) return "\u65e5\u672c\u8a9e (JP)";
    if (s.indexOf("chinese") !== -1) return "\u4e2d\u6587 (CN)";
    if (s.indexOf("korean") !== -1) return "\ud55c\uad6d\uc5b4 (KR)";
    if (s.indexOf("arabic") !== -1) return "\u0627\u0644\u0639\u0631\u0628\u064a\u0629 (AR)";
    if (s.indexOf("english") !== -1) return "English (US)";
    return "";
}
