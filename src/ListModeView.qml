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

// List: every day that has events, from two weeks back to two years ahead.
// Only a window of that range is loaded. It grows one month at a time when
// the user reaches the bottom (or the top again, after a long scroll), and
// once it holds more than Logic.LIST_WINDOW_ROWS rows the side the user has
// scrolled away from is released, so a large calendar costs neither time nor
// memory. Today returns to the initial window.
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

    // A day key, not a Date, so a refresh on the same day does not rebuild.
    readonly property string todayKey: Logic.dayKey(store.now)
    readonly property var today: Logic.parseDayKey(todayKey)
    // The loaded range, replaced as one value so that everything derived
    // from it (the rows above all) is evaluated once per change.
    property var window: ({
        begin: Logic.listBegin(Logic.startOfDay(new Date())),
        end: Logic.listInitialEnd(Logic.startOfDay(new Date()))
    })
    readonly property var loadedBegin: window.begin
    readonly property var loadedEnd: window.end
    readonly property var limit: Logic.listLimit(today)
    readonly property bool atLimit: loadedEnd >= limit
    readonly property bool atFloor: loadedBegin <= Logic.listBegin(today)
    readonly property var rows: Logic.listRows(store.entries, today, window.end, labels, use12h, window.begin)
    property bool started: false
    // A window change is being applied; the store's own signals are ignored
    // until it returns.
    property bool changing: false
    // Today was asked for while the window had moved: place the list on today
    // once the initial window has loaded.
    property bool jumpPending: false

    function currentWindow() {
        return { begin: window.begin, end: window.end }
    }

    function setWindow(win) {
        changing = true
        window = { begin: win.begin, end: win.end }
        requestRange()
        changing = false
    }

    function topDay() {
        var key = list.topDayKey()
        return key === "" ? null : Logic.parseDayKey(key)
    }

    function extend() {
        setWindow(Logic.listGrowForward(currentWindow(), today, rows.length, topDay()))
        settle()
    }

    function extendBack() {
        var win = Logic.listGrowBackward(currentWindow(), today, rows.length, topDay())
        if (win !== null)
            setWindow(win)
    }

    function requestRange() {
        store.request(window.begin, window.end)
    }

    function jumpToToday() {
        var initial = Logic.listInitialWindow(today)
        if (Logic.sameWindow(currentWindow(), initial)) {
            list.reset()
            return
        }
        jumpPending = true
        setWindow(initial)
        settleJump()
    }

    // The initial window is loaded: put the list on today.
    function settleJump() {
        if (jumpPending && store.loaded) {
            jumpPending = false
            list.reset()
            settle()
        }
    }

    // New rows were just assigned: lay them out so atYEnd is current, then
    // see whether the list still ends on screen.
    function settle() {
        if (!started || changing || jumpPending || !store.loaded || atLimit)
            return
        list.forceLayout()
        extendIfAtEnd()
    }

    // The list is at its end and the store has what it was asked for.
    function extendIfAtEnd() {
        if (started && !changing && !jumpPending && store.loaded && list.atYEnd && !atLimit)
            extend()
    }

    // The user stopped scrolling at the top of a window that starts later
    // than the earliest day.
    function extendIfAtStart() {
        if (started && !changing && !jumpPending && store.loaded && list.atYBeginning && !atFloor)
            extendBack()
    }

    // The store answered. This runs from the store's own signal and never
    // from a binding: a window change made here asks the store again, which
    // inside a binding that depends on its answer is a binding loop.
    function storeAnswered() {
        if (!store.loaded || changing)
            return
        if (jumpPending)
            settleJump()
        else
            settle()
    }

    Connections {
        target: view.store
        onAnswered: view.storeAnswered()
    }

    Component.onCompleted: {
        store.now = new Date()
        requestRange()
        started = true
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
        showToday: true
        todayText: view.labels.today
        anchors {
            bottom: parent.bottom
            left: parent.left
            right: parent.right
        }
        onTodayClicked: view.jumpToToday()
        onAddClicked: view.addClicked(new Date(), -1)
    }

    EventList {
        id: list

        objectName: "eventList"

        onAtYEndChanged: {
            if (!list.placing)
                view.extendIfAtEnd()
        }
        onMovementEnded: view.extendIfAtStart()

        style: view.style
        rows: view.rows
        now: view.store.now
        initialDay: view.today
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

        visible: view.store.loaded && view.atLimit && view.rows.length === 0
        style: view.style
        text: view.labels.noEvents
        anchors {
            centerIn: parent
        }
        width: parent.width - 2 * view.style.inset
    }
}
