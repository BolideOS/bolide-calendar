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

// Day, month and year wheels. With `allowNever` an extra button clears the
// date (used by the repeat "Until" row).
Item {
    id: page

    property var pop
    property int depth: 0
    property var style
    property var labels
    property var date: new Date()
    property bool allowNever: false
    signal accepted(var date)
    signal cleared()
    signal cancelled()

    readonly property int firstYear: Math.min(date.getFullYear(), new Date().getFullYear()) - 1
    readonly property var dayItems: range(1, 31)
    readonly property var monthItems: labels.monthsShort
    readonly property var yearItems: range(firstYear, Math.max(firstYear + 12, date.getFullYear() + 1))
    property int selDay: date.getDate()
    property int selMonth: date.getMonth()
    property int selYear: date.getFullYear()

    function range(from, to) {
        var out = []
        for (var i = from; i <= to; i++)
            out.push(String(i))
        return out
    }

    // A day past the end of the chosen month (31 February) lands on its last day.
    function result() {
        var last = Logic.daysInMonth(selYear, selMonth)
        return new Date(selYear, selMonth, Math.min(selDay, last))
    }

    PillButton {
        id: never

        objectName: "neverButton"

        visible: page.allowNever
        style: page.style
        text: page.labels.never
        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
            topMargin: page.style.controlTop
        }
        onClicked: page.cleared()
    }

    ActionBar {
        id: actions

        style: page.style
        anchors {
            bottom: parent.bottom
            left: parent.left
            right: parent.right
        }
        onLeftClicked: page.cancelled()
        onRightClicked: page.accepted(page.result())
    }

    // The wheels centre in the space between the button and the action bar.
    Item {
        id: body

        anchors {
            top: page.allowNever ? never.bottom : parent.top
            bottom: actions.top
            left: parent.left
            right: parent.right
        }
    }

    Row {
        id: wheels

        objectName: "dateWheels"

        anchors {
            left: parent.left
            right: parent.right
            leftMargin: page.style.controlInset
            rightMargin: page.style.inset
            verticalCenter: body.verticalCenter
        }
        spacing: Dims.w(1)

        // Each wheel is one touch target, so none is narrower than the hit
        // floor; what is left over goes mostly to the month and the year.
        readonly property real base: Math.min(page.style.hitMin, (width - 2 * spacing) / 3)
        readonly property real extra: Math.max(0, width - 2 * spacing - 3 * base)
        // Large text makes the wheels taller; they never run into the bars.
        readonly property real wheelHeight: Math.min(page.style.wheelHeight, body.height)

        WheelPicker {
            objectName: "dayWheel"

            style: page.style
            items: page.dayItems
            index: page.selDay - 1
            height: wheels.wheelHeight
            width: wheels.base + wheels.extra * 0.2
            onPicked: page.selDay = index + 1
        }

        WheelPicker {
            objectName: "monthWheel"

            style: page.style
            items: page.monthItems
            index: page.selMonth
            height: wheels.wheelHeight
            width: wheels.base + wheels.extra * 0.4
            onPicked: page.selMonth = index
        }

        WheelPicker {
            objectName: "yearWheel"

            style: page.style
            items: page.yearItems
            index: page.selYear - page.firstYear
            height: wheels.wheelHeight
            width: wheels.base + wheels.extra * 0.4
            onPicked: page.selYear = page.firstYear + index
        }
    }
}
