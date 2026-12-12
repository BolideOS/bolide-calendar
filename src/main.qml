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
import Nemo.Configuration 1.0
import org.asteroid.controls 1.0
import org.asteroid.utils 1.0
import "CalendarLogic.js" as Logic

Application {
    id: app

    centerColor: "#2E1A05"
    outerColor: "#0C0300"

    // The selected mode and week start are shared with Settings -> Calendar
    // through these keys; the in-app mode button writes the same key.
    readonly property string mode: Logic.normalizeMode(modeValue.value)
    readonly property string weekStart: Logic.normalizeWeekStart(weekStartValue.value)
    readonly property bool use12h: use12hValue.value === true

    // qsTrId returns the id itself when no translation is installed; show the
    // English text then instead of a raw id.
    function tr(translated, id, fallback) {
        return translated === id ? fallback : translated
    }

    function shortDays() {
        var out = []
        for (var i = 0; i < 7; i++)
            out.push(Qt.locale().dayName(i, Locale.ShortFormat))
        return out
    }

    function shortMonths() {
        var out = []
        for (var i = 0; i < 12; i++)
            out.push(Qt.locale().monthName(i, Locale.ShortFormat))
        return out
    }

    readonly property var labels: ({
        //% "Today"
        today: tr(qsTrId("id-cal-today"), "id-cal-today", "Today"),
        //% "Tomorrow"
        tomorrow: tr(qsTrId("id-cal-tomorrow"), "id-cal-tomorrow", "Tomorrow"),
        //% "All day"
        allDay: tr(qsTrId("id-cal-all-day"), "id-cal-all-day", "All day"),
        //% "Until"
        until: tr(qsTrId("id-cal-until"), "id-cal-until", "Until"),
        //% "Never"
        never: tr(qsTrId("id-cal-never"), "id-cal-never", "Never"),
        //% "Nothing coming up"
        nothingComing: tr(qsTrId("id-cal-nothing-coming"), "id-cal-nothing-coming", "Nothing coming up"),
        //% "No events"
        noEvents: tr(qsTrId("id-cal-no-events"), "id-cal-no-events", "No events"),
        //% "Title"
        title: tr(qsTrId("id-cal-title"), "id-cal-title", "Title"),
        //% "Date"
        date: tr(qsTrId("id-cal-date"), "id-cal-date", "Date"),
        //% "Starts"
        starts: tr(qsTrId("id-cal-starts"), "id-cal-starts", "Starts"),
        //% "Duration"
        duration: tr(qsTrId("id-cal-duration"), "id-cal-duration", "Duration"),
        //% "Repeat"
        repeatTitle: tr(qsTrId("id-cal-repeat"), "id-cal-repeat", "Repeat"),
        //% "Cancel"
        cancel: tr(qsTrId("id-cal-cancel"), "id-cal-cancel", "Cancel"),
        //% "Delete"
        remove: tr(qsTrId("id-cal-delete"), "id-cal-delete", "Delete"),
        //% "Enter a title"
        errorTitle: tr(qsTrId("id-cal-error-title"), "id-cal-error-title", "Enter a title"),
        //% "Repeat ends before the event"
        errorUntil: tr(qsTrId("id-cal-error-until"), "id-cal-error-until", "Repeat ends before the event"),
        //% "Event changed, cannot save"
        errorChanged: tr(qsTrId("id-cal-error-changed"), "id-cal-error-changed", "Event changed, cannot save"),
        //% "Write the title with your finger, then tap the check mark"
        writeHint: tr(qsTrId("id-cal-write-hint"), "id-cal-write-hint", "Write the title with your finger, then tap the check mark"),
        // One tap sets the title, so the keyboard is optional
        quickTitles: [
            //% "Meeting"
            tr(qsTrId("id-cal-quick-meeting"), "id-cal-quick-meeting", "Meeting"),
            //% "Call"
            tr(qsTrId("id-cal-quick-call"), "id-cal-quick-call", "Call"),
            //% "Lunch"
            tr(qsTrId("id-cal-quick-lunch"), "id-cal-quick-lunch", "Lunch"),
            //% "Workout"
            tr(qsTrId("id-cal-quick-workout"), "id-cal-quick-workout", "Workout"),
            //% "Birthday"
            tr(qsTrId("id-cal-quick-birthday"), "id-cal-quick-birthday", "Birthday"),
            //% "Reminder"
            tr(qsTrId("id-cal-quick-reminder"), "id-cal-quick-reminder", "Reminder")
        ],
        units: {
            //% "min"
            min: tr(qsTrId("id-cal-unit-min"), "id-cal-unit-min", "min"),
            //% "h"
            h: tr(qsTrId("id-cal-unit-hour"), "id-cal-unit-hour", "h"),
            //% "d"
            d: tr(qsTrId("id-cal-unit-day"), "id-cal-unit-day", "d")
        },
        modeNames: {
            //% "Up Next"
            upnext: tr(qsTrId("id-cal-mode-upnext"), "id-cal-mode-upnext", "Up Next"),
            //% "List"
            list: tr(qsTrId("id-cal-mode-list"), "id-cal-mode-list", "List"),
            //% "Day"
            day: tr(qsTrId("id-cal-mode-day"), "id-cal-mode-day", "Day")
        },
        repeat: {
            //% "None"
            none: tr(qsTrId("id-cal-repeat-none"), "id-cal-repeat-none", "None"),
            //% "Daily"
            daily: tr(qsTrId("id-cal-repeat-daily"), "id-cal-repeat-daily", "Daily"),
            //% "Weekly"
            weekly: tr(qsTrId("id-cal-repeat-weekly"), "id-cal-repeat-weekly", "Weekly"),
            //% "Every 2 weeks"
            biweekly: tr(qsTrId("id-cal-repeat-biweekly"), "id-cal-repeat-biweekly", "Every 2 weeks"),
            //% "Monthly"
            monthly: tr(qsTrId("id-cal-repeat-monthly"), "id-cal-repeat-monthly", "Monthly"),
            //% "Yearly"
            yearly: tr(qsTrId("id-cal-repeat-yearly"), "id-cal-repeat-yearly", "Yearly"),
            //% "Custom"
            custom: tr(qsTrId("id-cal-repeat-custom"), "id-cal-repeat-custom", "Custom")
        },
        weekdaysShort: shortDays(),
        monthsShort: shortMonths(),
        formatDate: function (d) { return Qt.formatDate(d, "ddd d MMM") },
        formatDateFull: function (d) { return Qt.formatDate(d, "ddd d MMM yyyy") }
    })

    ConfigurationValue {
        id: modeValue

        objectName: "modeValue"
        key: "/org/bolideos/calendar/view-mode"
        defaultValue: "upnext"
    }

    ConfigurationValue {
        id: weekStartValue

        objectName: "weekStartValue"
        key: "/org/bolideos/calendar/week-start"
        defaultValue: "monday"
    }

    ConfigurationValue {
        id: use12hValue

        objectName: "use12hValue"
        key: "/org/bolideos/settings/use-12h-format"
        defaultValue: false
    }

    // One-shot request written by the shell: open an event (Today page).
    ConfigurationValue {
        id: openRequest

        objectName: "openRequest"

        key: "/org/bolideos/calendar/open-request"
        defaultValue: ""
        onValueChanged: app.consumeOpenRequest()
    }

    CalendarStyle {
        id: calStyle
    }

    CalendarData {
        id: calStore

        objectName: "calStore"
    }

    // ------------------------------------------------------- navigation

    // LayerStack slides pages with a 200 ms animation that pop() does not
    // stop: a pop or a second push while it runs leaves the view parked past
    // the last page (a black screen), and a page that has already been popped
    // still receives taps until it is destroyed. So a page only acts on its
    // signals while it is the top page and sits exactly in the viewport, and
    // a tap that arrives earlier is dropped instead of queued. Nothing runs
    // while the stack is at rest.
    //
    // The end of a slide is the one moment LayerStack announces: it calls
    // win.animIndicators() when the push animation has finished (and again
    // from every pop). `navWin` receives that call, so `sliding` is exact.
    // The geometry check stays as a second line, but it cannot be the only
    // one: the OutQuint curve is flat enough that the page is within any
    // tolerance of x = 0 for the last millisecond before the slide ends.
    readonly property real settleTolerance: 0.000001

    property bool sliding: false

    // The one slide the app cannot guard is the back swipe LayerStack handles
    // itself: it ends in pop(), which neither stops a push slide that is
    // still running nor leaves contentX where that slide was heading, so the
    // slide runs on to the old target and parks the view past the last page.
    // Any pop seen inside a slide therefore stops the slide and puts the view
    // on the top page itself, and so does the end of a swipe that was
    // cancelled inside one. Only members LayerStack exposes are used: its
    // `data` (the Flickable that is slid, the animation, the gesture area).
    property int stackDepth: 0

    function slidingParts() {
        var parts = layers.data
        var found = { flick: null, animation: null, swiping: false }
        for (var n = 0; n < parts.length; ++n) {
            var part = parts[n]
            if (!part)
                continue
            if (typeof part.cancelFlick === "function" && part.contentX !== undefined)
                found.flick = part
            else if (typeof part.start === "function" && typeof part.stop === "function" && part.running !== undefined)
                found.animation = part
            else if (part.state === "swipe")
                found.swiping = true
        }
        return found
    }

    // Puts the view on the top page. Never while the finger is on a swipe
    // (its binding owns contentX then) nor while the slide runs (its end
    // is where it arrives anyway), and only by assigning what a pop assigns:
    // depth * width.
    function resettle(stopSlide) {
        var parts = slidingParts()
        if (stopSlide && parts.animation && parts.animation.running)
            parts.animation.stop()
        var running = !!parts.animation && parts.animation.running
        if (parts.flick && !parts.swiping && !running)
            parts.flick.contentX = layers.layers.length * layers.width
    }

    function stackChanged() {
        var depth = layers.layers.length
        var popped = depth < stackDepth
        stackDepth = depth
        if (popped && sliding) {
            sliding = false
            resettle(true)
        }
    }

    Connections {
        target: layers

        onLayersChanged: app.stackChanged()
    }

    QtObject {
        id: navWin

        function animIndicators() {
            app.sliding = false
            app.resettle(false)
            if (typeof app.animIndicators === "function")
                app.animIndicators()
        }

        function setOverridesSystemGestures(enable) {
            if (typeof app.setOverridesSystemGestures === "function")
                app.setOverridesSystemGestures(enable)
        }
    }

    function topItem() {
        var pages = layers.layers
        return pages.length > 0 ? pages[pages.length - 1] : layers.firstPageItem
    }

    function settled(item) {
        return !sliding && !!item && Math.abs(item.mapToItem(layers, 0, 0).x) < settleTolerance
    }

    function idle() {
        return settled(topItem())
    }

    function active(page) {
        return !!page && layers.layers.length > 0 && topItem() === page && settled(page)
    }

    function rootActive() {
        return layers.layers.length === 0 && settled(layers.firstPageItem)
    }

    // The form, detail, choice and picker pages are compiled when they are
    // first opened, not with the Calendar: the form alone pulls in the
    // handwriting keyboard, and the first frame needs none of them. A page
    // type is loaded once and kept for the life of the app.
    property var pageComponents: ({})

    function pageComponent(file) {
        var component = pageComponents[file]
        if (!component) {
            component = Qt.createComponent(file, app)
            pageComponents[file] = component
        }
        if (component.status === Component.Ready)
            return component
        // Not ready: forget it so the next tap tries again, and say why.
        delete pageComponents[file]
        if (component.status === Component.Error)
            console.warn(component.errorString())
        return null
    }

    // Pushes only on a stack at rest; nothing to connect to when it is busy.
    function pushPage(file, params) {
        if (!idle())
            return null
        var component = pageComponent(file)
        if (!component)
            return null
        sliding = true
        var page = layers.push(component, params)
        if (!page) {
            sliding = false
            return null
        }
        return page
    }

    function popTop() {
        var pages = layers.layers
        if (pages.length === 0)
            return
        var page = pages[pages.length - 1]
        if (page)
            layers.pop(page)
    }

    function popToRoot() {
        for (var n = layers.layers.length; n > 0; --n)
            popTop()
    }

    function isSeriesOccurrence(entry) {
        return entry.recurrenceId === "" && Logic.optionForRecur(entry.recur, calStore.enums) !== "none"
    }

    // A picker opens only from the form that is currently on top.
    function pushPicker(form, file, params) {
        if (!active(form))
            return null
        var picker = pushPage(file, params)
        if (!picker)
            return null
        picker.cancelled.connect(function () {
            if (active(picker))
                popTop()
        })
        return picker
    }

    function pushChoice(title, options, current, onChosen, cancelable) {
        var page = pushPage("ChoicePage.qml", {
            style: calStyle,
            title: title,
            options: options,
            current: current,
            cancelable: cancelable === true
        })
        if (!page)
            return null
        page.chosen.connect(function (value) {
            if (active(page))
                onChosen(value)
        })
        page.cancelled.connect(function () {
            if (active(page))
                popTop()
        })
        return page
    }

    function pushConfirm(title, message, onConfirmed) {
        var page = pushPage("ConfirmPage.qml", {
            style: calStyle,
            title: title,
            message: message
        })
        if (!page)
            return null
        page.confirmed.connect(function () {
            if (active(page))
                onConfirmed()
        })
        page.cancelled.connect(function () {
            if (active(page))
                popTop()
        })
        return page
    }

    function consumeOpenRequest() {
        var text = String(openRequest.value === undefined || openRequest.value === null ? "" : openRequest.value)
        if (text === "")
            return
        // One-shot: clear it before acting so it is never replayed.
        openRequest.value = ""
        var request = Logic.parseOpenRequest(text, Date.now())
        // A request that lands while a page is sliding is dropped: popping now
        // would strand the view.
        if (request === null || !idle())
            return
        popToRoot()
        if (request.uid !== "")
            calStore.pin(request.date, request.uid)
    }

    function showOpened(entry) {
        // Only a stack that is still at the root takes the deep link.
        if (entry && rootActive())
            openDetail(entry)
        else
            calStore.unpin()
    }

    // ---- mode chooser

    function openModeChooser() {
        var options = []
        for (var i = 0; i < Logic.MODES.length; i++)
            options.push({ value: Logic.MODES[i], text: labels.modeNames[Logic.MODES[i]] })
        //% "View"
        pushChoice(tr(qsTrId("id-cal-view-title"), "id-cal-view-title", "View"), options, mode, function (value) {
            modeValue.value = value
            popTop()
        })
    }

    // ---- detail, edit and delete

    function openDetail(entry) {
        var page = pushPage("EventDetail.qml", {
            style: calStyle,
            labels: labels,
            enums: calStore.enums,
            store: calStore,
            use12h: use12h,
            entry: entry
        })
        if (!page) {
            calStore.unpin()
            return
        }
        page.editClicked.connect(function () {
            if (active(page))
                startEdit(entry)
        })
        page.deleteClicked.connect(function () {
            if (active(page))
                startDelete(entry)
        })
    }

    function scopeOptions(danger) {
        return [
            //% "This event only"
            { value: "this", text: tr(qsTrId("id-cal-this-event"), "id-cal-this-event", "This event only"), danger: danger },
            //% "All events"
            { value: "all", text: tr(qsTrId("id-cal-all-events"), "id-cal-all-events", "All events"), danger: danger }
        ]
    }

    function startEdit(entry) {
        if (isSeriesOccurrence(entry)) {
            //% "Edit repeating event"
            pushChoice(tr(qsTrId("id-cal-edit-repeating"), "id-cal-edit-repeating", "Edit repeating event"),
                       scopeOptions(false), null, function (scope) {
                popTop()
                openForm(Logic.formFromEntry(entry, scope, calStore.enums))
            }, true)
        } else {
            // An exception is its own event; it is edited as "this event only".
            openForm(Logic.formFromEntry(entry, entry.recurrenceId !== "" ? "this" : "all", calStore.enums))
        }
    }

    function startDelete(entry) {
        if (isSeriesOccurrence(entry)) {
            //% "Delete repeating event"
            pushChoice(tr(qsTrId("id-cal-delete-repeating"), "id-cal-delete-repeating", "Delete repeating event"),
                       scopeOptions(true), null, function (scope) {
                calStore.removeEntry(entry, scope)
                popToRoot()
            }, true)
        } else {
            //% "Delete event?"
            pushConfirm(tr(qsTrId("id-cal-delete-confirm"), "id-cal-delete-confirm", "Delete event?"),
                        entry.title, function () {
                calStore.removeEntry(entry, entry.recurrenceId !== "" ? "this" : "all")
                popToRoot()
            })
        }
    }

    // ---- the form and its pickers

    function openForm(form) {
        var page = pushPage("EventForm.qml", {
            style: calStyle,
            labels: labels,
            use12h: use12h,
            form: form
        })
        if (!page)
            return
        page.cancelled.connect(function () {
            if (active(page))
                popTop()
        })
        page.saved.connect(function (saved) {
            // Checked first: a second Save tap must not write a second event.
            if (!active(page))
                return
            if (calStore.saveForm(saved))
                popToRoot()
            else
                page.saveFailed()
        })
        page.pickDate.connect(function () {
            var picker = pushPicker(page, "DatePage.qml", { style: calStyle, labels: labels, date: page.form.date })
            if (!picker)
                return
            picker.accepted.connect(function (date) {
                if (!active(picker))
                    return
                page.change({ date: date })
                popTop()
            })
        })
        page.pickUntil.connect(function () {
            var picker = pushPicker(page, "DatePage.qml", {
                style: calStyle,
                labels: labels,
                date: page.form.until ? page.form.until : page.form.date,
                allowNever: true
            })
            if (!picker)
                return
            picker.accepted.connect(function (date) {
                if (!active(picker))
                    return
                page.change({ until: date })
                popTop()
            })
            picker.cleared.connect(function () {
                if (!active(picker))
                    return
                page.change({ until: null })
                popTop()
            })
        })
        page.pickStart.connect(function () {
            var picker = pushPicker(page, "TimePage.qml", {
                style: calStyle,
                use12h: use12h,
                hour: page.form.hour,
                minute: page.form.minute
            })
            if (!picker)
                return
            picker.accepted.connect(function (hour, minute) {
                if (!active(picker))
                    return
                page.change({ hour: hour, minute: minute })
                popTop()
            })
        })
        page.pickDuration.connect(function () {
            if (!active(page))
                return
            var options = []
            var minutes = Logic.durationOptions(page.form.duration)
            for (var i = 0; i < minutes.length; i++)
                options.push({ value: minutes[i], text: Logic.formatDuration(minutes[i], labels.units) })
            pushChoice(labels.duration, options, page.form.duration, function (value) {
                page.change({ duration: value })
                popTop()
            })
        })
        page.pickRepeat.connect(function () {
            if (!active(page))
                return
            var options = []
            // An unrecognised stored recurrence can be kept, not recreated.
            if (page.form.repeat === "custom")
                options.push({ value: "custom", text: labels.repeat.custom })
            for (var i = 0; i < Logic.REPEAT_OPTIONS.length; i++)
                options.push({ value: Logic.REPEAT_OPTIONS[i], text: labels.repeat[Logic.REPEAT_OPTIONS[i]] })
            pushChoice(labels.repeatTitle, options, page.form.repeat, function (value) {
                page.change(value === "none" ? { repeat: value, until: null } : { repeat: value })
                popTop()
            })
        })
    }

    Component {
        id: firstPageComponent

        ModeHost {
            objectName: "modeHost"

            style: calStyle
            store: calStore
            labels: app.labels
            use12h: app.use12h
            weekStart: app.weekStart
            mode: app.mode
            onModeClicked: if (app.rootActive()) app.openModeChooser()
            onAddClicked: if (app.rootActive()) app.openForm(Logic.newForm({ now: new Date(), day: day, hour: hour }))
            onEventClicked: if (app.rootActive()) app.openDetail(entry)
        }
    }

    LayerStack {
        id: layers

        objectName: "layers"

        win: navWin
        firstPage: firstPageComponent
    }

    Component.onCompleted: {
        calStore.opened.connect(showOpened)
        consumeOpenRequest()
    }
}
