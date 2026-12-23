pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var files: []

    function refresh() {
        if (!proc.running) proc.running = true
    }

    function nameOf(path) {
        return path.slice(path.lastIndexOf("/") + 1)
    }

    Process {
        id: proc
        command: ["sh", "-c",
            "f=\"${XDG_DATA_HOME:-$HOME/.local/share}/recently-used.xbel\"; " +
            "[ -f \"$f\" ] || exit 0; " +
            "if command -v python3 >/dev/null 2>&1; then " +
            "python3 -c 'import sys, xml.etree.ElementTree as ET; from urllib.parse import unquote, urlparse\n" +
            "try:\n" +
            "  tree = ET.parse(sys.argv[1])\n" +
            "  items = []\n" +
            "  for b in tree.getroot().findall(\"bookmark\"):\n" +
            "    href = b.get(\"href\", \"\")\n" +
            "    if href.startswith(\"file://\"):\n" +
            "      items.append((b.get(\"visited\", \"\"), unquote(urlparse(href).path)))\n" +
            "  for _, p in sorted(items, key=lambda x: x[0], reverse=True):\n" +
            "    if p: print(p)\n" +
            "except Exception: pass' \"$f\"; " +
            "else " +
            "awk '/<bookmark / { href=\"\"; visited=\"\"; if (match($0, /href=\"[^\"]*\"/)) { href=substr($0, RSTART+6, RLENGTH-7) } if (match($0, /visited=\"[^\"]*\"/)) { visited=substr($0, RSTART+9, RLENGTH-10) } if (href ~ /^file:\\/\\//) print visited \"\\t\" substr(href, 8) }' \"$f\" | sort -r | cut -f2-; " +
            "fi"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.trim().split("\n")
                var list = []
                for (var i = 0; i < lines.length; i++) {
                    if (lines[i]) list.push(lines[i])
                }
                root.files = list
            }
        }
    }
}
