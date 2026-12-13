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

// One row of the event form: a small caption over the current value, or a
// caption with an on/off switch. The switch is drawn here (opaque track and
// knob, no animation) instead of using the stock control. Its lines are
// TightLabels, so the row is as high as the first version's (hit floor).
Rectangle {
    id: row

    property var style
    property string title: ""
    property string value: ""
    property bool isSwitch: false
    property bool checked: false
    signal clicked()

    height: Math.max(style.hitBar, textColumn.height + 2 * style.formRowPadding)
    radius: style.rowRadius
    color: touch.pressed ? style.buttonFillPressed : style.buttonFill

    Column {
        id: textColumn

        anchors {
            left: parent.left
            right: row.isSwitch ? track.left : parent.right
            verticalCenter: parent.verticalCenter
            leftMargin: row.style.pillPadding
            rightMargin: row.style.pillPadding
        }

        // A switch row is one line, so its label is the big one
        TightLabel {
            width: parent.width
            text: row.title
            color: row.isSwitch ? row.style.text : row.style.textPast
            font.pixelSize: row.isSwitch ? row.style.fontValue : row.style.fontSmall
            minimumPixelSize: font.pixelSize * 0.6
            fontSizeMode: Text.HorizontalFit
            elide: Text.ElideRight
        }

        // One line: a long value shrinks (to 60%) instead of wrapping, so the
        // rows of the form keep one height.
        TightLabel {
            visible: text !== ""
            width: parent.width
            text: row.value
            color: row.style.text
            font.pixelSize: row.style.fontValue
            minimumPixelSize: row.style.fontValue * 0.6
            fontSizeMode: Text.HorizontalFit
            elide: Text.ElideRight
        }
    }

    Rectangle {
        id: track

        visible: row.isSwitch
        width: row.style.switchWidth
        height: row.style.switchHeight
        radius: height / 2
        color: row.checked ? row.style.primaryFill : row.style.switchOff
        anchors {
            right: parent.right
            rightMargin: row.style.pillPadding
            verticalCenter: parent.verticalCenter
        }

        Rectangle {
            width: parent.height - 4
            height: width
            radius: width / 2
            y: 2
            x: row.checked ? parent.width - width - 2 : 2
            color: "#FFFFFF"
        }
    }

    TapArea {
        id: touch

        anchors.fill: parent
        onClicked: row.clicked()
    }
}
