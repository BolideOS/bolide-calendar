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

// A snapping wheel of text items with an opaque selection band. The selected
// entry is always the one in the band; every item is fully opaque (no fading
// toward the edges). `items` must keep its length while the wheel is shown,
// because replacing a ListView model resets its current index.
Item {
    id: wheel

    property var style
    property var items: []
    property int index: 0
    // Emitted when the user settles the wheel on another entry.
    signal picked(int index)

    implicitHeight: style.wheelHeight
    clip: true

    onIndexChanged: {
        if (list.currentIndex !== index)
            list.currentIndex = index
    }

    Rectangle {
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
        }
        height: wheel.style.wheelItemHeight
        radius: height / 4
        color: wheel.style.buttonFill
    }

    ListView {
        id: list

        anchors.fill: parent
        model: wheel.items
        snapMode: ListView.SnapToItem
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: (height - wheel.style.wheelItemHeight) / 2
        preferredHighlightEnd: (height + wheel.style.wheelItemHeight) / 2
        highlightMoveDuration: 0
        boundsBehavior: Flickable.StopAtBounds
        currentIndex: wheel.index
        onCurrentIndexChanged: {
            if (currentIndex >= 0 && currentIndex !== wheel.index)
                wheel.picked(currentIndex)
        }

        delegate: Item {
            width: list.width
            height: wheel.style.wheelItemHeight

            Label {
                anchors.centerIn: parent
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                color: wheel.style.text
                font.pixelSize: wheel.style.fontWheel
                minimumPixelSize: wheel.style.fontWheel * 0.5
                fontSizeMode: Text.HorizontalFit
                elide: Text.ElideNone
            }

            TapArea {
                anchors.fill: parent
                onClicked: list.currentIndex = index
            }
        }
    }
}
