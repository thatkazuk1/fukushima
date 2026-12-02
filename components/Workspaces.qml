pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Quickshell.Hyprland
import "../config"
import "../services"

/**
 * Workspace dots for one monitor. No numbers, no icons. Active one is a larger
 * filled vermillion dot; the rest are small and dim, brightening on hover.
 * Clicking a dot focuses that workspace (Hyprland workspace dispatcher). Active
 * marker tracks the monitor's live active workspace name.
 *
 * The dot range unions this monitor's workspace rules ([[WorkspaceRules]]) with
 * the workspaces Hyprland currently has on it, so a rule-driven setup (e.g.
 * monitors.lua splitting 1-5 / 6-10 across two screens) always shows every
 * assigned dot while a workspace outside the rules (r+1 past the last ruled
 * one) still appears instead of vanishing from the strip.
 *
 * The workspace list and active workspace are read straight from hyprctl
 * (monitors -j / workspaces -j) rather than the Quickshell Hyprland models:
 * on a fresh launch `Hyprland.monitors.values` stays empty, workspace entries
 * carry a null monitor, and `focusedWorkspace` is null — so the dots would
 * only appear after the first switch re-populates the models. A raw hyprctl
 * fetch is deterministic from the first frame and matches the pattern
 * [[WorkspaceRules]] already uses for the rule map.
 */
