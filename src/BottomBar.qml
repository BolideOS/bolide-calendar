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

// Bottom bar of the three views: an optional "Today" button in the bottom-left
// corner and the Add button in the bottom-right one, a gap apart. Add keeps its
// corner when Today is not shown.
Item {
    id: bar

    property var style
    property bool showToday: false
    property string todayText: "Today"
    signal todayClicked()
    signal addClicked()

    height: style.bottomBarHeight

    Item {
        id: buttons

        width: bar.style.barWidth
        height: bar.style.barHeight
        x: bar.style.round ? (bar.width - width) / 2 : bar.width - width
        anchors {
            bottom: parent.bottom
            bottomMargin: bar.style.bottomMargin
        }

        PillButton {
            objectName: "todayButton"

            visible: bar.showToday
            style: bar.style
            width: bar.style.cornerWidth
            shapeWidth: width
            fitText: true
            anchors.left: parent.left
            text: bar.todayText
            onClicked: bar.todayClicked()
        }

        PillButton {
            objectName: "addButton"

            style: bar.style
            width: bar.style.cornerWidth
            shapeWidth: width
            anchors.right: parent.right
            iconName: "ios-add"
            fill: bar.style.primaryFill
            pressedFill: bar.style.primaryFillPressed
            onClicked: bar.addClicked()
        }
    }
}
