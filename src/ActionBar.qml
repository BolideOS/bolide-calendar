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

// The bottom bar of a page: up to two big icon buttons, cancel or delete in
// the bottom-left corner and confirm or edit in the bottom-right one, a gap
// apart (the left one starts right of the shell's edge band). Never dimmed;
// a button that does not apply is hidden and the other stays in its corner.
Item {
    id: bar

    property var style
    property string leftIcon: "ios-close"
    property string rightIcon: "ios-checkmark"
    property bool leftDanger: false
    property bool rightDanger: false
    property bool showLeft: true
    property bool showRight: true
    signal leftClicked()
    signal rightClicked()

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
            objectName: "leftButton"

            visible: bar.showLeft
            style: bar.style
            width: bar.style.cornerWidth
            shapeWidth: width
            anchors.left: parent.left
            iconName: bar.leftIcon
            fill: bar.leftDanger ? bar.style.dangerFill : bar.style.buttonFill
            pressedFill: bar.leftDanger ? bar.style.dangerFillPressed : bar.style.buttonFillPressed
            onClicked: bar.leftClicked()
        }

        PillButton {
            objectName: "rightButton"

            visible: bar.showRight
            style: bar.style
            width: bar.style.cornerWidth
            shapeWidth: width
            anchors.right: parent.right
            iconName: bar.rightIcon
            fill: bar.rightDanger ? bar.style.dangerFill : bar.style.primaryFill
            pressedFill: bar.rightDanger ? bar.style.dangerFillPressed : bar.style.primaryFillPressed
            onClicked: bar.rightClicked()
        }
    }
}
