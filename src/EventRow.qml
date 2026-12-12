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
import org.asteroid.controls 1.0
import "CalendarLogic.js" as Logic

// One event: time over title over location. The current or next event gets
// an accent marker and a stronger fill; events that have ended keep the same
// opaque text but in the neutral past colour.
Rectangle {
    id: row

    property var style
    property var item
    property var now: new Date()
    readonly property bool emphasised: item.marker !== ""
    readonly property bool past: Logic.isEnded(item.entry, now)
    signal clicked()

    height: Math.max(column.height + 2 * style.rowPadding, style.hitBar)
    radius: style.rowRadius
    color: touch.pressed ? style.buttonFill : (emphasised ? style.rowFillActive : style.rowFill)

    Rectangle {
        visible: row.emphasised
        width: row.style.markerWidth
        height: row.height - 2 * row.style.rowPadding
        radius: width / 2
        x: row.style.rowPadding / 2
        anchors.verticalCenter: parent.verticalCenter
        color: row.style.accent
    }

    Column {
        id: column

        x: row.style.rowPadding + (row.emphasised ? row.style.markerWidth : 0)
        y: row.style.rowPadding
        width: row.width - x - row.style.rowPadding
        spacing: Dims.h(0.4)

        Label {
            width: parent.width
            text: row.item.time
            color: row.emphasised ? row.style.accent : (row.past ? row.style.textPast : row.style.text)
            font.pixelSize: row.style.fontTime
        }

        Label {
            width: parent.width
            text: row.item.entry.title
            color: row.past ? row.style.textPast : row.style.text
            font.pixelSize: row.style.fontTitle
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }

        Label {
            visible: text !== ""
            width: parent.width
            text: row.item.entry.location
            color: row.style.textPast
            font.pixelSize: row.style.fontSmall
        }
    }

    TapArea {
        id: touch

        anchors.fill: parent
        onClicked: row.clicked()
    }
}
