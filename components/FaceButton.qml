pragma ComponentBehavior: Bound

import QtQuick
import "../config"

/**
 * Face button for a settings toggle: a tile with an icon over a short name. The
 * tile is lit while `active` (flame tint, border, icon and dot) and dim while
 * inactive. Put it in a FaceRow, which sizes every tile as one of four to a line,
 * so the tile keeps its size whether a row holds two tiles or four.
 * `surface` wires hover, focus and activation back to the owning settings
 * surface, so the soul seam tracks the tile and a click or the Return key flips
 * the toggle that the surface registered for it.
 */
Item {
    id: fb

    property var surface: null
    property string icon: ""
    property string label: ""
    property bool active: false

    readonly property real s: fb.surface ? fb.surface.s : 1
    readonly property bool focused: fb.surface ? fb.surface.focusRowItem === fb : false

    width: (parent && "cell" in parent) ? parent.cell : 64 * fb.s
    implicitHeight: 56 * fb.s
    height: implicitHeight

    HoverHandler {
        id: hover
        onHoveredChanged: if (fb.surface) fb.surface.reportRowHover(fb, hovered)
    }

    Rectangle {
        id: face
        anchors.fill: parent
        anchors.topMargin: 2 * fb.s
        anchors.bottomMargin: 2 * fb.s
        radius: 10 * fb.s
        color: fb.active ? Qt.alpha(Theme.verm, 0.22) : Theme.tileBg
        border.width: 1
        border.color: fb.active ? Theme.verm
            : ((hover.hovered || fb.focused) ? Theme.dim : Theme.border)
        Behavior on color { ColorAnimation { duration: Motion.fast } }
        Behavior on border.color { ColorAnimation { duration: Motion.fast } }

        // A faint wash on hover or keyboard focus, on top of the state colour.
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Theme.frameBg
            opacity: (hover.hovered || fb.focused) ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Motion.fast } }
        }

        // The state is also a dot, so it does not rest on colour alone.
        Rectangle {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 5 * fb.s
            anchors.rightMargin: 5 * fb.s
            width: 4 * fb.s
            height: 4 * fb.s
            radius: width / 2
            color: Theme.vermLit
            opacity: fb.active ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Motion.fast } }
        }

        Column {
            anchors.centerIn: parent
            width: parent.width - 8 * fb.s
            spacing: 6 * fb.s

            GlyphIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 19 * fb.s
                height: 19 * fb.s
                name: fb.icon
                color: fb.active ? Theme.vermLit : Theme.iconDim
                stroke: 1.8
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: fb.label
                color: fb.active ? Theme.cream : Theme.dim
                font.family: Theme.font
                font.pixelSize: 10 * fb.s
                font.weight: Font.DemiBold
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: if (fb.surface) fb.surface.activateRow(fb)
    }
}
