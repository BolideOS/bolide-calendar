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

// One event: title, date, time, repeat and location (only when set), with
// Edit and Delete.
Item {
    id: page

    property var pop
    property int depth: 0
    property var style
    property var labels
    property var enums
    property var store
    property bool use12h: false
    property var entry
    signal editClicked()
    signal deleteClicked()

    readonly property var when: Logic.detailTime(entry, use12h, labels)
    readonly property string repeat: Logic.repeatSummary(entry, enums, labels)

    // A deep link pins its day in the store; let go of it with the page.
    Component.onDestruction: {
        if (store)
            store.unpin()
    }

    Flickable {
        id: flick

        objectName: "detailFlick"

        clip: true
        contentWidth: width
        contentHeight: column.height
        boundsBehavior: Flickable.StopAtBounds
        anchors {
            top: parent.top
            topMargin: page.style.round ? Dims.h(14) : page.style.barMargin
            bottom: actions.top
            left: parent.left
            right: parent.right
            leftMargin: page.style.inset
            rightMargin: page.style.inset
        }

        Column {
            id: column

            width: flick.width
            spacing: Dims.h(0.8)

            Label {
                objectName: "detailTitle"

                width: parent.width
                text: page.entry.title
                color: page.style.text
                font.pixelSize: page.style.fontTitle
                font.bold: true
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            }

            Label {
                objectName: "detailDate"

                width: parent.width
                text: page.when.date
                color: page.style.accent
                font.pixelSize: page.style.fontTime
                wrapMode: Text.Wrap
            }

            Label {
                objectName: "detailTime"

                width: parent.width
                text: page.when.time
                color: page.style.text
                font.pixelSize: page.style.fontValue
                wrapMode: Text.Wrap
            }

            Label {
                objectName: "detailRepeat"

                visible: page.repeat !== ""
                width: parent.width
                text: page.repeat
                color: page.style.textPast
                font.pixelSize: page.style.fontTime
                wrapMode: Text.Wrap
            }

            Label {
                objectName: "detailLocation"

                visible: page.entry.location !== ""
                width: parent.width
                text: page.entry.location
                color: page.style.textPast
                font.pixelSize: page.style.fontTime
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            }
        }
    }

    ActionBar {
        id: actions

        style: page.style
        leftIcon: "ios-trash-outline"
        leftDanger: true
        rightIcon: "ios-create-outline"
        showLeft: !page.entry.readOnly
        showRight: !page.entry.readOnly
        anchors {
            bottom: parent.bottom
            left: parent.left
            right: parent.right
        }
        onLeftClicked: page.deleteClicked()
        onRightClicked: page.editClicked()
    }
}
