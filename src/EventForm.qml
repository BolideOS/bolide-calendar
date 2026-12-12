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

// Add or edit an event. `form` is a plain value from CalendarLogic; the page
// replaces it on every change. Rows that do not apply are hidden, never
// greyed, and Save is always available: an empty title shows a message.
Item {
    id: page

    property var pop
    property int depth: 0
    property var style
    property var labels
    property bool use12h: false
    property var form
    // "", "title", "until" or "changed" (the event is gone from the store)
    property string error: ""
    // Whether the on-screen keyboard is up. The offscreen test platform never
    // shows one, so the tests assign this directly.
    property bool keyboardUp: Qt.inputMethod.visible
    signal saved(var form)
    signal cancelled()
    signal pickDate()
    signal pickStart()
    signal pickDuration()
    signal pickRepeat()
    signal pickUntil()

    readonly property var rows: Logic.formRows(form)
    readonly property string errorText: error === "title" ? labels.errorTitle
        : (error === "until" ? labels.errorUntil
        : (error === "changed" ? labels.errorChanged : ""))

    function change(changes) {
        form = Logic.updateForm(form, changes)
        error = ""
    }

    // The owner could not write the form: stay open with the edits intact.
    function saveFailed() {
        error = "changed"
        flick.contentY = 0
    }

    // A quick title: one tap, no handwriting. The title field is rewritten
    // after the form so its change handler finds nothing left to do.
    function pickTitle(text) {
        change({ title: text })
        titleField.text = text
        flick.contentY = 0
    }

    function trySave() {
        var problem = Logic.validateForm(form)
        if (problem !== "") {
            error = problem
            flick.contentY = 0
            return
        }
        saved(form)
    }

    Flickable {
        id: flick

        objectName: "formFlick"

        clip: true
        contentWidth: width
        contentHeight: column.height + Dims.h(2)
        boundsBehavior: Flickable.StopAtBounds
        anchors {
            top: parent.top
            topMargin: Math.max(page.style.round ? Dims.h(15) : 0, page.style.controlTop)
            bottom: actions.top
            left: parent.left
            right: parent.right
            leftMargin: page.style.inset
            rightMargin: page.style.inset
        }

        Column {
            id: column

            width: flick.width
            spacing: page.style.rowGap

            TextField {
                id: titleField

                objectName: "titleField"

                width: parent.width
                height: Math.max(page.style.fieldHeight, page.style.hitBar, implicitHeight)
                previewText: page.labels.title
                fontPixelSize: Math.round(page.style.fontTitle)
                Component.onCompleted: text = page.form.title
                onTextChanged: {
                    if (text !== page.form.title)
                        page.change({ title: text })
                }

                // The stock field only reacts over its own text line, and ours
                // is taller, and its touch is lost to the page's flick after a
                // few pixels of wobble. This covers the whole box: a tap (not
                // a drag of the page) focuses the field and shows the keyboard.
                TapArea {
                    objectName: "titleHit"

                    z: 1
                    anchors.fill: parent
                    onClicked: {
                        titleField.forceActiveFocus()
                        Qt.inputMethod.show()
                    }
                }
            }

            // One-tap titles for when handwriting is not wanted. They are
            // shown while the title is empty and hidden, never greyed, once
            // it is set. Two to a row; their hit areas clear the left edge
            // band like every other small control.
            Item {
                id: quick

                objectName: "quickTitles"

                readonly property real offset: Math.max(0, page.style.controlInset - page.style.inset)
                readonly property real cellWidth: (width - offset) / 2

                visible: page.form.title === ""
                width: parent.width
                height: Math.ceil(chips.count / 2) * page.style.barHeight

                Repeater {
                    id: chips

                    model: page.labels.quickTitles

                    PillButton {
                        objectName: "quickTitle" + index

                        x: quick.offset + (index % 2) * width
                        y: Math.floor(index / 2) * height
                        width: quick.cellWidth
                        style: page.style
                        text: modelData
                        shapeWidth: width
                        fitText: true
                        onClicked: page.pickTitle(modelData)
                    }
                }
            }

            Label {
                objectName: "errorLabel"

                visible: page.errorText !== ""
                width: parent.width
                text: page.errorText
                color: page.style.danger
                font.pixelSize: page.style.fontSmall
                wrapMode: Text.Wrap
            }

            FormRow {
                objectName: "dateRow"

                visible: page.rows.date
                width: parent.width
                style: page.style
                title: page.labels.date
                value: Logic.fullDate(page.form.date, page.labels)
                onClicked: page.pickDate()
            }

            FormRow {
                objectName: "allDayRow"

                visible: page.rows.allDay
                width: parent.width
                style: page.style
                title: page.labels.allDay
                isSwitch: true
                checked: page.form.allDay
                onClicked: page.change({ allDay: !page.form.allDay })
            }

            FormRow {
                objectName: "startRow"

                visible: page.rows.start
                width: parent.width
                style: page.style
                title: page.labels.starts
                value: Logic.formatTime(new Date(2000, 0, 1, page.form.hour, page.form.minute), page.use12h)
                onClicked: page.pickStart()
            }

            FormRow {
                objectName: "durationRow"

                visible: page.rows.duration
                width: parent.width
                style: page.style
                title: page.labels.duration
                value: Logic.formatDuration(page.form.duration, page.labels.units)
                onClicked: page.pickDuration()
            }

            FormRow {
                objectName: "repeatRow"

                visible: page.rows.repeat
                width: parent.width
                style: page.style
                title: page.labels.repeatTitle
                value: Logic.repeatLabel(page.form.repeat, page.labels)
                onClicked: page.pickRepeat()
            }

            FormRow {
                objectName: "untilRow"

                visible: page.rows.until
                width: parent.width
                style: page.style
                title: page.labels.until
                value: page.form.until ? Logic.fullDate(page.form.until, page.labels) : page.labels.never
                onClicked: page.pickUntil()
            }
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
        onRightClicked: page.trySave()
    }

    HandWritingKeyboard {
        anchors.fill: parent
        z: 99
    }

    // The stock handwriting panel dims the form and shows only a check
    // button, which reads as "no keyboard". This card sits above it (the
    // panel is z: 99), says what to do and echoes the title as it is
    // recognised. It takes no touches, so strokes still reach the panel.
    Rectangle {
        id: hint

        objectName: "keyboardHint"

        visible: page.keyboardUp
        z: 100
        x: page.style.inset
        y: page.style.round ? page.style.chordTop(width) + 2 : page.style.barMargin
        width: page.width - 2 * page.style.inset
        height: hintText.height + 2 * page.style.rowPadding
        radius: page.style.rowRadius
        color: page.style.barFill
        border.color: page.style.accent
        border.width: Math.max(1, Math.round(Dims.l(0.8)))

        Column {
            id: hintText

            x: page.style.rowPadding
            y: page.style.rowPadding
            width: parent.width - 2 * page.style.rowPadding
            spacing: Dims.h(1)

            Label {
                objectName: "hintText"

                width: parent.width
                text: page.labels.writeHint
                color: page.style.text
                font.pixelSize: page.style.fontSmall
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
            }

            Label {
                objectName: "hintTitle"

                visible: page.form.title !== ""
                width: parent.width
                text: page.form.title
                color: page.style.accent
                font.pixelSize: Math.round(page.style.fontTitle)
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }
}
