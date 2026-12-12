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

// Hosts the view of the selected mode. Only one view exists at a time, so the
// other two cost nothing. When the app comes back to the foreground the active
// view asks the store again, which refreshes "now" and any day rollover; no
// timer is involved.
Item {
    id: host

    property var style
    property var store
    property var labels
    property bool use12h: false
    property string weekStart: "monday"
    property string mode: "upnext"
    readonly property string modeName: labels.modeNames[mode]
    signal modeClicked()
    signal addClicked(var day, int hour)
    signal eventClicked(var entry)

    function refresh() {
        store.now = new Date()
        if (loader.item)
            loader.item.requestRange()
    }

    function handleAppState(state) {
        if (state === Qt.ApplicationActive)
            refresh()
    }

    // A binding owned by this item: gone when the host is destroyed.
    readonly property int appState: Qt.application.state
    onAppStateChanged: handleAppState(appState)

    // Only the file of the selected mode is loaded: the other two views are
    // not even compiled until their mode is chosen, which keeps the first
    // frame small. setSource() hands over the initial values, so a view
    // finds its store when it completes; use12h, weekStart and modeName are
    // passed on by the change handlers below.
    readonly property string viewFile: mode === "list" ? "ListModeView.qml"
        : (mode === "day" ? "DayView.qml" : "UpNextView.qml")
    property string loadedFile: ""
    property bool ready: false

    function loadView() {
        if (!ready || loadedFile === viewFile)
            return
        loadedFile = viewFile
        var initial = { style: style, store: store, labels: labels, use12h: use12h, modeName: modeName }
        if (viewFile === "DayView.qml")
            initial.weekStart = weekStart
        loader.setSource(viewFile, initial)
    }

    onViewFileChanged: loadView()

    Component.onCompleted: {
        ready = true
        loadView()
    }

    Loader {
        id: loader

        anchors.fill: parent
    }

    Connections {
        target: loader.item

        onModeClicked: host.modeClicked()
        onAddClicked: host.addClicked(day, hour)
        onEventClicked: host.eventClicked(entry)
    }

    onUse12hChanged: {
        if (loader.item)
            loader.item.use12h = use12h
    }

    onModeNameChanged: {
        if (loader.item)
            loader.item.modeName = modeName
    }

    onWeekStartChanged: {
        if (loader.item && loadedFile === "DayView.qml")
            loader.item.weekStart = weekStart
    }
}