Item {
    id: workspaces

    property string screenName: ""
    property real s: 1
    property real stickW: 17 * s
    property real dotW: 5 * s
    property real gap: 4 * s

    /**
     * Numbered mode. `showNumbers` opts a host in; `numberReveal` (0..1) then
     * morphs each slot from the plain tracker shape — dim dots with the active
     * one a vermillion line — into a row of workspace numbers with the active
     * one a filled disc. Animate `numberReveal` to get the line -> number
     * transition; at 0 the render is byte-identical to the dot-only tracker, so
     * the hover row and the strip data source are untouched.
     */
    property bool showNumbers: false
    property real numberReveal: 0
    property real numDotW: 15 * s
    property real numActiveW: 21 * s
    readonly property real rev: showNumbers ? numberReveal : 0

    /**
     * The dot range and active marker are plain properties, recomputed
     * imperatively by rebuild() from the last hyprctl snapshot rather than
     * chained computed bindings. A switch onto an already-created workspace
     * only changes the active workspace — the list itself stays untouched —
     * so a computed binding could be left empty or stale, which is the "dots
     * missing until the next switch" glitch. rebuild always includes this
     * monitor's active workspace, so the strip never sits empty once the
     * monitor's data is known.
     */
    property var range: []
    property string activeName: ""

    property string activeWs: ""
    property var wsList: []

    function refreshData() {
        proc.running = true;
    }

    function rebuild() {
        var out = [];
        var seen = ({});
        var ruled = WorkspaceRules.byMonitor[screenName];
        if (ruled && ruled.length) {
            for (var r = 0; r < ruled.length; r++) {
                if (!seen[ruled[r]]) {
                    seen[ruled[r]] = true;
                    out.push(ruled[r]);
                }
            }
        }

        var wss = workspaces.wsList;
        for (var i = 0; i < wss.length; i++) {
            var w = wss[i];
            if (w && w.id >= 1 && w.monitor === screenName && !seen[w.id]) {
                seen[w.id] = true;
                out.push(w.id);
            }
        }
        var a = parseInt(workspaces.activeWs);
        if (a >= 1 && !seen[a])
            out.push(a);
        out.sort(function (x, y) { return x - y; });
        activeName = workspaces.activeWs;
        if (!rangesEqual(range, out))
            range = out;
        if (hoverIndex >= range.length)
            hoverIndex = -1;
    }

    function rangesEqual(a, b) {
        if (a.length !== b.length)
            return false;
        for (var i = 0; i < a.length; i++)
            if (a[i] !== b[i])
                return false;
        return true;
    }

    property int hoverIndex: -1

    readonly property int activeIndex: range.indexOf(parseInt(activeName))

    /**
     * Centre x of a dot slot from target layout widths (active stick is wider).
     * Uses the animation end values, so a focus marker aimed here lands where
     * the dot settles and doesn't chase the width Behavior.
     */
    function slotCenterX(idx) {
        let x = 0;
        for (let i = 0; i < idx; i++)
            x += (i === activeIndex ? stickW : dotW) + gap;
        return x + (idx === activeIndex ? stickW : dotW) / 2;
    }

    readonly property point activeDotPoint: {
        void workspaces.activeName;
        void workspaces.width;
        return Qt.point(slotCenterX(Math.max(0, activeIndex)), height / 2);
    }

    /** The active workspace of the last move, so a switch knows where it starts. */
    property string lastName: ""

    /**
     * Start the liquid move after a switch. It runs on the next tick, because
     * rebuild() sets `activeName` before it sets `range`. Reduced motion, number
     * mode and a first load keep the plain slide.
     */
    function flow() {
        const from = range.indexOf(parseInt(lastName));
        const to = activeIndex;
        lastName = activeName;
        if (from < 0 || to < 0 || from === to || Flags.reduceMotion || rev > 0.05)
            return;
        liquid.run(slotCenterX(from), slotCenterX(to));
    }

    onActiveNameChanged: Qt.callLater(flow)
    onRevChanged: if (rev > 0.05) liquid.stop()

    property int bootTries: 0

    /**
     * The first hyprctl fetch runs on load, but a slow compositor reply could
     * still beat us to the first frame. Poll briefly until a snapshot lands
     * (or give up after the window), then rely on events from there on.
     */
    Timer {
        id: bootPoll
        interval: 250
        repeat: true
        running: true
        onTriggered: {
            workspaces.refreshData();
            workspaces.bootTries += 1;
            if (workspaces.wsList.length > 0 || workspaces.bootTries >= 8)
                bootPoll.running = false;
        }
    }

    Component.onCompleted: refreshData()
    onScreenNameChanged: refreshData()

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            var n = event.name;
            if (n === "workspace" || n === "workspacev2"
                || n === "createworkspace" || n === "destroyworkspace"
                || n === "moveworkspace" || n === "renameworkspace"
                || n === "focusedmon" || n === "focusedmonv2"
                || n === "monitoradded" || n === "monitorremoved")
                workspaces.refreshData();
        }
    }

    Connections {
        target: WorkspaceRules
        function onByMonitorChanged() { workspaces.rebuild() }
    }

    Process {
        id: proc
        command: ["sh", "-c", "hyprctl monitors -j; printf '@@@'; hyprctl workspaces -j"]
        stdout: StdioCollector {
            onStreamFinished: {
                var text = this.text;
                var sep = text.indexOf("@@@");
                var monJson = sep >= 0 ? text.slice(0, sep) : "[]";
                var wsJson = sep >= 0 ? text.slice(sep + 3) : text;
                var act = "";
                try {
                    var mons = JSON.parse(monJson);
                    for (var m = 0; m < mons.length; m++) {
                        if (mons[m] && mons[m].name === workspaces.screenName && mons[m].activeWorkspace)
                            act = String(mons[m].activeWorkspace.name);
                    }
                } catch (e) { }
                var list = [];
                try {
                    var arr = JSON.parse(wsJson);
                    for (var w = 0; w < arr.length; w++)
                        list.push({ id: arr[w].id, monitor: arr[w].monitor || "" });
                } catch (e) { }
                workspaces.activeWs = act;
                workspaces.wsList = list;
                workspaces.rebuild();
            }
        }
    }

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    RowLayout {
        id: row
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: workspaces.gap

        Repeater {
            model: workspaces.range

            delegate: Item {
                id: slot

                required property var modelData
                required property int index

                readonly property string wsName: String(modelData)
                readonly property bool isActive: workspaces.activeName === wsName
                // A window here asked for attention while this workspace is out of sight.
                readonly property bool urgent: !slot.isActive && Urgent.has(slot.modelData)
                readonly property real rev: workspaces.rev
                // An urgent dot is larger, so it stands out in every palette.
                readonly property real bump: slot.urgent ? 1.7 : 1

                Layout.preferredWidth: slot.isActive
                    ? workspaces.stickW + (workspaces.numActiveW - workspaces.stickW) * slot.rev
                    : (workspaces.dotW + (workspaces.numDotW - workspaces.dotW) * slot.rev) * slot.bump
                Layout.preferredHeight: 22 * workspaces.s
                Behavior on Layout.preferredWidth { NumberAnimation { duration: Motion.fast; easing.type: Motion.easeStandard } }

                Rectangle {
                    id: mark
                    // The liquid marker stands in for the active mark during a move.
                    visible: !(slot.isActive && liquid.running)
                    anchors.centerIn: parent
                    width: parent.width
                    height: (workspaces.dotW
                        + ((slot.isActive ? workspaces.numActiveW : workspaces.dotW) - workspaces.dotW) * slot.rev)
                        * slot.bump
                    radius: height / 2
                    color: slot.isActive ? Theme.vermLit : (slot.urgent ? Theme.flameGlow : Theme.cream)
                    opacity: slot.isActive
                        ? 1.0
                        : (slot.urgent ? (0.7 + 0.3 * Urgent.pulse) * (1 - 0.5 * slot.rev)
                            : (area.containsMouse ? 0.7 : 0.3) * (1 - slot.rev))
                    // The pulse already animates an urgent dot. A Behavior would restart on
                    // every pulse step and hold the opacity where it was.
                    Behavior on opacity { enabled: !slot.urgent; NumberAnimation { duration: Motion.fast } }
                }

                Text {
                    anchors.centerIn: parent
                    visible: slot.rev > 0.01
                    opacity: slot.isActive ? slot.rev
                        : (slot.urgent ? slot.rev * (0.6 + 0.4 * Urgent.pulse) : slot.rev * 0.34)
                    text: slot.wsName
                    color: slot.isActive ? Theme.bright : (slot.urgent ? Theme.flameGlow : Theme.cream)
                    font.family: Theme.font
                    font.pixelSize: 11 * workspaces.s
                    font.weight: Font.DemiBold
                    font.features: ({ "tnum": 1 })
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    anchors.leftMargin: -workspaces.gap / 2
                    anchors.rightMargin: -workspaces.gap / 2
                    anchors.topMargin: -8 * workspaces.s
                    anchors.bottomMargin: -8 * workspaces.s
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Hyprland.dispatch("workspace " + slot.wsName)
                    onContainsMouseChanged: {
                        if (containsMouse)
                            workspaces.hoverIndex = slot.index;
                        else if (workspaces.hoverIndex === slot.index)
                            workspaces.hoverIndex = -1;
                    }
                }
            }
        }
    }

    LiquidMarker {
        id: liquid
        s: workspaces.s
        dotW: workspaces.dotW
        stickW: workspaces.stickW
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
    }
}
