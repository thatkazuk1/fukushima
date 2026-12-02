import QtQuick
import "../config"
import "../services"

/**
 * A small flame dot that pulses while a window on another workspace asks for
 * attention (see the Urgent service). It hides when nothing is urgent, so a host
 * row gives it no space. The pill shows it in its collapsed faces, where the
 * workspace dots are not visible.
 */
Rectangle {
    id: dot

    property real s: 1

    visible: Urgent.any
    width: 6 * s
    height: 6 * s
    radius: width / 2
    color: Theme.flameGlow
    opacity: 0.55 + 0.45 * Urgent.pulse
}
