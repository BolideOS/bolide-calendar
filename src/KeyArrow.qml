/*
 * Copyright (C) 2026 - BolideOS contributors
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <http://www.gnu.org/licenses/>.
 */

import QtQuick 2.12

// A plain arrow for the keyboard's Backspace (pointing left) and Shift
// (rotated to point up) keys. It is drawn from rectangles so it needs no icon
// theme and no font glyph, and it is never translucent.
Item {
    id: arrow

    property color color: "white"
    readonly property real stroke: Math.max(2, Math.round(width * 0.12))
    readonly property real arm: width * 0.46

    width: 24
    height: width
    antialiasing: true

    Rectangle {
        x: arrow.width * 0.1
        y: (arrow.height - arrow.stroke) / 2
        width: arrow.width * 0.8
        height: arrow.stroke
        radius: height / 2
        color: arrow.color
    }

    Rectangle {
        x: arrow.width * 0.1
        y: (arrow.height - arrow.stroke) / 2
        width: arrow.arm
        height: arrow.stroke
        radius: height / 2
        color: arrow.color
        antialiasing: true
        transformOrigin: Item.Left
        rotation: 45
    }

    Rectangle {
        x: arrow.width * 0.1
        y: (arrow.height - arrow.stroke) / 2
        width: arrow.arm
        height: arrow.stroke
        radius: height / 2
        color: arrow.color
        antialiasing: true
        transformOrigin: Item.Left
        rotation: -45
    }
}
