import QtQuick

/**
 * A grid of FaceButton tiles. The tile width is one share of `perRow` shares, so
 * a tile has the same size with two buttons or with four, and extra tiles wrap
 * onto the next line. `cell` is that width, and the tiles read it from their
 * parent. Give the row a `width`.
 */
Flow {
    id: row

    property real s: 1
    property int perRow: 4

    spacing: 6 * s
    readonly property real cell: (width - spacing * (perRow - 1)) / perRow
}
