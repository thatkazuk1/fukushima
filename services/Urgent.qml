pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

/**
 * Windows that ask for attention on a workspace that you do not see. Hyprland
 * sends `urgent>>address` when a window that is not focused asks for attention,
 * for example a browser that a login link opened on another workspace. This
 * service keeps those windows and the workspace of each, so the workspace dots
 * and the collapsed pill can show where to look.
 *
 * An entry ends when its window closes, when its workspace becomes visible on
 * any monitor, or when the window gets focus. The service asks `hyprctl` only
 * when an event can change the answer, and never while nothing is urgent.
 *
 * A lazy singleton: `void Urgent.armed` from the shell's Component.onCompleted
 * makes it listen.
 */
Singleton {
    id: root

    readonly property bool armed: true

    /** Window address (with 0x) to the id of its workspace. */
    property var byWindow: ({})

    readonly property bool any: Object.keys(byWindow).length > 0

    /** Workspace ids that hold an urgent window, as a set. */
    readonly property var workspaces: {
        var set = ({});
        var keys = Object.keys(byWindow);
        for (var i = 0; i < keys.length; i++)
            set[byWindow[keys[i]]] = true;
        return set;
    }

    function has(workspaceId) {
        return workspaces[workspaceId] === true;
    }

    /** One shared 0..1 pulse for every urgent mark. It runs only while something is urgent. */
    property real pulse: 0
    SequentialAnimation on pulse {
        running: root.any
        loops: Animation.Infinite
        NumberAnimation { from: 0; to: 1; duration: 900; easing.type: Easing.InOutSine }
        NumberAnimation { from: 1; to: 0; duration: 900; easing.type: Easing.InOutSine }
    }

    property var pendingAdd: []
    property bool again: false

    function refresh(addAddress) {
        if (addAddress)
            pendingAdd = pendingAdd.concat(["0x" + addAddress]);
        if (!root.any && pendingAdd.length === 0)
            return;
        if (proc.running) {
            again = true;
            return;
        }
        proc.running = true;
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            var n = event.name;
            if (n === "urgent")
                root.refresh(event.data);
            else if (n === "workspace" || n === "workspacev2" || n === "focusedmon"
                     || n === "focusedmonv2" || n === "activewindowv2" || n === "closewindow"
                     || n === "movewindow" || n === "movewindowv2")
                root.refresh("");
        }
    }

    Process {
        id: proc
        command: ["sh", "-c", "hyprctl clients -j; printf '@@@'; hyprctl monitors -j"]
        stdout: StdioCollector {
            onStreamFinished: {
                var text = this.text;
                var sep = text.indexOf("@@@");
                var clients = [];
                var visible = ({});
                try { clients = JSON.parse(sep >= 0 ? text.slice(0, sep) : "[]"); } catch (e) { }
                try {
                    var mons = JSON.parse(sep >= 0 ? text.slice(sep + 3) : "[]");
                    for (var m = 0; m < mons.length; m++) {
                        if (mons[m].activeWorkspace)
                            visible[mons[m].activeWorkspace.id] = true;
                        if (mons[m].specialWorkspace && mons[m].specialWorkspace.id)
                            visible[mons[m].specialWorkspace.id] = true;
                    }
                } catch (e) { }

                var wanted = ({});
                Object.keys(root.byWindow).forEach(function(a) { wanted[a] = true; });
                root.pendingAdd.forEach(function(a) { wanted[a] = true; });

                var next = ({});
                for (var i = 0; i < clients.length; i++) {
                    var c = clients[i];
                    // A window that is gone, or that you can see now, is not urgent.
                    if (wanted[c.address] && c.mapped && c.workspace && !visible[c.workspace.id])
                        next[c.address] = c.workspace.id;
                }
                root.pendingAdd = [];
                root.byWindow = next;
            }
        }
        onExited: {
            if (root.again) {
                root.again = false;
                root.refresh("");
            }
        }
    }
}
