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

// Day: one day as an hour timeline. A strip of all-day events sits on top,
// overlapping events share up to two columns (the rest collapse into a "+N"
// chip) and a red line marks now when the day is today. Swiping sideways
// changes day; tapping an empty hour adds an event at that hour.
Item {
    id: view

    property var style
    property var store
    property var labels
    property bool use12h: false
    property string weekStart: "monday"
    property string modeName: ""
    property var day: Logic.startOfDay(new Date())
    property string positionedKey: ""
    property bool started: false
    signal modeClicked()
    signal addClicked(var day, int hour)
    signal eventClicked(var entry)

    readonly property var layout: Logic.layoutDay(store.entries, day, {})
    // The seven days of the strip. The strip keeps its seven delegates and
    // only their dates change when the day does.
    readonly property var week: Logic.weekDays(day, weekStart)
    readonly property bool isToday: Logic.sameDay(day, store.now)
    readonly property bool ready: started && store.loaded && flick.height > 0
    // One chip as tall as a button: the first all-day event, with a "+N" for
    // the others (they are all listed in the List and Up Next modes).
    readonly property real allDayHeight: layout.allDay.length === 0 ? 0
        : style.barHeight + 2 * Dims.h(0.8)
    // The week strip is only an overview (the day buttons and a sideways
    // swipe change day; its cells are too small to tap) and only fits when the
    // timeline keeps a usable share of the screen. Large text on a small
    // display hides it.
    readonly property bool showStrip: height - modeBar.height - style.bottomBarHeight
        - allDayHeight - style.stripHeight - Dims.h(2) >= height * 0.35

    function requestRange() {
        store.request(day, day)
    }

    function goTo(target) {
        day = Logic.startOfDay(target)
    }

    onDayChanged: {
        if (started)
            requestRange()
    }

    onReadyChanged: scrollToStart()

    function scrollToStart() {
        var key = Logic.dayKey(day)
        if (!ready || positionedKey === key)
            return
        positionedKey = key
        var minute = Logic.dayScrollMinute(layout, isToday, store.now)
        var target = minute / 60 * style.hourHeight
        flick.contentY = Math.max(0, Math.min(target, flick.contentHeight - flick.height))
    }

    function hourText(h) {
        if (use12h)
            return (h % 12 === 0 ? 12 : h % 12) + " " + (h < 12 ? "AM" : "PM")
        return (h < 10 ? "0" : "") + h + ":00"
    }

    function timelineX() {
        return style.hourLabelWidth + Dims.w(1.5)
    }

    function blockRect(b) {
        var areaX = timelineX()
        var w = (timeline.width - areaX) / b.cols
        return {
            x: areaX + b.col * w + 1,
            y: b.startMin / 60 * style.hourHeight + 1,
            width: w - 2,
            height: Math.max((b.visualEnd - b.startMin) / 60 * style.hourHeight - 2, style.fontSmall * 1.5)
        }
    }

    function chipRect(c) {
        var w = style.fontSmall * 2.4
        return {
            x: timeline.width - w - 1,
            y: c.startMin / 60 * style.hourHeight + 1,
            width: w,
            height: style.chipHeight
        }
    }

    function inside(r, x, y) {
        return x >= r.x && x <= r.x + r.width && y >= r.y && y <= r.y + r.height
    }

    // A press and release on the timeline: a sideways swipe changes day, a
    // short tap opens the event under it or adds one at that hour.
    function touchEnded(px, py, rx, ry) {
        var dx = rx - px
        var dy = ry - py
        var slop = style.tapSlop
        if (Math.abs(dx) > view.width * 0.25 && Math.abs(dx) > 2 * Math.abs(dy)) {
            var screenX = touch.mapToItem(view, px, py).x
            if (screenX > view.width * 0.12 && screenX < view.width * 0.88)
                goTo(Logic.addDays(day, dx < 0 ? 1 : -1))
            return
        }
        if (Math.abs(dx) > slop || Math.abs(dy) > slop)
            return
        var i
        for (i = 0; i < layout.chips.length; i++)
            if (inside(chipRect(layout.chips[i]), rx, ry))
                return
        for (i = 0; i < layout.blocks.length; i++) {
            if (inside(blockRect(layout.blocks[i]), rx, ry)) {
                eventClicked(layout.blocks[i].entry)
                return
            }
        }
        var hour = Math.max(0, Math.min(23, Math.floor(ry / style.hourHeight)))
        addClicked(day, hour)
    }

    Component.onCompleted: {
        store.now = new Date()
        started = true
        requestRange()
        scrollToStart()
    }

    ModeBar {
        id: modeBar

        style: view.style
        modeName: view.modeName
        caption: Logic.formatDate(view.day, view.labels)
        captionColor: view.isToday ? view.style.accent : view.style.text
        showNav: true
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        onClicked: view.modeClicked()
        onPreviousClicked: view.goTo(Logic.addDays(view.day, -1))
        onNextClicked: view.goTo(Logic.addDays(view.day, 1))
    }

    Row {
        id: strip

        objectName: "weekStrip"

        visible: view.showStrip
        height: visible ? view.style.stripHeight : 0
        anchors {
            top: modeBar.bottom
            left: parent.left
            right: parent.right
            leftMargin: view.style.controlInset
            rightMargin: view.style.controlInset
        }

        Repeater {
            model: 7

            Item {
                readonly property var date: view.week[index]
                readonly property bool selected: Logic.sameDay(date, view.day)

                width: strip.width / 7
                height: strip.height

                Rectangle {
                    visible: parent.selected
                    anchors.centerIn: parent
                    width: Math.min(parent.width, parent.height * 1.3)
                    height: parent.height
                    radius: height / 2
                    color: view.style.accent
                }

                Label {
                    anchors.centerIn: parent
                    text: parent.date.getDate()
                    color: parent.selected ? view.style.fieldText
                        : (Logic.sameDay(parent.date, view.store.now) ? view.style.accent : view.style.text)
                    font.pixelSize: view.style.fontSmall
                    font.bold: parent.selected
                    elide: Text.ElideNone
                }
            }
        }
    }

    // The first all-day event as one wide button; "+N" tells how many more
    // there are.
    Item {
        id: allDay

        objectName: "allDayStrip"

        readonly property var entry: view.layout.allDay.length > 0 ? view.layout.allDay[0] : null
        readonly property int more: view.layout.allDay.length - 1

        visible: view.layout.allDay.length > 0
        height: visible ? view.style.barHeight : 0
        anchors {
            top: strip.bottom
            topMargin: visible ? Dims.h(0.8) : 0
            left: parent.left
            right: parent.right
            leftMargin: view.style.controlInset
            rightMargin: view.style.inset
        }

        Rectangle {
            anchors {
                fill: parent
                topMargin: view.style.hitGap
                bottomMargin: view.style.hitGap
            }
            radius: height / 2
            color: allDayTouch.pressed ? view.style.rowFill : view.style.rowFillActive

            Label {
                anchors {
                    fill: parent
                    leftMargin: view.style.pillPadding
                    rightMargin: view.style.pillPadding
                }
                verticalAlignment: Text.AlignVCenter
                text: allDay.entry ? allDay.entry.title + (allDay.more > 0 ? "  +" + allDay.more : "") : ""
                color: view.style.accent
                font.pixelSize: view.style.fontButton
                elide: Text.ElideRight
            }
        }

        TapArea {
            id: allDayTouch

            objectName: "allDayButton"

            anchors.fill: parent
            onClicked: view.eventClicked(allDay.entry)
        }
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
        onTodayClicked: view.goTo(new Date())
        onAddClicked: view.addClicked(view.day, -1)
    }

    Flickable {
        id: flick

        objectName: "timelineFlick"

        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: timeline.height
        clip: true
        onHeightChanged: view.scrollToStart()
        anchors {
            top: allDay.bottom
            topMargin: Dims.h(0.8)
            bottom: bottomBar.top
            left: parent.left
            right: parent.right
            leftMargin: view.style.inset
            rightMargin: view.style.inset
        }

        Item {
            id: timeline

            width: flick.width
            height: 24 * view.style.hourHeight

            Repeater {
                model: 24

                Item {
                    y: index * view.style.hourHeight
                    width: timeline.width
                    height: view.style.hourHeight

                    Rectangle {
                        x: view.timelineX()
                        width: parent.width - x
                        height: 1
                        color: view.style.line
                    }

                    Label {
                        x: 0
                        y: -height / 2
                        width: view.style.hourLabelWidth
                        text: view.hourText(index)
                        color: view.style.textPast
                        font.pixelSize: view.style.fontSmall
                        minimumPixelSize: view.style.fontSmall * 0.6
                        fontSizeMode: Text.HorizontalFit
                        elide: Text.ElideNone
                    }
                }
            }

            Repeater {
                model: view.layout.blocks

                Rectangle {
                    readonly property var rect: view.blockRect(modelData)
                    readonly property bool past: view.isToday && Logic.isEnded(modelData.entry, view.store.now)

                    x: rect.x
                    y: rect.y
                    width: rect.width
                    height: rect.height
                    radius: Dims.l(1.5)
                    color: past ? view.style.blockPastFill : view.style.blockFill

                    Column {
                        id: blockText

                        // A line is about 1.4 fonts high; only whole lines are
                        // shown, so no line is cut in half.
                        readonly property real lineHeight: view.style.fontSmall * 1.4
                        readonly property bool showTime: height >= lineHeight * 2.2
                        readonly property int titleLines: Math.max(1, Math.min(2,
                            Math.floor(height / lineHeight) - (showTime ? 1 : 0)))

                        anchors {
                            fill: parent
                            leftMargin: Dims.l(1.5)
                            rightMargin: Dims.l(1.5)
                            topMargin: Dims.l(0.5)
                        }
                        clip: true

                        Label {
                            width: parent.width
                            text: modelData.entry.title
                            color: view.style.text
                            font.pixelSize: view.style.fontSmall
                            elide: Text.ElideRight
                            maximumLineCount: blockText.titleLines
                            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                        }

                        Label {
                            visible: blockText.showTime
                            width: parent.width
                            text: Logic.formatTime(modelData.entry.start, view.use12h)
                            color: view.style.text
                            font.pixelSize: view.style.fontSmall
                            elide: Text.ElideRight
                        }
                    }
                }
            }

            Repeater {
                model: view.layout.chips

                Rectangle {
                    readonly property var rect: view.chipRect(modelData)

                    x: rect.x
                    y: rect.y
                    width: rect.width
                    height: rect.height
                    radius: height / 2
                    color: view.style.primaryFill

                    Label {
                        anchors.centerIn: parent
                        text: "+" + modelData.count
                        color: view.style.text
                        font.pixelSize: view.style.fontSmall
                        elide: Text.ElideNone
                    }
                }
            }

            Item {
                visible: view.isToday
                y: Logic.minutesOfDay(view.store.now) / 60 * view.style.hourHeight
                width: timeline.width
                height: 0

                Rectangle {
                    x: view.timelineX() - width / 2
                    y: -height / 2
                    width: view.style.markerWidth * 2.5
                    height: width
                    radius: width / 2
                    color: view.style.nowLine
                }

                Rectangle {
                    x: view.timelineX()
                    y: -height / 2
                    width: parent.width - x
                    height: Math.max(2, view.style.markerWidth * 0.6)
                    color: view.style.nowLine
                }
            }

            TapArea {
                id: touch

                objectName: "timelineTouch"

                anchors.fill: parent
                onReleased: view.touchEnded(startX, startY, mouse.x, mouse.y)
            }
        }
    }
}
