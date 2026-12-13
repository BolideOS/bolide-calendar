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

// A pushed page offering a short list of choices, one tap each. The current
// choice is marked with a check; a "danger" option is filled red.
Item {
    id: page

    property var pop
    property int depth: 0
    property var style
    property string title: ""
    // [{value: ..., text: "...", danger: false}]
    property var options: []
    property var current: null
    // A cancelable page has a cancel button in the bottom-left corner.
    property bool cancelable: false
    signal chosen(var value)
    signal cancelled()

    Label {
        id: heading

        objectName: "choiceTitle"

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

    ListView {
        id: list

        objectName: "choiceList"

        clip: true
        spacing: page.style.rowGap
        model: page.options
        boundsBehavior: Flickable.StopAtBounds
        anchors {
            top: heading.bottom
            // Rows are controls: the first one starts below the edge band
            topMargin: Math.max(Dims.h(1.5), page.style.controlTop - heading.y - heading.height)
            bottom: page.cancelable ? bar.top : parent.bottom
            bottomMargin: page.cancelable ? 0 : (page.style.round ? Dims.h(16) : page.style.barMargin)
            left: parent.left
            right: parent.right
            leftMargin: page.style.inset
            rightMargin: page.style.inset
        }

        delegate: Rectangle {
            readonly property bool selected: modelData.value === page.current

            width: list.width
            height: Math.max(page.style.hitBar, page.style.fieldHeight, label.implicitHeight + 2 * page.style.rowPadding)
            radius: page.style.rowRadius
            color: touch.pressed ? (modelData.danger ? page.style.dangerFillPressed : page.style.buttonFillPressed)
                : (modelData.danger ? page.style.dangerFill : (selected ? page.style.primaryFill : page.style.buttonFill))

            Label {
                id: label

                anchors {
                    left: parent.left
                    right: check.left
                    verticalCenter: parent.verticalCenter
                    leftMargin: page.style.pillPadding
                    rightMargin: Dims.w(1)
                }
                text: modelData.text
                color: page.style.text
                font.pixelSize: page.style.fontTitle
                minimumPixelSize: page.style.fontTitle * 0.5
                fontSizeMode: Text.HorizontalFit
                elide: Text.ElideRight
            }

            Icon {
                id: check

                visible: parent.selected
                name: "ios-checkmark"
                color: page.style.text
                width: visible ? page.style.iconSize : 0
                height: page.style.iconSize
                anchors {
                    right: parent.right
                    rightMargin: page.style.pillPadding
                    verticalCenter: parent.verticalCenter
                }
            }

            TapArea {
                id: touch

                anchors.fill: parent
                onClicked: page.chosen(modelData.value)
            }
        }
    }

    ActionBar {
        id: bar

        objectName: "choiceBar"

        visible: page.cancelable
        style: page.style
        showRight: false
        anchors {
            bottom: parent.bottom
            left: parent.left
            right: parent.right
        }
        onLeftClicked: page.cancelled()
    }
}
