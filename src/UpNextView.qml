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

// Up Next: what is coming in the next seven days, grouped under day headers.
Item {
    id: view

    property var style
    property var store
    property var labels
    property bool use12h: false
    property string modeName: ""
    signal modeClicked()
    signal addClicked(var day, int hour)
    signal eventClicked(var entry)

    readonly property var rows: Logic.upNextRows(store.entries, store.now, labels, use12h)

    function requestRange() {
        var range = Logic.upNextRange(new Date())
        store.request(range.start, range.end)
    }

    Component.onCompleted: {
        store.now = new Date()
        requestRange()
    }

    ModeBar {
        id: modeBar

        style: view.style
        modeName: view.modeName
        caption: Logic.formatDate(view.store.now, view.labels)
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        onClicked: view.modeClicked()
    }

    BottomBar {
        id: bottomBar

        style: view.style
        anchors {
            bottom: parent.bottom
            left: parent.left
            right: parent.right
        }
        onAddClicked: view.addClicked(new Date(), -1)
    }

    EventList {
        objectName: "eventList"

        style: view.style
        rows: view.rows
        now: view.store.now
        anchors {
            top: modeBar.bottom
            bottom: bottomBar.top
            left: parent.left
            right: parent.right
            leftMargin: view.style.inset
            rightMargin: view.style.inset
        }
        onEventClicked: view.eventClicked(entry)
    }

    EmptyNote {
        objectName: "emptyNote"

        visible: view.store.loaded && view.rows.length === 0
        style: view.style
        text: view.labels.nothingComing
        anchors {
            centerIn: parent
        }
        width: parent.width - 2 * view.style.inset
    }
}
