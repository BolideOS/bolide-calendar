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

// A vertically scrolling list of day headers and event rows. `rows` is the
// flat array built by CalendarLogic. When it is replaced (a new chunk loaded,
// the store changed) the row at the top of the view stays at the top.
// The delegates carry their row key so the anchor can be found again.
ListView {
    id: view

    property var style
    property var rows: []
    property var now: new Date()
    // The first placement scrolls to the first day header at or after this
    // day; null starts at the top.
    property var initialDay: null
    property bool positioned: false
    // True while place() swaps the model: atYEnd flips then because the rows
    // were replaced, not because the user scrolled, and a view must not act on it.
    property bool placing: false
    signal eventClicked(var entry)

    clip: true
    spacing: style.rowGap
    boundsBehavior: Flickable.StopAtBounds
    footer: Item {
        width: 1
        height: view.style.rowGap
    }

    // The delegate nearest the top edge, as {key, offset}.
    function topAnchor() {
        var best = null
        for (var i = 0; i < contentItem.children.length; i++) {
            var c = contentItem.children[i]
            if (c.rowKey === undefined || c.y + c.height <= contentY)
                continue
            if (best === null || c.y < best.y)
                best = c
        }
        return best === null ? null : { key: best.rowKey, dayKey: best.rowDay, offset: contentY - best.y }
    }

    // The day of the row at the top edge, as a day key; "" when empty.
    function topDayKey() {
        var anchor = topAnchor()
        return anchor === null ? "" : anchor.dayKey
    }

    function reset() {
        positioned = false
        place()
    }

    function place() {
        placing = true
        swapRows()
        placing = false
    }

    function swapRows() {
        if (rows.length === 0) {
            model = []
            return
        }
        // atYEnd changes before the view has built the delegates for the new
        // position, so lay them out first or the anchor may not be found.
        if (positioned)
            forceLayout()
        var anchor = positioned ? topAnchor() : null
        var keepY = contentY
        model = rows
        var target = -1
        if (anchor !== null) {
            for (var i = 0; i < rows.length; i++) {
                if (rows[i].key === anchor.key) {
                    target = i
                    break
                }
            }
        }
        if (target >= 0) {
            positionViewAtIndex(target, ListView.Beginning)
            contentY = Math.max(originY, contentY + anchor.offset)
        } else if (positioned) {
            // No delegate was at the top (or its row went away): stay where
            // the list was rather than jumping to today.
            contentY = Math.max(originY, keepY)
        } else {
            var first = 0
            if (initialDay !== null) {
                first = Logic.rowIndexForDay(rows, initialDay)
                if (first < 0)
                    first = rows.length - 1
            }
            positionViewAtIndex(first, ListView.Beginning)
        }
        positioned = true
    }

    onRowsChanged: place()

    delegate: Loader {
        id: cell

        readonly property var rowItem: modelData
        readonly property string rowKey: modelData.key
        readonly property string rowDay: modelData.dayKey ? modelData.dayKey : ""

        width: view.width
        sourceComponent: rowItem.kind === "header" ? headerComponent : eventComponent

        Component {
            id: headerComponent

            DayHeader {
                width: cell.width
                style: view.style
                text: cell.rowItem.label
                today: cell.rowItem.isToday
            }
        }

        Component {
            id: eventComponent

            EventRow {
                width: cell.width
                style: view.style
                item: cell.rowItem
                now: view.now
                onClicked: view.eventClicked(cell.rowItem.entry)
            }
        }
    }
}
