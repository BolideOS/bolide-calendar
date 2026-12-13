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

// A yes/no question: a title, what it is about, Cancel in the bottom-left
// corner and the red confirm button in the bottom-right one.
Item {
    id: page

    property var pop
    property int depth: 0
    property var style
    property string title: ""
    property string message: ""
    property string confirmIcon: "ios-trash-outline"
    signal confirmed()
    signal cancelled()

    Label {
        id: heading

        objectName: "confirmTitle"

        text: page.title
        color: page.style.accent
        font.pixelSize: page.style.fontHeader
        minimumPixelSize: page.style.fontHeader * 0.6
        fontSizeMode: Text.HorizontalFit
        font.bold: true
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        width: page.style.round ? page.width * 0.55 : page.width - 2 * page.style.inset
        anchors {
            top: parent.top
            topMargin: page.style.barMargin
            horizontalCenter: parent.horizontalCenter
        }
    }

    Label {
        objectName: "confirmMessage"

        text: page.message
        color: page.style.text
        font.pixelSize: page.style.fontValue
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
        maximumLineCount: 4
        elide: Text.ElideRight
        width: page.style.round ? page.width * 0.6 : page.width - 2 * page.style.inset
        anchors {
            horizontalCenter: parent.horizontalCenter
            verticalCenter: parent.verticalCenter
        }
    }

    ActionBar {
        id: bar

        style: page.style
        rightIcon: page.confirmIcon
        rightDanger: true
        anchors {
            bottom: parent.bottom
            left: parent.left
            right: parent.right
        }
        onLeftClicked: page.cancelled()
        onRightClicked: page.confirmed()
    }
}
