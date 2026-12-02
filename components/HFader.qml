import QtQuick
import "../config"

/**
 * Horizontal level fader: a thin matte track with a flame fill and a flat tick
 * marker at the value, no knob. Used by the recorder's audio rows and by the
 * SOUND / DISPLAY surfaces (via FaderRow). Drag plus `step` for scroll-wheel and
 * arrow keys, 5% per notch, so one focus and stepping contract drives them all.
 * The host owns focus and feeds `focused`; `on` saturates the fill, off dims
 * it. Value is 0..1. A right-aligned percent readout trails the track.
 */
Item {
    id: root

    property real s: 1
    property real value: 0.5
    property bool focused: false
    property bool on: true

    signal moved(real v)
    signal committed(real v)
    signal focusRequested()

    implicitHeight: 16 * s

    /**
     * Nudge the value by a signed percentage (e.g. +5 / -5), clamped to 0..100%,
     * emitting `moved` and `committed` so the captured level updates on each step.
     */
    function step(deltaPct) {
        const v = Math.max(0, Math.min(1, root.value + deltaPct / 100));
        root.moved(v);
        root.committed(v);
    }

    readonly property real clamped: Math.max(0, Math.min(1, value))

    /**
     * The value that the fill and the tick draw. The animation is on this value,
     * not on the fill width. A width animation retargets on every frame while
     * the pill morphs, so the fill lags behind the track and sticks out past the
     * card. With the value animated, the geometry follows the track at once.
     */
    property real shown: clamped
    Behavior on shown { enabled: !dragArea.pressed; NumberAnimation { duration: Motion.fast } }

    Rectangle {
        id: track
        anchors.left: parent.left
        anchors.right: pct.left
        anchors.rightMargin: 11 * root.s
        anchors.verticalCenter: parent.verticalCenter
        height: 3 * root.s
        radius: height / 2
        color: Theme.threadBg

        Rectangle {
            id: fill
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: parent.width * root.shown
            radius: parent.radius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: root.on ? Theme.vermBurn : Theme.vermDimDeep }
                GradientStop { position: 1.0; color: root.on ? Theme.vermLit : Theme.vermDim }
            }
        }

        Rectangle {
            id: tick
            x: Math.max(0, Math.min(track.width - width, track.width * root.shown - width / 2))
            anchors.verticalCenter: parent.verticalCenter
            width: 2.5 * root.s
            height: 11 * root.s
            radius: 2 * root.s
            color: Theme.tickRest
        }

        MouseArea {
            id: dragArea
            anchors.fill: parent
            anchors.margins: -8 * root.s
            preventStealing: true
            enabled: root.on
            function setFromX(mx) {
                const v = Math.max(0, Math.min(1, (mx + 8 * root.s) / track.width));
                root.moved(v);
            }
            onPressed: (e) => { root.focusRequested(); setFromX(e.x); }
            onPositionChanged: (e) => { if (pressed) setFromX(e.x); }
            onReleased: root.committed(root.value)
        }
    }

    Text {
        id: pct
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 32 * root.s
        horizontalAlignment: Text.AlignRight
        text: Math.round(root.clamped * 100) + "%"
        color: root.focused ? Theme.cream : Theme.subtle
        font.family: Theme.font
        font.pixelSize: 10 * root.s
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
    }
}
