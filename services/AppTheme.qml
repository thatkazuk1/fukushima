pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

/**
 * Sends the shell accents to the other apps. Theme is the single source: when
 * an accent changes (mode switch, new wallpaper, manual hue), this
 * runs scripts/app-theme.py, which renders the GTK, Qt, kitty and wofi themes
 * and reloads the apps whose theme changed.
 *
 * Changes are debounced, because a palette switch updates many tokens at once.
 *
 * A lazy singleton: `void AppTheme.armed` from the shell's
 * Component.onCompleted makes it start.
 */
Singleton {
    id: root

    readonly property bool armed: true

    /** A Theme colour as #rrggbb. */
    function hex(c) {
        function part(v) { return ("0" + Math.round(v * 255).toString(16)).slice(-2); }
        return "#" + part(c.r) + part(c.g) + part(c.b);
    }

    /** The apps keep neutral surfaces, so only light or dark and the accents go out. */
    readonly property string palette: JSON.stringify({
        light: Theme.cardBot.hslLightness > 0.5,
        accent: hex(Theme.verm), accent_lit: hex(Theme.vermLit),
        accent_deep: hex(Theme.vermDeep), warning: hex(Theme.onGlow)
    })

    /** The palette of the last run that started. */
    property string sent: ""

    onPaletteChanged: debounce.restart()
    Component.onCompleted: debounce.restart()

    function apply() {
        if (proc.running || palette === sent)
            return;
        sent = palette;
        proc.command = ["python3", Config.hyprPath("scripts", "app-theme.py"), sent];
        proc.running = true;
    }

    Timer {
        id: debounce
        interval: 800
        onTriggered: root.apply()
    }

    Process {
        id: proc
        stderr: SplitParser {
            onRead: (line) => console.warn("AppTheme:", line)
        }
        // A change that arrived during the run gets its own run.
        onExited: debounce.restart()
    }
}
