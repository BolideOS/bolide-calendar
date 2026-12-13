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

// One event: the title over a line with the time and, beside it, the location.
// Two tight lines (TightLabel) keep the row about as high as the first version,
// whose text was half this size. The title is one line: a long one shrinks to
// minTitleScale, then is elided. The current or next event gets an accent
// marker and a stronger fill; events that have ended keep the same opaque text
// but in the neutral past colour.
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
        x: row.style.rowInset / 2
        anchors.verticalCenter: parent.verticalCenter
        color: row.style.accent
    }

    Column {
        id: column

        x: row.style.rowInset + (row.emphasised ? row.style.markerWidth : 0)
        y: (row.height - height) / 2
        width: row.width - x - row.style.rowInset

        TightLabel {
            objectName: "rowTitle"
            width: parent.width
            text: row.item.entry.title
            color: row.past ? row.style.textPast : row.style.text
            font.pixelSize: row.style.fontValue
            minimumPixelSize: font.pixelSize * row.style.minTitleScale
            fontSizeMode: Text.HorizontalFit
            elide: Text.ElideRight
        }

        Item {
            id: detail

            width: parent.width
            height: timeLabel.height

            TightLabel {
                id: timeLabel

                objectName: "rowTime"
                width: Math.min(implicitWidth, detail.width)
                text: row.item.time
                color: row.emphasised ? row.style.accent : (row.past ? row.style.textPast : row.style.text)
                font.pixelSize: row.style.fontTime
                lineBox: 1.08
            }

            // Whatever room the time leaves; too little to read is not shown
            // (the location is in the detail page).
            TightLabel {
                objectName: "rowLocation"
                x: timeLabel.width + row.style.fontSmall * 0.6
                width: detail.width - x
                anchors.verticalCenter: timeLabel.verticalCenter
                visible: text !== "" && width >= row.style.fontSmall * 3
                text: row.item.entry.location
                color: row.style.textPast
                font.pixelSize: row.style.fontSmall
            }
        }
    }

    TapArea {
        id: touch

        anchors.fill: parent
        onClicked: row.clicked()
    }
}
