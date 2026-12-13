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

// A rounded button with an optional icon and text. The item is the hit area
// (at least style.hitMin x style.hitBar by default); the drawn pill is centred
// inside it, hitGap smaller on each side, or as wide as `shapeWidth` when set.
// Colours are opaque; the pressed state swaps to a second opaque fill. Never
// dimmed or disabled.
Item {
    id: pill

    property var style
    property string text: ""
    property string iconName: ""
    property color fill: style.buttonFill
    property color pressedFill: style.buttonFillPressed
    property color contentColor: style.text
    // 0 draws the pill as wide as its content needs
    property real shapeWidth: 0
    // shrink the label to the pill instead of letting it spill out (needs shapeWidth)
    property bool fitText: false
    signal clicked()

    height: style.barHeight
    width: Math.max(style.hitMin, content.width + 2 * style.pillPadding + 2 * style.hitGap)

    Rectangle {
        id: shape

        objectName: "pillShape"

        anchors.centerIn: parent
        height: pill.style.pillHeight
        width: Math.min(pill.width - 2 * pill.style.hitGap,
                        pill.shapeWidth > 0 ? pill.shapeWidth
                            : Math.max(height, content.width + 2 * pill.style.pillPadding))
        radius: height / 2
        color: touch.pressed ? pill.pressedFill : pill.fill
    }

    Row {
        id: content

        anchors.centerIn: parent
        spacing: Dims.w(1.5)

        Icon {
            visible: pill.iconName !== ""
            name: pill.iconName
            color: pill.contentColor
            width: shape.height * 0.5
            height: width
            anchors.verticalCenter: parent.verticalCenter
        }

        Label {
            id: label

            visible: pill.text !== ""
            text: pill.text
            color: pill.contentColor
            font.pixelSize: pill.style.fontButton
            minimumPixelSize: pill.style.fontButton * 0.5
            fontSizeMode: pill.fitText ? Text.HorizontalFit : Text.FixedSize
            horizontalAlignment: Text.AlignHCenter
            elide: pill.fitText ? Text.ElideRight : Text.ElideNone
            anchors.verticalCenter: parent.verticalCenter
        }

        // A label that may not outgrow its fixed-width pill shrinks to fit,
        // so a long translation or large text never spills out of the pill.
        // The icon, when there is one, takes its share first.
        Binding {
            when: pill.fitText
            target: label
            property: "width"
            value: Math.max(0, shape.width - 2 * pill.style.pillPadding
                            - (pill.iconName !== "" ? shape.height * 0.5 + content.spacing : 0))
        }
    }

    TapArea {
        id: touch

        anchors.fill: parent
        onClicked: pill.clicked()
    }
}
