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

// Hour and minute wheels (plus AM/PM in 12 hour mode).
Item {
    id: page

    property var pop
    property int depth: 0
    property var style
    property bool use12h: false
    property int hour: 9
    property int minute: 0
    signal accepted(int hour, int minute)
    signal cancelled()

    readonly property var hourItems: buildHours()
    readonly property var minuteItems: buildMinutes()
    readonly property var periodItems: ["AM", "PM"]
    property int selHour: hour
    property int selMinute: minute

    function pad(n) {
        return (n < 10 ? "0" : "") + n
    }

    function buildHours() {
        var out = []
        for (var h = 0; h < (use12h ? 12 : 24); h++)
            out.push(use12h ? String(h === 0 ? 12 : h) : pad(h))
        return out
    }

    function buildMinutes() {
        var out = []
        for (var m = 0; m < 60; m++)
            out.push(pad(m))
        return out
    }

    // The wheels centre in the space above the action bar.
    Item {
        id: body

        anchors {
            top: parent.top
            bottom: actions.top
            left: parent.left
            right: parent.right
        }
    }

    Row {
        id: wheels

        objectName: "timeWheels"

        anchors {
            left: parent.left
            right: parent.right
            leftMargin: page.style.controlInset
            rightMargin: page.style.inset
            verticalCenter: body.verticalCenter
        }
        spacing: Dims.w(1)

        // Large text makes the wheels taller; they never run into the bar.
        readonly property real wheelHeight: Math.min(page.style.wheelHeight, body.height)

        WheelPicker {
            objectName: "hourWheel"

            style: page.style
            items: page.hourItems
            index: page.use12h ? page.selHour % 12 : page.selHour
            height: wheels.wheelHeight
            width: (wheels.width - (page.use12h ? 2 : 1) * wheels.spacing) / (page.use12h ? 3 : 2)
            onPicked: page.selHour = page.use12h ? (page.selHour >= 12 ? 12 : 0) + index : index
        }

        WheelPicker {
            objectName: "minuteWheel"

            style: page.style
            items: page.minuteItems
            index: page.selMinute
            height: wheels.wheelHeight
            width: (wheels.width - (page.use12h ? 2 : 1) * wheels.spacing) / (page.use12h ? 3 : 2)
            onPicked: page.selMinute = index
        }

        WheelPicker {
            objectName: "periodWheel"

            visible: page.use12h
            style: page.style
            items: page.periodItems
            index: page.selHour >= 12 ? 1 : 0
            height: wheels.wheelHeight
            width: visible ? (wheels.width - 2 * wheels.spacing) / 3 : 0
            onPicked: page.selHour = (page.selHour % 12) + (index === 1 ? 12 : 0)
        }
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
        onRightClicked: page.accepted(page.selHour, page.selMinute)
    }
}
