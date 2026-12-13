import QtQuick 2.12
import QtTest 1.2
import org.asteroid.controls 1.0
import org.asteroid.utils 1.0
import org.bolide.ui 1.0
import org.nemomobile.calendar 1.0
import "../../src/CalendarLogic.js" as Logic

// Host (offscreen) tests for the Calendar UI. They drive the real main.qml
// and every view/page it pushes, with stubbed qml-asteroid controls, a
// recording stand-in for the Nemo calendar plugin and the real BolideOS
// UiScale singleton. They say nothing about the watch or the real mkcal store.
TestCase {
    id: tc

    name: "Calendar"
    width: 454
    height: 454
    visible: true
    when: windowShown

    property var cal: null

    function init() {
        UiScale.textSize = "standard"
        UiScale.controlSize = "standard"
        UiScale.fontFamily = ""
        DeviceSpecs.hasRoundScreen = false
        Calendar.reset()
    }

    function cleanup() {
        if (cal) {
            cal.destroy()
            cal = null
        }
    }

    function make(w, h, round) {
        Dims.screenW = w
        Dims.screenH = h
        DeviceSpecs.hasRoundScreen = round === true
        var comp = Qt.createComponent("../../src/main.qml")
        verify(comp.status === Component.Ready, comp.errorString())
        cal = comp.createObject(tc, { width: w, height: h })
        verify(cal !== null)
        wait(0)
        return cal
    }

    function find(root, name) {
        if (!root)
            return null
        if (root.objectName === name)
            return root
        var lists = [root.data, root.contentItem ? root.contentItem.children : null,
                     root.item ? [root.item] : null]
        for (var l = 0; l < lists.length; l++) {
            var list = lists[l]
            if (!list)
                continue
            for (var i = 0; i < list.length; i++) {
                var r = find(list[i], name)
                if (r)
                    return r
            }
        }
        return null
    }

    function layers() { return find(cal, "layers") }
    function top() { return layers().currentLayer }
    function depth() { return layers().layers.length }
    function modeValue() { return find(cal, "modeValue") }

    function at(day, hour, minute) {
        var d = new Date()
        d.setDate(d.getDate() + day)
        d.setHours(hour, minute || 0, 0, 0)
        return d
    }

    function addEvent(uid, title, day, hour, minutes, extra) {
        var start = at(day, hour, 0)
        var f = { uid: uid, title: title, start: start, end: new Date(start.getTime() + minutes * 60000) }
        for (var k in extra)
            f[k] = extra[k]
        Calendar.add(f)
    }

    // Scroll the enclosing Flickable, if any, until the item is on screen.
    function reveal(item) {
        var flick = item.parent
        while (flick && flick.contentY === undefined)
            flick = flick.parent
        if (!flick)
            return
        var p = item.mapToItem(flick, 0, 0)
        if (p.y + item.height > flick.height)
            flick.contentY += p.y + item.height - flick.height + 2
        else if (p.y < 0)
            flick.contentY += p.y - 2
    }

    // waitForRendering waits its full timeout (5 s) when nothing is dirty, so
    // wait for the next frame only briefly; a pending layout swaps at once.
    function settle(item) {
        waitForRendering(item, 300)
    }

    function click(item) {
        verify(item !== null, "item not found")
        // Positioners lay out on the next frame.
        settle(item)
        reveal(item)
        mouseClick(item, item.width / 2, item.height / 2)
    }

    function dayKeyOf(day) {
        return Qt.formatDate(at(day, 12), "yyyy-MM-dd")
    }

    // The event delegates of a list view, top to bottom.
    function eventRows(list) {
        var out = []
        var kids = list.contentItem.children
        for (var i = 0; i < kids.length; i++)
            if (kids[i].rowItem !== undefined && kids[i].rowItem.kind === "event")
                out.push(kids[i])
        out.sort(function (a, b) { return a.y - b.y })
        return out
    }

    // The delegate of the first event whose title starts with prefix. A list
    // only builds the rows on show, so scroll down from the top to find it.
    function eventRowTitled(list, prefix) {
        list.positionViewAtBeginning()
        for (var step = 0; step < 60; step++) {
            wait(30)
            var rows = eventRows(list)
            for (var i = 0; i < rows.length; i++)
                if (rows[i].rowItem.entry.title.indexOf(prefix) === 0)
                    return rows[i]
            if (list.atYEnd)
                return null
            list.contentY = Math.min(list.contentY + list.height / 2, list.contentHeight - list.height)
        }
        return null
    }

    function choiceRows(page) {
        var out = []
        var kids = find(page, "choiceList").contentItem.children
        for (var i = 0; i < kids.length; i++)
            if (kids[i].selected !== undefined)
                out.push(kids[i])
        out.sort(function (a, b) { return a.y - b.y })
        return out
    }

    function pickChoice(index) {
        var rows = choiceRows(top())
        verify(index < rows.length, "choice " + index + " of " + rows.length)
        click(rows[index])
    }

    function openFirstEvent() {
        var host = find(cal, "modeHost")
        var list = find(host, "eventList")
        tryVerify(function () { return eventRows(list).length > 0 })
        click(eventRows(list)[0].item)
        compare(depth(), 1)
    }

    function opsNamed(name) { return Calendar.opsOf(name) }

    // ---- start-up ----------------------------------------------------

    function test_starts_in_up_next() {
        make(454, 454, true)
        var host = find(cal, "modeHost")
        verify(host !== null)
        compare(host.mode, "upnext")
        compare(host.modeName, "Up Next")
        verify(find(host, "eventList") !== null)
        compare(depth(), 0)
    }

    function test_up_next_lists_events_and_empty_note() {
        make(454, 454, true)
        var note = find(cal, "emptyNote")
        tryVerify(function () { return note.visible })
        addEvent("a", "Dentist", 1, 10, 30)
        addEvent("b", "Gym", 1, 18, 60, { location: "Club" })
        tryVerify(function () { return !note.visible })
        var list = find(cal, "eventList")
        tryCompare(list, "count", 3)
        var rows = eventRows(list)
        verify(rows.length >= 1)
        compare(rows[0].rowItem.entry.title, "Dentist")
        // Rows are tall now; the second one may sit below the fold
        var gym = eventRowTitled(list, "Gym")
        verify(gym !== null)
        compare(gym.rowItem.entry.location, "Club")
    }

    // ---- mode switching ------------------------------------------------

    function test_mode_button_switches_and_persists() {
        make(454, 454, true)
        var host = find(cal, "modeHost")
        click(find(host, "modeButton"))
        compare(depth(), 1)
        compare(find(top(), "choiceTitle").text, "View")
        var rows = choiceRows(top())
        compare(rows.length, 3)
        // Up Next is current and shows a check, the others do not.
        verify(rows[0].selected)
        verify(!rows[1].selected)
        pickChoice(2)
        compare(modeValue().value, "day")
        compare(depth(), 0)
        tryCompare(host, "mode", "day")
        tryVerify(function () { return find(host, "timelineFlick") !== null })
        click(find(host, "modeButton"))
        pickChoice(1)
        compare(modeValue().value, "list")
        tryCompare(host, "mode", "list")
        tryVerify(function () { return find(host, "timelineFlick") === null })
        compare(host.modeName, "List")
    }

    function test_mode_key_written_elsewhere_is_honoured() {
        make(454, 454, true)
        var host = find(cal, "modeHost")
        modeValue().value = "day"
        tryCompare(host, "mode", "day")
        modeValue().value = "list"
        tryCompare(host, "mode", "list")
        // An unknown stored value falls back to the default.
        modeValue().value = "agenda"
        tryCompare(host, "mode", "upnext")
    }

    // ---- detail, edit, delete ------------------------------------------

    function test_tap_event_opens_detail() {
        addEvent("a", "Dentist", 1, 10, 30, { location: "Main St" })
        make(454, 454, true)
        openFirstEvent()
        compare(find(top(), "detailTitle").text, "Dentist")
        compare(find(top(), "detailLocation").text, "Main St")
        verify(find(top(), "detailTime").text.indexOf("10:00") >= 0)
        verify(!find(top(), "detailRepeat").visible)
        click(find(top(), "leftButton"))
        // leftButton is delete: a confirm page, never an immediate delete.
        compare(depth(), 2)
        compare(opsNamed("removeAll").length, 0)
    }

    function test_edit_saves_in_place_and_writes_nothing_else() {
        addEvent("a", "Dentist", 1, 10, 30, { location: "Main St" })
        make(454, 454, true)
        openFirstEvent()
        click(find(top(), "rightButton"))
        compare(depth(), 2)
        var field = find(top(), "titleField")
        compare(field.text, "Dentist")
        verify(find(top(), "repeatRow").visible)
        verify(!find(top(), "untilRow").visible)
        top().change({ title: "Dentist 2" })
        click(find(top(), "rightButton"))
        compare(depth(), 0)
        compare(opsNamed("createModification").length, 1)
        compare(opsNamed("createModification")[0].name, "a")
        compare(opsNamed("createNewEvent").length, 0)
        compare(opsNamed("save").length, 1)
        var written = Calendar.written()
        compare(written.displayLabel, "Dentist 2")
        compare(written.allDay, false)
        compare(written.recur, CalendarEvent.RecurOnce)
        // Identity and the fields the form does not show stay untouched.
        for (var name in written)
            verify(["displayLabel", "allDay", "recur"].indexOf(name) >= 0, "wrote " + name)
        var start = opsNamed("setStartTime")[0]
        compare(start.name, Qt.LocalTime)
        compare(start.value.getTime(), at(1, 10, 0).getTime())
        compare(opsNamed("setEndTime")[0].value.getTime(), at(1, 10, 30).getTime())
    }

    // The event vanished from the store while its form was open (a sync
    // deleted it): the edits stay on screen with a message, nothing is
    // written, and Cancel still leaves.
    function test_save_of_a_vanished_event_keeps_the_form_open() {
        addEvent("a", "Dentist", 1, 10, 30)
        make(454, 454, true)
        openFirstEvent()
        click(find(top(), "rightButton"))
        compare(depth(), 2)
        var page = top()
        page.change({ title: "Dentist 2" })
        Calendar.store = []
        Calendar.changed()
        click(find(page, "rightButton"))
        compare(depth(), 2)
        verify(top() === page, "still on the form")
        verify(find(page, "errorLabel").visible)
        compare(find(page, "errorLabel").text, "Event changed, cannot save")
        compare(find(page, "titleField").text, "Dentist 2")
        compare(opsNamed("save").length, 0)
        compare(opsNamed("createModification").length, 0)
        // Editing clears the message; saving again brings it back.
        page.change({ title: "Dentist 3" })
        verify(!find(page, "errorLabel").visible)
        click(find(page, "rightButton"))
        compare(depth(), 2)
        verify(find(page, "errorLabel").visible)
        click(find(page, "leftButton"))
        compare(depth(), 1)
    }

    function test_edit_recurring_this_event_makes_exception() {
        addEvent("r", "Standup", 1, 9, 15, { recur: CalendarEvent.RecurDaily, baseStart: at(-3, 9, 0) })
        make(454, 454, true)
        openFirstEvent()
        verify(find(top(), "detailRepeat").visible)
        compare(find(top(), "detailRepeat").text.indexOf("Daily"), 0)
        click(find(top(), "rightButton"))
        compare(depth(), 2)
        compare(choiceRows(top()).length, 2)
        pickChoice(0)
        // The scope page is replaced by the form for this one occurrence.
        compare(depth(), 2)
        verify(find(top(), "titleField") !== null)
        verify(!find(top(), "repeatRow").visible)
        verify(!find(top(), "untilRow").visible)
        top().change({ title: "Standup (moved)" })
        click(find(top(), "rightButton"))
        compare(depth(), 0)
        compare(opsNamed("createModificationOccurrence").length, 1)
        compare(opsNamed("createModification").length, 0)
        verify(!("recur" in Calendar.written()), "an exception must not carry a recurrence")
        compare(Calendar.written().displayLabel, "Standup (moved)")
    }

    function test_edit_recurring_all_events_edits_series_in_place() {
        addEvent("r", "Standup", 1, 9, 15, { recur: CalendarEvent.RecurDaily, baseStart: at(-3, 9, 0) })
        make(454, 454, true)
        openFirstEvent()
        click(find(top(), "rightButton"))
        pickChoice(1)
        verify(find(top(), "repeatRow").visible)
        // Moving the occurrence one day later moves the stored base start by
        // the same amount.
        click(find(top(), "repeatRow"))
        pickChoice(2)
        verify(find(top(), "untilRow").visible)
        click(find(top(), "rightButton"))
        compare(depth(), 0)
        compare(opsNamed("createModification").length, 1)
        compare(Calendar.written().recur, CalendarEvent.RecurWeekly)
        compare(opsNamed("setStartTime")[0].value.getTime(), at(-3, 9, 0).getTime())
        compare(opsNamed("unsetRecurEndDate").length, 1)
    }

    // An Until date must not outlive a repeat of None: the form still holds
    // the date, but saving writes a cleared end date through the plugin.
    function test_switching_an_until_series_to_none_clears_the_end_date() {
        addEvent("r", "Standup", 1, 9, 15, { recur: CalendarEvent.RecurWeekly, baseStart: at(-3, 9, 0),
                                              recurEnd: at(90, 0, 0) })
        make(454, 454, true)
        openFirstEvent()
        click(find(top(), "rightButton"))
        pickChoice(1)
        verify(find(top(), "untilRow").visible)
        var form = top()
        click(find(form, "repeatRow"))
        pickChoice(0)
        verify(!find(top(), "untilRow").visible, "None hides Until")
        click(find(top(), "rightButton"))
        compare(depth(), 0)
        compare(Calendar.written().recur, CalendarEvent.RecurOnce)
        compare(opsNamed("unsetRecurEndDate").length, 1)
        compare(opsNamed("setRecurEndDate").length, 0)
    }

    function test_saving_an_until_series_unchanged_keeps_its_end_date() {
        var until = at(90, 0, 0)
        addEvent("r", "Standup", 1, 9, 15, { recur: CalendarEvent.RecurWeekly, baseStart: at(-3, 9, 0),
                                              recurEnd: until })
        make(454, 454, true)
        openFirstEvent()
        click(find(top(), "rightButton"))
        pickChoice(1)
        click(find(top(), "rightButton"))
        compare(depth(), 0)
        compare(opsNamed("unsetRecurEndDate").length, 0)
        compare(opsNamed("setRecurEndDate").length, 1)
        compare(opsNamed("setRecurEndDate")[0].value.getTime(), until.getTime())
    }

    function test_delete_single_event_confirms_first() {
        addEvent("a", "Dentist", 1, 10, 30)
        make(454, 454, true)
        openFirstEvent()
        click(find(top(), "leftButton"))
        compare(depth(), 2)
        compare(find(top(), "confirmTitle").text, "Delete event?")
        compare(find(top(), "confirmMessage").text, "Dentist")
        // Cancel, in the left corner, goes back to the detail without deleting.
        click(find(top(), "leftButton"))
        compare(depth(), 1)
        compare(opsNamed("removeAll").length + opsNamed("remove").length, 0)
        // Delete, in the right corner, removes it.
        click(find(top(), "leftButton"))
        click(find(top(), "rightButton"))
        compare(depth(), 0)
        compare(opsNamed("removeAll").length, 1)
        compare(opsNamed("removeAll")[0].name, "a")
    }

    function test_delete_recurring_scopes() {
        addEvent("r", "Standup", 1, 9, 15, { recur: CalendarEvent.RecurDaily, baseStart: at(-3, 9, 0) })
        make(454, 454, true)
        openFirstEvent()
        click(find(top(), "leftButton"))
        compare(find(top(), "choiceTitle").text, "Delete repeating event")
        compare(choiceRows(top()).length, 2)
        // Cancel, in the left corner, does nothing.
        click(find(top(), "leftButton"))
        compare(depth(), 1)
        compare(opsNamed("remove").length + opsNamed("removeAll").length, 0)
        // This event only removes one occurrence, not the series.
        click(find(top(), "leftButton"))
        pickChoice(0)
        compare(depth(), 0)
        compare(opsNamed("removeAll").length, 0)
        compare(opsNamed("remove").length, 1)
        compare(opsNamed("remove")[0].name, "r")
        compare(opsNamed("remove")[0].value.time.getTime(), at(1, 9, 0).getTime())
        Calendar.log = []
        openFirstEvent()
        click(find(top(), "leftButton"))
        pickChoice(1)
        compare(depth(), 0)
        compare(opsNamed("removeAll").length, 1)
    }

    function test_read_only_event_has_no_edit_or_delete() {
        addEvent("ro", "Holiday", 1, 9, 60, { readOnly: true })
        make(454, 454, true)
        openFirstEvent()
        verify(!find(top(), "leftButton").visible)
        verify(!find(top(), "rightButton").visible)
    }

    // ---- add -----------------------------------------------------------

    function test_add_new_event_with_repeat() {
        make(454, 454, true)
        click(find(cal, "addButton"))
        compare(depth(), 1)
        var field = find(top(), "titleField")
        compare(field.text, "")
        verify(find(top(), "dateRow").visible)
        verify(find(top(), "startRow").visible)
        verify(find(top(), "durationRow").visible)
        verify(find(top(), "repeatRow").visible)
        verify(!find(top(), "untilRow").visible)
        // Save with no title: stays on the form and says why.
        click(find(top(), "rightButton"))
        compare(depth(), 1)
        verify(find(top(), "errorLabel").visible)
        compare(find(top(), "errorLabel").text, "Enter a title")
        compare(opsNamed("createNewEvent").length, 0)
        top().change({ title: "Lunch" })
        verify(!find(top(), "errorLabel").visible)
        click(find(top(), "repeatRow"))
        pickChoice(2)
        verify(find(top(), "untilRow").visible)
        click(find(top(), "rightButton"))
        compare(depth(), 0)
        compare(opsNamed("createNewEvent").length, 1)
        compare(opsNamed("save").length, 1)
        var written = Calendar.written()
        compare(written.calendarUid, "notebook-1")
        compare(written.displayLabel, "Lunch")
        compare(written.allDay, false)
        compare(written.recur, CalendarEvent.RecurWeekly)
        var start = opsNamed("setStartTime")[0].value
        var end = opsNamed("setEndTime")[0].value
        compare(end.getTime() - start.getTime(), 30 * 60000)
        compare(opsNamed("unsetRecurEndDate").length, 1)
        verify(!("location" in written) && !("description" in written) && !("reminder" in written))
    }

    function test_all_day_hides_time_rows_and_none_hides_until() {
        make(454, 454, true)
        click(find(cal, "addButton"))
        verify(find(top(), "startRow").visible)
        click(find(top(), "allDayRow"))
        verify(!find(top(), "startRow").visible)
        verify(!find(top(), "durationRow").visible)
        verify(find(top(), "dateRow").visible)
        click(find(top(), "allDayRow"))
        verify(find(top(), "startRow").visible)
        // Nothing is ever greyed: every visible row is fully opaque and enabled.
        var names = ["dateRow", "allDayRow", "startRow", "durationRow", "repeatRow"]
        for (var i = 0; i < names.length; i++) {
            compare(find(top(), names[i]).enabled, true)
            compare(find(top(), names[i]).opacity, 1)
        }
    }

    function test_add_all_day_writes_midnight_span() {
        make(454, 454, true)
        click(find(cal, "addButton"))
        top().change({ title: "Holiday" })
        click(find(top(), "allDayRow"))
        click(find(top(), "rightButton"))
        compare(depth(), 0)
        var written = Calendar.written()
        compare(written.allDay, true)
        var start = opsNamed("setStartTime")[0].value
        compare(start.getHours() + start.getMinutes(), 0)
    }

    function test_add_from_day_view_uses_the_day() {
        make(454, 454, true)
        modeValue().value = "day"
        var host = find(cal, "modeHost")
        tryVerify(function () { return find(host, "timelineFlick") !== null })
        click(find(host, "nextDay"))
        click(find(host, "addButton"))
        compare(depth(), 1)
        top().change({ title: "Tomorrow thing" })
        click(find(top(), "rightButton"))
        var start = opsNamed("setStartTime")[0].value
        compare(Qt.formatDate(start, "yyyy-MM-dd"), dayKeyOf(1))
    }

    // ---- deep link -----------------------------------------------------

    function request(text) {
        find(cal, "openRequest").value = text
    }

    function test_open_request_opens_event_and_clears_the_key() {
        addEvent("a", "Dentist", 3, 10, 30)
        make(454, 454, true)
        request(JSON.stringify({ date: dayKeyOf(3), uid: "a", ts: Date.now() }))
        tryVerify(function () { return depth() === 1 })
        compare(find(top(), "detailTitle").text, "Dentist")
        // One-shot: the key is cleared so it is never replayed.
        compare(find(cal, "openRequest").value, "")
        // Delete opens its confirmation; Cancel there comes back to the detail.
        click(find(top(), "leftButton"))
        compare(depth(), 2)
        compare(find(top(), "confirmMessage").text, "Dentist")
        click(find(top(), "leftButton"))
        compare(depth(), 1)
        compare(find(top(), "detailTitle").text, "Dentist")
        var store = find(cal, "calStore")
        verify(store.pinDay !== null)
        // Closing the detail lets the day go again.
        top().pop()
        wait(50)
        compare(depth(), 0)
        compare(store.pinDay, null)
    }

    function test_open_request_ignored_when_stale_malformed_or_unknown() {
        addEvent("a", "Dentist", 3, 10, 30)
        make(454, 454, true)
        var store = find(cal, "calStore")
        request(JSON.stringify({ date: dayKeyOf(3), uid: "a", ts: Date.now() - 10 * 60000 }))
        wait(50)
        compare(depth(), 0)
        compare(find(cal, "openRequest").value, "")
        request("not json")
        wait(50)
        compare(depth(), 0)
        request(JSON.stringify({ date: dayKeyOf(3), uid: "missing", ts: Date.now() }))
        tryCompare(store, "pinDay", null)
        compare(depth(), 0)
        compare(find(cal, "openRequest").value, "")
    }

    function test_open_request_without_uid_returns_to_the_list() {
        addEvent("a", "Dentist", 1, 10, 30)
        make(454, 454, true)
        openFirstEvent()
        click(find(top(), "rightButton"))
        compare(depth(), 2)
        request(JSON.stringify({ date: dayKeyOf(0), ts: Date.now() }))
        tryVerify(function () { return depth() === 0 })
        compare(find(cal, "modeHost").mode, "upnext")
    }

    // ---- time format ---------------------------------------------------

    function test_12_and_24_hour_times() {
        addEvent("a", "Dentist", 1, 15, 30)
        make(454, 454, true)
        var host = find(cal, "modeHost")
        var list = find(host, "eventList")
        tryVerify(function () { return eventRows(list).length > 0 })
        verify(eventRows(list)[0].rowItem.time.indexOf("15:00") >= 0)
        find(cal, "use12hValue").value = true
        tryVerify(function () { return eventRows(list)[0].rowItem.time.indexOf("PM") >= 0 })
        verify(eventRows(list)[0].rowItem.time.indexOf("3:00") >= 0)
        find(cal, "use12hValue").value = false
        tryVerify(function () { return eventRows(list)[0].rowItem.time.indexOf("15:00") >= 0 })
    }

    // ---- week start / labels --------------------------------------------

    function test_labels_follow_the_locale_and_week_start_normalises() {
        make(454, 454, true)
        compare(cal.labels.weekdaysShort.length, 7)
        compare(cal.labels.monthsShort.length, 12)
        var loc = Qt.locale().name
        if (loc === "C" || loc.indexOf("en") === 0) {
            compare(cal.labels.weekdaysShort[0], "Sun")
            compare(cal.labels.monthsShort[0], "Jan")
        }
        compare(cal.weekStart, "monday")
        find(cal, "weekStartValue").value = "sunday"
        compare(cal.weekStart, "sunday")
        find(cal, "weekStartValue").value = "bogus"
        compare(cal.weekStart, "monday")
    }

    // ---- list anchoring ------------------------------------------------

    function makeRows(n, from) {
        var rows = []
        for (var i = from; i < from + n; i++) {
            var start = new Date(2030, 0, 1 + Math.floor(i / 3), 8 + (i % 3) * 2, 0)
            var entry = Logic.normalizeEntry({ uid: "e" + i, recurrenceId: "", title: "Event " + i, location: "",
                                              allDay: false, start: start, end: new Date(start.getTime() + 3600000),
                                              recur: 0, hasRecurEnd: false, recurEnd: new Date(0),
                                              baseStart: start, readOnly: false })
            rows.push({ kind: "event", key: "e" + i, time: "t", marker: "", entry: entry })
        }
        return rows
    }

    function test_event_list_keeps_the_top_row_when_rows_are_added() {
        make(454, 454, true)
        var style = find(cal, "modeHost").style
        var comp = Qt.createComponent("../../src/EventList.qml")
        verify(comp.status === Component.Ready, comp.errorString())
        var list = comp.createObject(cal, { style: style, width: 300, height: 300, rows: makeRows(30, 10) })
        tryVerify(function () { return list.positioned && list.contentHeight > 300 })
        list.contentY = 400
        var before = list.topAnchor()
        verify(before !== null)
        // Rows are prepended and appended around the visible ones.
        list.rows = makeRows(10, 0).concat(makeRows(30, 10)).concat(makeRows(10, 40))
        tryVerify(function () { return list.topAnchor() !== null })
        var after = list.topAnchor()
        compare(after.key, before.key)
        verify(Math.abs(after.offset - before.offset) < 1, "offset " + after.offset + " vs " + before.offset)
        list.destroy()
    }

    // ---- memory and bounds ---------------------------------------------

    // Counts `target.n` up when `item` is destroyed (QML does not expose the
    // destroyed() signal, so a child is parked on the item for it).
    Component {
        id: watcher

        Item {
            property var target
            Component.onDestruction: target.n++
        }
    }

    function watch(item, target) {
        watcher.createObject(item, { target: target })
    }

    function countItems(item) {
        var n = 1
        var kids = item.children
        for (var i = 0; i < kids.length; i++)
            n += countItems(kids[i])
        return n
    }

    // Wait for pending deleteLater() calls, then compare the item count.
    function expectItems(expected, what) {
        var last = 0
        for (var i = 0; i < 50; i++) {
            last = countItems(cal)
            if (last === expected)
                return
            wait(20)
        }
        compare(last, expected, what)
    }

    function cycleModes(host, rounds) {
        var modes = ["day", "list", "upnext"]
        for (var r = 0; r < rounds; r++) {
            for (var m = 0; m < modes.length; m++) {
                modeValue().value = modes[m]
                tryCompare(host, "mode", modes[m])
                wait(10)
            }
        }
    }

    function spanDays(agenda) {
        return Math.round((agenda.endDate.getTime() - agenda.startDate.getTime()) / 86400000)
    }

    function test_switching_modes_destroys_the_previous_view_and_never_grows() {
        for (var i = 0; i < 6; i++)
            addEvent("e" + i, "Event " + i, i, 9 + i, 30)
        make(454, 454, true)
        var host = find(cal, "modeHost")
        tryCompare(Calendar, "agendas", 1)
        var gone = { n: 0 }
        watch(find(host, "eventList"), gone)
        modeValue().value = "day"
        tryCompare(host, "mode", "day")
        tryVerify(function () { return gone.n === 1 })
        cycleModes(host, 1)
        wait(50)
        var baseline = countItems(cal)
        cycleModes(host, 6)
        expectItems(baseline, "items after repeated mode switches")
        compare(Calendar.agendas, 1, "one AgendaModel for the whole app")
    }

    function test_day_navigation_keeps_a_one_day_range_and_does_not_grow() {
        for (var i = 0; i < 12; i++)
            addEvent("e" + i, "Event " + i, i - 6, 8 + (i % 6), 45)
        make(454, 454, true)
        var host = find(cal, "modeHost")
        modeValue().value = "day"
        tryCompare(host, "mode", "day")
        tryVerify(function () { return find(host, "timelineFlick") !== null })
        var agenda = find(cal, "calStore").agendaModel
        var title = find(host, "modeCaption").text
        wait(50)
        var baseline = countItems(cal)
        var before = agenda.refreshes
        for (var n = 0; n < 30; n++) {
            click(find(host, "nextDay"))
            compare(spanDays(agenda), 0)
        }
        for (var b = 0; b < 30; b++) {
            click(find(host, "previousDay"))
            compare(spanDays(agenda), 0)
        }
        compare(find(host, "modeCaption").text, title)
        // The stub refreshes once per date set, two per day change.
        verify(agenda.refreshes - before <= 2 * 60 + 2, "refreshes " + (agenda.refreshes - before))
        compare(Calendar.agendas, 1)
        expectItems(baseline, "items after 60 day changes")
    }

    function test_detail_and_form_pages_are_destroyed_when_closed() {
        addEvent("a", "Dentist", 1, 10, 30)
        make(454, 454, true)
        wait(50)
        var baseline = countItems(cal)
        var gone = { n: 0 }
        for (var i = 0; i < 6; i++) {
            openFirstEvent()
            watch(top(), gone)
            click(find(top(), "rightButton"))
            compare(depth(), 2)
            watch(top(), gone)
            click(find(top(), "dateRow"))
            compare(depth(), 3)
            watch(top(), gone)
            top().pop()
            wait(30)
            top().pop()
            wait(30)
            top().pop()
            wait(30)
            compare(depth(), 0)
        }
        tryVerify(function () { return gone.n === 18 })
        compare(Calendar.agendas, 1)
        expectItems(baseline, "items after opening and closing pages")
    }

    function test_entries_are_capped_and_flagged() {
        for (var i = 0; i < Logic.MAX_ENTRIES + 50; i++)
            addEvent("e" + i, "Event " + i, 1 + (i % 5), 6 + (i % 14), 15)
        make(454, 454, true)
        var store = find(cal, "calStore")
        tryVerify(function () { return store.loaded && store.entries.length > 0 })
        compare(store.entries.length, Logic.MAX_ENTRIES)
        verify(store.truncated)
        verify(store.agendaModel.count > Logic.MAX_ENTRIES)
        // Up Next shows at most its own cap of events plus day headers.
        verify(find(cal, "eventList").count <= Logic.UP_NEXT_CAP + Logic.UP_NEXT_DAYS + 1)
    }

    function test_the_agenda_range_stays_small_in_every_mode() {
        make(454, 454, true)
        var host = find(cal, "modeHost")
        var agenda = find(cal, "calStore").agendaModel
        tryVerify(function () { return agenda.startDate !== undefined })
        verify(spanDays(agenda) <= Logic.UP_NEXT_DAYS + 1, "up next span " + spanDays(agenda))
        modeValue().value = "day"
        tryCompare(host, "mode", "day")
        tryCompare(agenda, "startDate", agenda.endDate)
        compare(spanDays(agenda), 0)
        modeValue().value = "list"
        tryCompare(host, "mode", "list")
        tryVerify(function () { return spanDays(agenda) > 14 })
        verify(spanDays(agenda) <= Logic.LIST_DAYS_BACK + 62, "list span " + spanDays(agenda))
        modeValue().value = "upnext"
        tryCompare(host, "mode", "upnext")
        tryVerify(function () { return spanDays(agenda) <= Logic.UP_NEXT_DAYS + 1 })
        compare(Calendar.agendas, 1)
    }

    function test_returning_to_the_app_refreshes_the_clock_without_new_models() {
        make(454, 454, true)
        var host = find(cal, "modeHost")
        var store = find(cal, "calStore")
        var agenda = store.agendaModel
        tryVerify(function () { return store.loaded })
        var refreshes = agenda.refreshes
        var stale = new Date(2001, 0, 1)
        store.now = stale
        host.handleAppState(Qt.ApplicationInactive)
        compare(store.now.getTime(), stale.getTime(), "nothing happens while inactive")
        host.handleAppState(Qt.ApplicationActive)
        verify(store.now.getFullYear() > 2001)
        compare(agenda.refreshes, refreshes, "the same range is not requested again")
        compare(Calendar.agendas, 1)
    }

    // Scroll like a flick does: in steps shorter than a screen, so that the
    // view builds the delegates it passes. A jump of several screens leaves
    // it without delegates at the end, and the window cannot tell which day
    // is on top. Stops once the window has extended.
    function scrollToEnd(list, view) {
        var end = view.loadedEnd.getTime()
        for (var i = 0; i < 3000 && !view.atLimit && view.loadedEnd.getTime() === end; i++) {
            list.contentY = Math.min(list.contentY + 0.8 * list.height,
                                     list.originY + list.contentHeight - list.height)
        }
        wait(20)
    }

    // The List window slides: it never holds much more than its row budget
    // however far the user scrolls, and Today brings it back.
    function test_list_window_stays_bounded_and_today_resets_it() {
        for (var i = -20; i < 420; i++)
            addEvent("d" + i, "Daily", i, 9, 30)
        make(454, 454, true)
        var host = find(cal, "modeHost")
        modeValue().value = "list"
        tryCompare(host, "mode", "list")
        var list = find(host, "eventList")
        var view = list.parent
        var store = find(cal, "calStore")
        tryVerify(function () { return store.loaded && view.rows.length > 20 })
        var initial = Logic.listInitialWindow(view.today)
        verify(Logic.sameWindow(view.currentWindow(), initial))

        // A window change rebuilds the rows once, plus once for every answer
        // the store gives (the stub answers each of the two range edges).
        var rebuilds = 0
        var countRebuild = function () { rebuilds++ }
        var agenda = store.agendaModel
        var refreshes = agenda.refreshes
        view.rowsChanged.connect(countRebuild)
        view.setWindow(Logic.listGrowForward(view.currentWindow(), view.today, view.rows.length, view.topDay()))
        view.rowsChanged.disconnect(countRebuild)
        verify(agenda.refreshes > refreshes, "the store was asked for the new range")
        compare(rebuilds, 1 + agenda.refreshes - refreshes)
        verify(view.loadedEnd > initial.end, "the window grew")

        var budget = Logic.LIST_WINDOW_ROWS + 2 * 31 + 6
        var widest = 0
        for (var step = 0; step < 40 && !view.atLimit; step++) {
            scrollToEnd(list, view)
            widest = Math.max(widest, view.rows.length)
            verify(store.entries.length <= Logic.MAX_ENTRIES)
        }
        verify(view.atLimit, "the window reached the two year limit")
        verify(widest <= budget, "rows " + widest + " > " + budget)
        verify(view.loadedBegin > initial.begin, "the near side was released")
        verify(view.rows.length <= budget)
        compare(Calendar.agendas, 1)

        // Back at the top of a trimmed window the earlier days come back.
        var before = view.loadedBegin
        list.positionViewAtBeginning()
        list.movementEnded()
        verify(view.loadedBegin < before, "scrolling back loaded earlier days")
        for (var back = 0; back < 40 && !view.atFloor; back++) {
            list.positionViewAtBeginning()
            list.movementEnded()
            widest = Math.max(widest, view.rows.length)
        }
        verify(view.atFloor)
        verify(widest <= budget, "rows " + widest + " > " + budget)

        // Today returns to the initial window and puts the list on today.
        list.positionViewAtEnd()
        wait(20)
        view.jumpToToday()
        tryVerify(function () { return !view.jumpPending })
        verify(Logic.sameWindow(view.currentWindow(), initial))
        compare(list.topDayKey(), Logic.dayKey(view.today))
    }

    // ---- binding loops -------------------------------------------------

    // QML reports a binding loop as a warning and carries on, so run.sh fails
    // the run on any warning. A store that answers later, as the plugin's
    // does, is what lets a change handler run inside a binding and change
    // that binding's own input; every mode is driven with such answers as
    // well as immediate ones, on a calendar whose events lie far ahead so
    // that List keeps extending (an empty window never fills the screen).
    function test_no_mode_runs_into_a_binding_loop() {
        addEvent("a", "Dentist", 120, 10, 30)
        addEvent("b", "Standup", 200, 9, 15)
        addEvent("c", "Review", 500, 14, 60)
        for (var pass = 0; pass < 2; pass++) {
            Calendar.deferred = pass === 1
            make(320, 360, false)
            var host = find(cal, "modeHost")
            var store = find(cal, "calStore")
            var modes = ["list", "day", "upnext", "list", "day"]
            for (var m = 0; m < modes.length; m++) {
                modeValue().value = modes[m]
                tryCompare(host, "mode", modes[m])
                for (var n = 0; n < 40; n++) {
                    Calendar.deliver()
                    wait(5)
                }
                verify(store.loaded, modes[m] + " answered (deferred " + (pass === 1) + ")")
            }
            modeValue().value = "list"
            tryCompare(host, "mode", "list")
            var view = find(host, "eventList").parent
            for (var k = 0; k < 400 && !view.atLimit; k++) {
                Calendar.deliver()
                wait(5)
            }
            // An immediate store answers before the view has started, so only
            // a deferred one makes the list grow here.
            if (pass === 1)
                verify(view.atLimit, "List grew to its limit")
            // Changes made while the list is alive: a setting, new events,
            // a removed event.
            find(cal, "use12hValue").value = true
            wait(20)
            addEvent("d", "Lunch", 2, 12, 60)
            for (var j = 0; j < 10; j++) {
                Calendar.deliver()
                wait(5)
            }
            Calendar.remove("a", "", at(120, 10, 0))
            for (j = 0; j < 10; j++) {
                Calendar.deliver()
                wait(5)
            }
            find(cal, "use12hValue").value = false
            wait(20)
            cleanup()
        }
    }

    // A setting or store change rebuilds the rows. Swapping the list model
    // flips atYEnd, which must not extend the window from inside the `rows`
    // binding that caused the swap (a re-entrant evaluation of that binding
    // is a binding loop, and it also grew the window without any scrolling).
    function test_a_rebuild_of_the_rows_does_not_extend_from_inside_them() {
        for (var pass = 0; pass < 2; pass++) {
            Calendar.reset()
            Calendar.deferred = pass === 1
            addEvent("a", "Dentist", 1, 10, 30)
            addEvent("h", "Holiday", 0, 0, 1440, { allDay: true })
            addEvent("r", "Standup", 0, 9, 15, { recur: CalendarEvent.RecurDaily, baseStart: at(-3, 9, 0) })
            make(320, 360, false)
            var host = find(cal, "modeHost")
            modeValue().value = "list"
            tryCompare(host, "mode", "list")
            var view = find(host, "eventList").parent
            for (var k = 0; k < 60; k++) {
                Calendar.deliver()
                wait(5)
            }
            var settled = JSON.stringify(view.window)
            var flip = find(cal, "use12hValue")
            for (var f = 0; f < 6; f++) {
                flip.value = f % 2 === 0
                for (k = 0; k < 10; k++) {
                    Calendar.deliver()
                    wait(5)
                }
            }
            compare(JSON.stringify(view.window), settled, "a rebuild alone does not move the window")
            cleanup()
        }
    }

    // ---- wheels --------------------------------------------------------

    function test_time_wheels_start_on_the_current_time() {
        make(454, 454, true)
        var style = find(cal, "modeHost").style
        var comp = Qt.createComponent("../../src/TimePage.qml")
        verify(comp.status === Component.Ready, comp.errorString())
        var page = comp.createObject(cal, { style: style, width: 454, height: 454, hour: 17, minute: 45 })
        wait(50)
        var wheel = find(page, "hourWheel")
        var inner = wheel.children[wheel.children.length - 1]
        compare(inner.currentIndex, 17)
        // The selected row is centred in the wheel.
        var centre = inner.currentItem.y + inner.currentItem.height / 2 - inner.contentY
        verify(Math.abs(centre - inner.height / 2) < 2, "centre " + centre + " vs " + inner.height / 2 + " item " + inner.currentItem.height + " y " + inner.currentItem.y + " h " + style.wheelItemHeight)
        var accepted = []
        page.accepted.connect(function (h, m) { accepted = [h, m] })
        click(find(page, "rightButton"))
        compare(accepted[0], 17)
        compare(accepted[1], 45)
        page.destroy()
    }

    // ---- layout --------------------------------------------------------

    // Every visible item must stay inside the display horizontally.
    function overflow(page, w, h, label) {
        var bad = []
        var stack = [page]
        while (stack.length > 0) {
            var item = stack.pop()
            for (var i = 0; i < item.children.length; i++)
                stack.push(item.children[i])
            if (!item.visible || item.width <= 0 || item.height <= 0 || item === page)
                continue
            var p = item.mapToItem(tc, 0, 0)
            if (p.x < -0.5 || p.x + item.width > w + 0.5)
                bad.push(String(item) + " " + item.objectName + " x=" + p.x + " w=" + item.width)
        }
        verify(bad.length === 0, label + ": " + bad.join("; "))
    }

    // Buttons must lie inside the display, and on a round one inside the circle.
    function buttonsInside(page, w, h, round, label) {
        var stack = [page]
        while (stack.length > 0) {
            var item = stack.pop()
            for (var i = 0; i < item.children.length; i++)
                stack.push(item.children[i])
            var n = String(item.objectName)
            if (!item.visible || n.indexOf("Button") !== n.length - 6 || n.length < 6)
                continue
            var corners = [[0, 0], [item.width, 0], [0, item.height], [item.width, item.height]]
            for (var c = 0; c < 4; c++) {
                var p = item.mapToItem(tc, corners[c][0], corners[c][1])
                verify(p.x >= -0.5 && p.x <= w + 0.5 && p.y >= -0.5 && p.y <= h + 0.5, label + ": " + n + " outside the display")
                if (round) {
                    var dx = p.x - w / 2
                    var dy = p.y - h / 2
                    verify(Math.sqrt(dx * dx + dy * dy) <= w / 2 + 2, label + ": " + n + " clipped by the round display")
                }
            }
        }
    }

    function sizes() {
        return [
            { w: 454, h: 454, round: true, text: "standard" },
            { w: 454, h: 454, round: true, text: "extra-large" },
            { w: 320, h: 360, round: false, text: "standard" },
            { w: 320, h: 360, round: false, text: "extra-large" }
        ]
    }

    function setScale(text) {
        UiScale.textSize = text
        UiScale.controlSize = text
    }

    function test_layout_of_every_page_fits_the_display() {
        var all = sizes()
        for (var s = 0; s < all.length; s++) {
            var d = all[s]
            var label = d.w + "x" + d.h + (d.round ? " round " : " ") + d.text
            Calendar.reset()
            addEvent("a", "Dentist appointment with a long title", 1, 10, 30, { location: "Somewhere far away 12" })
            addEvent("r", "Standup", 1, 9, 15, { recur: CalendarEvent.RecurDaily, baseStart: at(-3, 9, 0) })
            setScale(d.text)
            make(d.w, d.h, d.round)
            var host = find(cal, "modeHost")
            var modes = ["upnext", "list", "day"]
            for (var m = 0; m < modes.length; m++) {
                modeValue().value = modes[m]
                tryCompare(host, "mode", modes[m])
                wait(30)
                overflow(host, d.w, d.h, label + " " + modes[m])
                buttonsInside(host, d.w, d.h, d.round, label + " " + modes[m])
                var list = find(host, "eventList")
                if (list)
                    verify(list.height > d.h * 0.3, label + " " + modes[m] + " list too short: " + list.height)
            }
            modeValue().value = "upnext"
            tryCompare(host, "mode", "upnext")
            wait(30)
            // choice page
            click(find(host, "modeButton"))
            overflow(top(), d.w, d.h, label + " choice")
            buttonsInside(top(), d.w, d.h, d.round, label + " choice")
            verify(choiceRows(top())[0].height > 0)
            top().pop()
            wait(50)
            // detail, scope choice, form, pickers
            openFirstEvent()
            overflow(top(), d.w, d.h, label + " detail")
            buttonsInside(top(), d.w, d.h, d.round, label + " detail")
            click(find(top(), "rightButton"))
            overflow(top(), d.w, d.h, label + " scope")
            pickChoice(1)
            overflow(top(), d.w, d.h, label + " form")
            buttonsInside(top(), d.w, d.h, d.round, label + " form")
            var form = top()
            var flick = find(form, "formFlick")
            verify(flick.height > 0.25 * d.h, label + " form scroll area too small: " + flick.height)
            click(find(form, "dateRow"))
            overflow(top(), d.w, d.h, label + " date")
            buttonsInside(top(), d.w, d.h, d.round, label + " date")
            top().pop()
            wait(50)
            click(find(form, "startRow"))
            overflow(top(), d.w, d.h, label + " time")
            buttonsInside(top(), d.w, d.h, d.round, label + " time")
            cleanup()
        }
    }

    // ---- text size -----------------------------------------------------

    // Every visible text must fit the box it was given: one that is wider
    // (and neither wraps nor elides) spills into its neighbour or off the
    // display. Returns how many texts were checked.
    function checkTextFits(page, label) {
        settle(page)
        var bad = []
        var n = 0
        var stack = [page]
        while (stack.length > 0) {
            var item = stack.pop()
            for (var i = 0; i < item.children.length; i++)
                stack.push(item.children[i])
            if (item.contentWidth === undefined || item.elide === undefined || !item.visible
                    || item.text === "" || item.width <= 0)
                continue
            n++
            if (item.contentWidth > item.width + 1)
                bad.push("'" + item.text + "' is " + Math.round(item.contentWidth) + " px in a "
                         + Math.round(item.width) + " px box")
        }
        verify(bad.length === 0, label + ": " + bad.join("; "))
        return n
    }

    // The first version of the Calendar used text about half this size and left
    // most of every row empty. Each font is held to a least ratio of its old
    // size (percent of the shorter side), and every row to the line it holds.
    function test_the_text_is_about_twice_the_old_size_and_every_row_holds_it() {
        var all = sizes()
        for (var s = 0; s < all.length; s++) {
            var d = all[s]
            var label = d.w + "x" + d.h + (d.round ? " round " : " ") + d.text
            Calendar.reset()
            addEvent("a", "Dentist", 1, 10, 30, { location: "Club" })
            addEvent("b", "Gym", 1, 18, 60)
            setScale(d.text)
            make(d.w, d.h, d.round)
            var style = find(cal, "modeHost").style
            var u = Math.min(d.w, d.h) / 100
            // [font, old size in percent of the shorter side, least ratio to it]
            var fonts = [["fontButton", 4.8, 1.95], ["fontTitle", 6.5, 1.95], ["fontWheel", 6.5, 1.95],
                         ["fontValue", 6.5, 1.7], ["fontHeader", 5.6, 1.55],
                         ["fontTime", 5.2, 1.45], ["fontSmall", 4.8, 1.45]]
            var f
            for (f = 0; f < fonts.length; f++) {
                var ratio = style[fonts[f][0]] / (fonts[f][1] * u)
                verify(ratio >= fonts[f][2], label + ": " + fonts[f][0] + " is only " + ratio.toFixed(2)
                       + "x the old size (least " + fonts[f][2] + ")")
            }
            // A line is about 1.4 fonts high (Open Sans; the host's DejaVu 1.17)
            var holders = [["pill", style.fontButton, style.pillHeight],
                           ["title field", style.fontTitle, style.fieldHeight],
                           ["wheel row", style.fontWheel, style.wheelItemHeight],
                           ["heading", style.fontHeader, style.headerHeight],
                           ["week strip", style.fontSmall, style.stripHeight],
                           ["+N chip", style.fontSmall, style.chipHeight],
                           ["hour", style.fontSmall, style.hourHeight]]
            for (f = 0; f < holders.length; f++)
                verify(holders[f][1] * 1.4 <= holders[f][2] + 0.5, label + ": a " + holders[f][0] + " of "
                       + Math.round(holders[f][2]) + " px cannot hold a " + Math.round(holders[f][1]) + " px line")
            cleanup()
        }
    }

    // Open Sans, the watch's font: its line box is 1.362 font sizes, with the
    // baseline 1.069 below the top; glyphs reach 0.76 above the baseline
    // (ascenders; 0.93 for accented capitals) and 0.24 below it.
    function inkOf(item, row) {
        var px = item.font.pixelSize
        var centre = item.mapToItem(row, 0, 0).y + item.topPadding
                + (item.height - item.topPadding - item.bottomPadding) / 2
        var baseline = centre + (1.069 - 0.293) / 2 * px
        var accented = /[ÀÁÂÃÄÅÇÈÉÊËÌÍÎÏÑÒÓÔÕÖÙÚÛÜ]/.test(item.text)
        return { top: baseline - (accented ? 0.93 : 0.76) * px, ascender: baseline - 0.76 * px, bottom: baseline + 0.24 * px }
    }

    // Every one-line text of a row (TightLabel), top to bottom.
    function rowLines(row) {
        var out = []
        var stack = [row]
        while (stack.length > 0) {
            var item = stack.pop()
            for (var i = 0; i < item.children.length; i++)
                stack.push(item.children[i])
            if (item.lineBox !== undefined && item.visible && item.text !== "")
                out.push(item)
        }
        out.sort(function (a, b) { return a.mapToItem(row, 0, 0).y - b.mapToItem(row, 0, 0).y })
        return out
    }

    // The text may be set tight, but its glyphs must stay inside the row and
    // clear of the line above (a TightLabel does not clip them).
    function checkRowInk(row, label) {
        var lines = rowLines(row)
        verify(lines.length >= 2, label + ": only " + lines.length + " lines")
        for (var i = 0; i < lines.length; i++) {
            var ink = inkOf(lines[i], row)
            verify(ink.top >= -1 && ink.bottom <= row.height + 1,
                   label + ": '" + lines[i].text + "' ink " + ink.top.toFixed(1) + ".." + ink.bottom.toFixed(1) + " in a " + row.height.toFixed(1) + " px row")
            for (var j = 0; j < i; j++) {
                var upper = lines[j]
                // Only a line that starts below the other is stacked on it
                if (lines[i].mapToItem(row, 0, 0).y < upper.mapToItem(row, 0, 0).y + upper.height - 0.5)
                    continue
                verify(ink.ascender >= inkOf(upper, row).bottom - 0.5,
                       label + ": '" + lines[i].text + "' touches '" + upper.text + "'")
            }
        }
    }

    // The first version's rows were the hit floor (hitBar) or the three small
    // lines of an event, and the text is now about twice as big. A row must
    // still be at most 10% taller than the old one, which was never lower than
    // the floor: two tight lines (title; time and location) and one for a
    // form value over its caption.
    function test_rows_are_at_most_ten_percent_taller_than_before_with_the_bigger_text() {
        var all = sizes()
        for (var s = 0; s < all.length; s++) {
            var d = all[s]
            var label = d.w + "x" + d.h + (d.round ? " round " : " ") + d.text
            Calendar.reset()
            addEvent("a", "Dentist", 1, 10, 30, { location: "Club" })
            addEvent("b", "Gym with a very long name that cannot fit", 1, 18, 60)
            addEvent("c", "Ärzte Überstunden", 2, 9, 30, { location: "Somewhere far away 12" })
            setScale(d.text)
            make(d.w, d.h, d.round)
            var style = find(cal, "modeHost").style
            // The old rows grew with the text setting too (1.5x at extra-large), so
            // the allowance scales with the text size above standard.
            var hitBar = style.hitBar
            var cap = (1.1 * hitBar + 1) * Math.max(1, style.textScale)
            var modes = ["list", "upnext"]
            for (var m = 0; m < modes.length; m++) {
                modeValue().value = modes[m]
                tryCompare(find(cal, "modeHost"), "mode", modes[m])
                var list = find(cal, "eventList")
                tryVerify(function () { return eventRows(list).length > 0 })
                var rows = eventRows(list)
                for (var f = 0; f < rows.length; f++) {
                    verify(rows[f].height >= style.hitBar, label + " " + modes[m] + ": row below the hit floor")
                    verify(rows[f].height <= cap, label + " " + modes[m] + ": row '" + rows[f].rowItem.entry.title + "' is "
                           + rows[f].height.toFixed(1) + " px, over " + cap.toFixed(1))
                    checkRowInk(rows[f].item, label + " " + modes[m])
                    // One height for every event row at one size
                    compare(rows[f].height, rows[0].height)
                }
            }
            cleanup()
            var page = openNewForm(d.w, d.h, d.round)
            var names = ["dateRow", "startRow", "durationRow", "repeatRow"]
            for (var n = 0; n < names.length; n++) {
                var fr = find(page, names[n])
                verify(fr !== null, label + ": " + names[n])
                verify(fr.height >= hitBar && fr.height <= cap,
                       label + ": " + names[n] + " is " + fr.height.toFixed(1) + " px, allowed " + hitBar.toFixed(1) + ".." + cap.toFixed(1))
                checkRowInk(fr, label + " " + names[n])
            }
            cleanup()
        }
    }

    function test_no_text_overflows_its_box_on_any_page_at_any_size() {
        var checked = 0
        walkPages(function (page, d, label) { checked += checkTextFits(page, label) })
        verify(checked > 100, "only " + checked + " texts were checked")
    }

    // A title with no space in it is the worst case for wrapping.
    function test_a_long_unbroken_title_is_wrapped_elided_or_fitted_at_every_size() {
        var longTitle = "Supercalifragilisticexpialidocious_annual_general_meeting_of_all_the_shareholders"
        var all = sizes()
        for (var s = 0; s < all.length; s++) {
            var d = all[s]
            var label = d.w + "x" + d.h + (d.round ? " round " : " ") + d.text
            Calendar.reset()
            addEvent("l", longTitle, 0, 10, 30, { location: longTitle })
            addEvent("h", longTitle, 0, 0, 1440, { allDay: true })
            setScale(d.text)
            make(d.w, d.h, d.round)
            var host = find(cal, "modeHost")
            var modes = ["list", "day", "upnext"]
            for (var m = 0; m < modes.length; m++) {
                modeValue().value = modes[m]
                tryCompare(host, "mode", modes[m])
                wait(30)
                verify(checkTextFits(host, label + " " + modes[m]) > 0)
                overflow(host, d.w, d.h, label + " " + modes[m])
            }
            modeValue().value = "list"
            tryCompare(host, "mode", "list")
            wait(30)
            var row = eventRowTitled(find(host, "eventList"), "Supercal")
            verify(row !== null, label + ": long row")
            click(row.item)
            compare(depth(), 1)
            verify(checkTextFits(top(), label + " detail") > 0)
            overflow(top(), d.w, d.h, label + " detail")
            click(find(top(), "rightButton"))
            if (find(top(), "choiceList") !== null)
                pickChoice(1)
            compare(find(top(), "titleText").text, longTitle)
            verify(checkTextFits(top(), label + " form") > 0)
            overflow(top(), d.w, d.h, label + " form")
            cleanup()
        }
    }


    // What a control can see of itself: its rectangle on the display, cut to
    // every clipping ancestor.
    function visibleRect(item, w, h) {
        var p = item.mapToItem(tc, 0, 0)
        var x0 = Math.max(0, p.x)
        var y0 = Math.max(0, p.y)
        var x1 = Math.min(w, p.x + item.width)
        var y1 = Math.min(h, p.y + item.height)
        for (var a = item.parent; a && a !== tc; a = a.parent) {
            if (!a.clip)
                continue
            var q = a.mapToItem(tc, 0, 0)
            x0 = Math.max(x0, q.x)
            y0 = Math.max(y0, q.y)
            x1 = Math.min(x1, q.x + a.width)
            y1 = Math.min(y1, q.y + a.height)
        }
        return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 }
    }

    // The shell's BorderGestureArea sits over every app and takes any touch
    // that starts within a band along the top and left edges, so a control
    // that starts there never sees a tap (on the watch the title field and
    // the mode pill could not be tapped). The band is a fraction of the
    // display, 0.1 unless a machine sets another; the larger side is taken to
    // be safe. A control is whatever takes a tap or a drag: a MouseArea, a
    // text input or a wheel. Wide rows may reach into the left band because
    // most of them lies outside it. Returns how many controls were checked.
    function checkEdgeBand(page, w, h, label) {
        var band = Math.max(w, h) * DeviceSpecs.borderGestureWidth
        var bad = []
        var checked = 0
        var stack = [page]
        while (stack.length > 0) {
            var item = stack.pop()
            for (var i = 0; i < item.children.length; i++)
                stack.push(item.children[i])
            var control = item.acceptedButtons !== undefined || item.cursorPosition !== undefined
                || item.snapMode === ListView.SnapToItem
            if (!control || !item.visible || item.enabled === false)
                continue
            var r = visibleRect(item, w, h)
            if (r.w <= 0 || r.h <= 0)
                continue
            checked++
            var name = String(item.objectName !== "" ? item.objectName : item) + " at " + Math.round(r.x) + "," + Math.round(r.y)
            if (r.y < band + 1)
                bad.push(name + " starts in the top band")
            if (r.w < w * 0.6 && r.x < band + 1)
                bad.push(name + " starts in the left band")
        }
        verify(checked > 0, label + ": found no controls")
        verify(bad.length === 0, label + ": " + bad.join("; "))
        return checked
    }

    function test_the_band_is_a_fraction_of_the_display() {
        // The stub must stay a real fraction like the shell's DeviceSpecs.
        verify(DeviceSpecs.borderGestureWidth > 0 && DeviceSpecs.borderGestureWidth < 0.5)
        make(320, 360, false)
        var style = find(cal, "modeHost").style
        verify(style !== null)
        compare(style.edgeBand, 360 * DeviceSpecs.borderGestureWidth)
        verify(style.controlTop >= style.edgeBand + 2)
        verify(style.controlInset >= style.edgeBand + 2)
    }

    // The bottom bar as the style lays it out, in display coordinates.
    function barBox(style, w, h) {
        var left = style.round ? (w - style.barWidth) / 2 : w - style.barWidth
        var bottom = h - style.bottomMargin
        return { left: left, right: left + style.barWidth, top: bottom - style.barHeight, bottom: bottom }
    }

    // Cancel (or Today) sits in the bottom-left corner of the bar and confirm
    // (or Add) in the bottom-right one, a gap apart; a button on its own keeps
    // its corner. Returns how many buttons were checked.
    function checkCorners(page, d, label) {
        var style = find(cal, "modeHost").style
        var box = barBox(style, d.w, d.h)
        var names = [["leftButton", "left"], ["todayButton", "left"], ["rightButton", "right"], ["addButton", "right"]]
        var found = { left: null, right: null }
        var n = 0
        for (var i = 0; i < names.length; i++) {
            var b = find(page, names[i][0])
            if (!b || !b.visible)
                continue
            var p = b.mapToItem(tc, 0, 0)
            var side = names[i][1]
            var what = label + ": " + names[i][0]
            if (side === "left") {
                compare(Math.round(p.x), Math.round(box.left), what + " is in the left corner")
                verify(p.x >= style.edgeBand + 1, what + " is under the edge band")
            } else {
                compare(Math.round(p.x + b.width), Math.round(box.right), what + " is in the right corner")
            }
            compare(Math.round(p.y + b.height), Math.round(box.bottom), what + " is on the bottom line")
            found[side] = { x: p.x, w: b.width }
            n++
        }
        if (found.left && found.right) {
            var gap = found.right.x - (found.left.x + found.left.w)
            verify(gap >= d.w * 0.1, label + ": only " + Math.round(gap) + " px between the two buttons")
        }
        return n
    }

    function test_ok_and_cancel_sit_in_the_bottom_corners() {
        walkPages(function (page, d, label) {
            var n = checkCorners(page, d, label)
            if (/ (upnext|list|day)$/.test(label))
                verify(n >= 1, label + " has its Add button")
            if (/ (confirm|detail|form|date|until|time 12h)$/.test(label))
                compare(n, 2, label + " has Cancel and OK")
            if (/ (delete scope|scope)$/.test(label))
                compare(n, 1, label + " has Cancel only")
        })
    }

    function tapAt(x, y) {
        settle(tc)
        mouseClick(tc, x, y)
    }

    // A thumb that lands near the outer end of a bottom-bar corner hits that
    // corner's button, and one that lands in the edge band hits nothing.
    function test_taps_in_the_corners_hit_cancel_and_ok() {
        var all = sizes()
        for (var s = 0; s < all.length; s++) {
            var d = all[s]
            var label = d.w + "x" + d.h + (d.round ? " round " : " ") + d.text
            Calendar.reset()
            addEvent("a", "Dentist", 0, 23, 30)
            setScale(d.text)
            make(d.w, d.h, d.round)
            var style = find(cal, "modeHost").style
            var box = barBox(style, d.w, d.h)
            var y = box.bottom - 10
            var leftX = box.left + 10
            var rightX = box.right - 10
            var bandX = style.edgeBand / 2
            var bandY = (box.top + box.bottom) / 2

            // Up Next has no Today button, so Add owns the right corner alone.
            tapAt(leftX, y)
            compare(depth(), 0, label + ": nothing in the empty left corner")
            tapAt(rightX, y)
            compare(depth(), 1, label + ": Add in the right corner")
            tapAt(leftX, y)
            compare(depth(), 0, label + ": the form's Cancel in the left corner")
            compare(opsNamed("save").length, 0)

            openFirstEvent()
            tapAt(bandX, bandY)
            compare(depth(), 1, label + ": a tap in the edge band hits no control")
            tapAt(leftX, y)
            compare(depth(), 2, label + ": Delete in the left corner")
            compare(find(top(), "confirmTitle").text, "Delete event?")
            tapAt(leftX, y)
            compare(depth(), 1, label + ": Cancel in the left corner")
            tapAt(rightX, y)
            compare(depth(), 2, label + ": Edit in the right corner")
            verify(find(top(), "titleField") !== null)
            tapAt(leftX, y)
            compare(depth(), 1, label + ": Cancel leaves the form")
            tapAt(rightX, y)
            compare(depth(), 2)
            tapAt(rightX, y)
            compare(depth(), 0, label + ": OK in the right corner saves")
            compare(opsNamed("save").length, 1)

            openFirstEvent()
            tapAt(leftX, y)
            compare(depth(), 2)
            tapAt(rightX, y)
            compare(depth(), 0, label + ": the confirmation's Delete in the right corner")
            compare(opsNamed("removeAll").length, 1)
            cleanup()
        }
    }

    function test_no_control_starts_in_the_edge_band() {
        walkPages(function (page, d, label) {
            var n = checkEdgeBand(page, d.w, d.h, label)
            if (/ (upnext|list|day)$/.test(label))
                verify(n >= 2, label + " checked " + n)
        })
    }

    // Visits every page of the app at the four display sizes (the three
    // modes, the mode chooser, a detail, the scope choice, the form and its
    // pickers) and calls check(page, size, label) on each.
    function walkPages(check) {
        var all = sizes()
        for (var s = 0; s < all.length; s++) {
            var d = all[s]
            var label = d.w + "x" + d.h + (d.round ? " round " : " ") + d.text
            Calendar.reset()
            addEvent("a", "Dentist appointment with a long title", 1, 10, 30, { location: "Somewhere far away 12" })
            addEvent("h", "Holiday", 0, 0, 1440, { allDay: true })
            addEvent("r", "Standup", 0, 9, 15, { recur: CalendarEvent.RecurDaily, baseStart: at(-3, 9, 0) })
            setScale(d.text)
            make(d.w, d.h, d.round)
            var host = find(cal, "modeHost")
            var modes = ["upnext", "list", "day"]
            for (var m = 0; m < modes.length; m++) {
                modeValue().value = modes[m]
                tryCompare(host, "mode", modes[m])
                wait(30)
                check(host, d, label + " " + modes[m])
                if (modes[m] === "day") {
                    verify(find(host, "previousDay").visible)
                    verify(find(host, "allDayStrip").visible, "an all-day chip is on show")
                }
            }
            modeValue().value = "list"
            tryCompare(host, "mode", "list")
            wait(30)
            click(find(host, "modeButton"))
            check(top(), d, label + " choice")
            top().pop()
            wait(50)
            // The single event: its delete confirmation (two corner buttons).
            var dentist = eventRowTitled(find(host, "eventList"), "Dentist")
            verify(dentist !== null, label + ": Dentist row")
            click(dentist.item)
            compare(depth(), 1)
            click(find(top(), "leftButton"))
            compare(depth(), 2)
            check(top(), d, label + " confirm")
            top().pop()
            wait(50)
            top().pop()
            wait(50)
            compare(depth(), 0)
            // The repeating event: its scope choices are part of the way to the form.
            var standup = eventRowTitled(find(host, "eventList"), "Standup")
            verify(standup !== null, label + ": Standup row")
            click(standup.item)
            compare(depth(), 1)
            check(top(), d, label + " detail")
            click(find(top(), "leftButton"))
            check(top(), d, label + " delete scope")
            top().pop()
            wait(50)
            click(find(top(), "rightButton"))
            check(top(), d, label + " scope")
            pickChoice(1)
            var form = top()
            check(form, d, label + " form")
            verify(find(form, "titleField").visible)
            click(find(form, "repeatRow"))
            check(top(), d, label + " repeat")
            pickChoice(2)
            verify(find(form, "untilRow").visible)
            click(find(form, "dateRow"))
            check(top(), d, label + " date")
            top().pop()
            wait(50)
            click(find(form, "untilRow"))
            verify(find(top(), "neverButton").visible)
            check(top(), d, label + " until")
            top().pop()
            wait(50)
            find(cal, "use12hValue").value = true
            click(find(form, "startRow"))
            verify(find(top(), "periodWheel").visible)
            check(top(), d, label + " time 12h")
            cleanup()
            // A new event starts with an empty title, which shows the quick titles.
            make(d.w, d.h, d.round)
            click(find(cal, "addButton"))
            compare(depth(), 1)
            verify(find(top(), "quickTitles").visible)
            check(top(), d, label + " new form")
            cleanup()
        }
    }

    // ---- the title field -----------------------------------------------------

    // The band makes the top bar taller; the week strip must still fit on the
    // square display at standard text (it is a navigation aid for Day).
    function test_the_week_strip_still_fits_the_square_display() {
        make(320, 360, false)
        modeValue().value = "day"
        tryCompare(find(cal, "modeHost"), "mode", "day")
        var host = find(cal, "modeHost")
        wait(30)
        verify(find(host, "weekStrip").visible)
        verify(checkEdgeBand(host, 320, 360, "day with strip") >= 4)
        cleanup()
    }

    // The title box only shows the text; a tap anywhere on it, also on its
    // lower part, opens the keyboard. The keyboard is not built before that.
    function test_a_tap_anywhere_in_the_title_box_opens_the_keyboard() {
        make(320, 360, false)
        click(find(cal, "addButton"))
        compare(depth(), 1)
        var page = top()
        var field = find(page, "titleField")
        var loader = find(page, "keyboardLoader")
        compare(page.typing, false)
        compare(loader.active, false, "no keyboard until the title is tapped")
        verify(find(page, "tapKeyboard") === null)
        verify(find(page, "formFlick").visible)
        // The tap must start well inside the visible box, near its lower edge.
        settle(field)
        mouseClick(field, field.width / 2, field.height - 3)
        compare(page.typing, true)
        compare(loader.active, true)
        var board = find(page, "tapKeyboard")
        verify(board !== null && board.visible)
        verify(!find(page, "formFlick").visible, "the form gives way to the keys")
        verify(!find(page, "rightButton").visible)
        // OK closes the keyboard and the form is back.
        click(find(board, "key_ok"))
        compare(page.typing, false)
        verify(find(page, "formFlick").visible)
        verify(find(page, "rightButton").visible)
        // The rows below the field are not affected.
        click(find(page, "repeatRow"))
        compare(depth(), 2)
    }

    // ---- quick titles and the keyboard hint ----------------------------------

    function openNewForm(w, h, round) {
        make(w, h, round)
        click(find(cal, "addButton"))
        compare(depth(), 1)
        return top()
    }

    // The text item inside a control, by its string.
    function textItem(root, text) {
        var stack = [root]
        while (stack.length > 0) {
            var item = stack.pop()
            for (var i = 0; i < item.children.length; i++)
                stack.push(item.children[i])
            if (item.contentWidth !== undefined && item.text === text)
                return item
        }
        return null
    }

    // A title can be set with one tap and no typing at all.
    function test_a_quick_title_sets_the_title_in_one_tap() {
        var page = openNewForm(320, 360, false)
        var quick = find(page, "quickTitles")
        var field = find(page, "titleField")
        verify(quick.visible)
        var names = ["Meeting", "Call", "Lunch", "Workout", "Birthday", "Reminder"]
        for (var i = 0; i < names.length; i++) {
            var chip = find(quick, "quickTitle" + i)
            verify(chip !== null, "chip " + i)
            compare(chip.text, names[i])
        }
        compare(find(quick, "quickTitle" + names.length), null)
        // A title hides them (they are never greyed), clearing it brings them back.
        page.change({ title: "x" })
        verify(!quick.visible)
        page.change({ title: "" })
        verify(quick.visible)
        click(find(quick, "quickTitle2"))
        compare(page.form.title, "Lunch")
        compare(field.text, "Lunch")
        verify(!quick.visible, "the chips give way to the rest of the form")
        compare(find(page, "formFlick").contentY, 0)
        compare(page.error, "")
        click(find(page, "rightButton"))
        compare(depth(), 0)
        compare(opsNamed("createNewEvent").length, 1)
        compare(Calendar.written().displayLabel, "Lunch")
    }

    // A quick title replaces the "Enter a title" error like typing does.
    function test_a_quick_title_clears_the_title_error() {
        var page = openNewForm(454, 454, true)
        click(find(page, "rightButton"))
        compare(depth(), 1)
        verify(find(page, "errorLabel").visible)
        click(find(find(page, "quickTitles"), "quickTitle4"))
        compare(find(page, "titleField").text, "Birthday")
        verify(!find(page, "errorLabel").visible)
        click(find(page, "rightButton"))
        compare(depth(), 0)
        compare(Calendar.written().displayLabel, "Birthday")
    }

    // An edited event has a title already, so the form shows no chips.
    function test_an_edited_event_shows_no_quick_titles() {
        addEvent("a", "Dentist", 0, 23, 30)
        make(320, 360, false)
        openFirstEvent()
        click(find(top(), "rightButton"))
        verify(find(top(), "titleField") !== null)
        verify(!find(top(), "quickTitles").visible)
    }

    // Every chip survives a few pixels of finger wobble, and its label fits.
    function test_every_quick_title_takes_a_wobbling_tap_and_fits_its_pill() {
        var all = sizes()
        for (var s = 0; s < all.length; s++) {
            var d = all[s]
            var label = d.w + "x" + d.h + (d.round ? " round " : " ") + d.text
            setScale(d.text)
            var page = openNewForm(d.w, d.h, d.round)
            var field = find(page, "titleField")
            var quick = find(page, "quickTitles")
            for (var i = 0; i < 6; i++) {
                var chip = find(quick, "quickTitle" + i)
                var shape = find(chip, "pillShape")
                var text = textItem(chip, chip.text)
                verify(text !== null && text.contentWidth <= shape.width - 4, label + ": " + chip.text + " does not fit its pill (" + (text ? text.contentWidth : -1) + " vs " + shape.width + ")")
                var area = tapAreas(chip)[0]
                verify(area !== undefined, label + ": " + chip.text + " has no tap area")
                compare(wobbleTap(area, i % 2 === 0 ? 0 : 8, i % 2 === 0 ? 8 : -8), 1, label + ": " + chip.text)
                compare(page.form.title, chip.text, label)
                compare(field.text, chip.text, label)
                page.change({ title: "" })
                verify(quick.visible, label)
            }
            cleanup()
        }
    }

    // ---- the tap keyboard ----------------------------------------------------

    // Opens a new form and taps its title; returns the keyboard.
    function openKeyboard(w, h, round) {
        var page = openNewForm(w, h, round)
        click(find(page, "titleHit"))
        compare(page.typing, true)
        var board = find(page, "tapKeyboard")
        verify(board !== null && board.visible)
        settle(board)
        return board
    }

    function keyItem(board, id) {
        var key = find(board, "key_" + id)
        verify(key !== null, "no key " + id)
        return key
    }

    function tapKey(board, id) {
        var key = keyItem(board, id)
        mouseClick(key, key.width / 2, key.height / 2)
    }

    function typeKeys(board, text) {
        for (var i = 0; i < text.length; i++)
            tapKey(board, text.charAt(i))
    }

    // The keys, their text, caps, space, backspace, the digits page and OK
    // all work through real taps, and the form's title follows live.
    function test_the_keys_type_into_the_title() {
        var board = openKeyboard(320, 360, false)
        var page = top()
        compare(board.text, "")
        verify(board.upper, "the first letter is a capital")
        typeKeys(board, "hello")
        compare(board.text, "Hello")
        compare(page.form.title, "Hello", "the form follows live")
        verify(!board.upper)
        tapKey(board, "space")
        compare(board.text, "Hello ")
        tapKey(board, "space")
        compare(board.text, "Hello ", "a second space is ignored")
        // Shift gives one capital, then back to lower case.
        tapKey(board, "shift")
        verify(board.upper)
        tapKey(board, "w")
        compare(board.text, "Hello W")
        verify(!board.upper)
        typeKeys(board, "orld")
        compare(board.text, "Hello World")
        // Shift pressed twice cancels itself.
        tapKey(board, "shift")
        tapKey(board, "shift")
        tapKey(board, "x")
        compare(board.text, "Hello Worldx")
        tapKey(board, "back")
        // Digits and symbols page and back.
        tapKey(board, "page")
        verify(board.symbols)
        verify(find(board, "key_1") !== null && find(board, "key_q") === null)
        typeKeys(board, "12")
        tapKey(board, "!")
        compare(board.text, "Hello World12!")
        compare(page.form.title, "Hello World12!")
        tapKey(board, "page")
        verify(!board.symbols)
        verify(find(board, "key_q") !== null)
        verify(!board.upper, "back on the letters page: no capital mid-sentence")
        for (var i = 0; i < 3; i++)
            tapKey(board, "back")
        compare(board.text, "Hello World")
        for (i = 0; i < 11; i++)
            tapKey(board, "back")
        compare(board.text, "")
        compare(page.form.title, "")
        verify(board.upper, "an empty title starts with a capital again")
        tapKey(board, "back")
        compare(board.text, "", "backspace on nothing does nothing")
        // OK returns to the form with the title in place; Save writes it.
        typeKeys(board, "gym")
        tapKey(board, "ok")
        compare(page.typing, false)
        compare(find(page, "titleField").text, "Gym")
        click(find(page, "rightButton"))
        compare(depth(), 0)
        compare(Calendar.written().displayLabel, "Gym")
    }

    // The keyboard opens on the title already there, keeps it and capitalises
    // after a sentence end.
    function test_the_keyboard_continues_an_existing_title() {
        addEvent("a", "Dentist", 1, 10, 30)
        make(320, 360, false)
        openFirstEvent()
        click(find(top(), "rightButton"))
        var page = top()
        click(find(page, "titleHit"))
        var board = find(page, "tapKeyboard")
        compare(board.text, "Dentist")
        verify(!board.upper, "no forced capital in the middle of a word")
        tapKey(board, "space")
        typeKeys(board, "at")
        compare(board.text, "Dentist at")
        board.begin("Done.")
        verify(!board.upper)
        tapKey(board, "space")
        compare(board.text, "Done. ")
        verify(board.upper, "a capital after a full stop")
        // The limit is a hard one, and a text of its length still types nothing more.
        board.begin("")
        board.text = new Array(board.maxLength + 1).join("a")
        tapKey(board, "b")
        compare(board.text.length, board.maxLength)
        tapKey(board, "ok")
    }

    // What is typed is always on show: the title field sits above every key,
    // inside the display, shows the text with a caret at its end, and a long
    // text keeps its end (and the caret) in view.
    function test_the_typed_title_is_always_visible() {
        var all = sizes()
        for (var s = 0; s < all.length; s++) {
            var d = all[s]
            var label = d.w + "x" + d.h + (d.round ? " round " : " ") + d.text
            setScale(d.text)
            var board = openKeyboard(d.w, d.h, d.round)
            var field = find(board, "keyboardField")
            var typed = find(board, "typedText")
            var caret = find(board, "caret")
            var holder = find(board, "typedPlaceholder")
            verify(field.visible && typed.visible && caret.visible, label)
            verify(holder.visible, label + ": the placeholder shows while empty")
            compare(holder.text, "Title")
            typeKeys(board, "dentist")
            verify(!holder.visible, label)
            compare(typed.text, "Dentist")
            verify(typed.contentWidth > 0, label)
            // Opaque and readable: dark text on the white field.
            compare(typed.color.a, 1)
            compare(field.color.a, 1)
            compare(caret.color.a, 1)
            verify(field.height >= d.h * 0.1, label + ": a large field, " + field.height)
            verify(typed.font.pixelSize >= d.h * 0.07, label + ": large text, " + typed.font.pixelSize)
            // Above every key, on the display.
            var lowest = d.h
            for (var i = 0; i < board.keys.length; i++)
                lowest = Math.min(lowest, board.keys[i].y)
            verify(field.y + field.height <= lowest, label + ": the field is above the keys")
            var corners = [[0, 0], [field.width, 0], [0, field.height], [field.width, field.height]]
            for (var c = 0; c < 4; c++) {
                var p = field.mapToItem(tc, corners[c][0], corners[c][1])
                verify(p.x >= -0.5 && p.x <= d.w + 0.5 && p.y >= -0.5 && p.y <= d.h + 0.5, label + ": field off the display")
                if (d.round) {
                    var dx = p.x - d.w / 2
                    var dy = p.y - d.h / 2
                    verify(Math.sqrt(dx * dx + dy * dy) <= d.w / 2 + 1, label + ": the round display clips the field")
                }
            }
            // The caret follows the text and stays inside the field.
            verify(caret.x >= typed.x + typed.contentWidth - 1 && caret.x + caret.width <= field.width, label + ": caret")
            board.begin("")
            board.text = "A very long title that cannot fit in one line of the field, but ends here"
            verify(typed.contentWidth <= typed.width + 0.5, label + ": long text is elided, not clipped")
            verify(caret.x + caret.width <= field.width, label + ": the caret stays in the field")
            compare(typed.elide, Text.ElideLeft, label + ": the end of the text stays")
            cleanup()
        }
    }

    // The finger hides the key it is on, so the pressed key turns opaque amber
    // and a bubble above it shows the letter. The character is typed on
    // release, over the key the finger is on, so a slide corrects a slip.
    function test_a_pressed_key_is_highlighted_and_previewed_above_the_finger() {
        var all = sizes()
        for (var s = 0; s < all.length; s++) {
            var d = all[s]
            var label = d.w + "x" + d.h + (d.round ? " round " : " ") + d.text
            setScale(d.text)
            var board = openKeyboard(d.w, d.h, d.round)
            var style = board.style
            var bubble = find(board, "keyPreview")
            verify(!bubble.visible, label + ": no bubble without a press")
            var g = keyItem(board, "g")
            mousePress(g, g.width / 2, g.height / 2, Qt.LeftButton)
            verify(bubble.visible, label)
            compare(g.color, style.keyPressed, label + ": the key is highlighted")
            compare(bubble.color, style.keyPreviewFill)
            compare(bubble.color.a, 1)
            compare(bubble.border.color.a, 1)
            // The first letter is a capital, and the bubble shows it.
            compare(textItem(bubble, "G") !== null, true, label + ": the bubble shows the letter")
            verify(bubble.y + bubble.height <= g.y, label + ": the bubble is above the key (" + bubble.y + "+" + bubble.height + " vs " + g.y + ")")
            verify(bubble.height >= g.height * 0.6, label)
            verify(bubble.width >= g.width, label)
            var corners = [[0, 0], [bubble.width, 0], [0, bubble.height], [bubble.width, bubble.height]]
            for (var c = 0; c < 4; c++) {
                var p = bubble.mapToItem(tc, corners[c][0], corners[c][1])
                verify(p.x >= -0.5 && p.x <= d.w + 0.5 && p.y >= -0.5 && p.y <= d.h + 0.5, label + ": the bubble leaves the display")
                if (d.round) {
                    var dx = p.x - d.w / 2
                    var dy = p.y - d.h / 2
                    verify(Math.sqrt(dx * dx + dy * dy) <= d.w / 2 + 1, label + ": the round display clips the bubble")
                }
            }
            // Slide to the key on the right: the highlight and the bubble follow.
            var h = keyItem(board, "h")
            var hp = h.mapToItem(g, h.width / 2, h.height / 2)
            mouseMove(g, hp.x, hp.y, 10, Qt.LeftButton)
            compare(h.color, style.keyPressed, label + ": the highlight follows the finger")
            compare(g.color, style.keyFill)
            verify(textItem(bubble, "H") !== null)
            mouseRelease(g, hp.x, hp.y, Qt.LeftButton)
            verify(!bubble.visible, label + ": the bubble goes away")
            compare(board.text, "H", label + ": typed on release over the key the finger is on")
            // A press that slides off every key types nothing.
            mousePress(h, h.width / 2, h.height / 2, Qt.LeftButton)
            mouseMove(h, -h.x - 5, h.height / 2, 10, Qt.LeftButton)
            mouseRelease(h, -h.x - 5, h.height / 2, Qt.LeftButton)
            compare(board.text, "H", label + ": a slide off the keys types nothing")
            // A special key has no bubble.
            var space = keyItem(board, "space")
            mousePress(space, space.width / 2, space.height / 2, Qt.LeftButton)
            verify(!bubble.visible, label + ": no bubble for space")
            compare(space.color, style.keyPressed)
            mouseRelease(space, space.width / 2, space.height / 2, Qt.LeftButton)
            compare(board.text, "H ")
            cleanup()
        }
    }

    // Holding Backspace repeats, and the repeat timer exists only while the
    // key is down: nothing runs when the keyboard is idle.
    function test_holding_backspace_repeats_and_nothing_runs_when_idle() {
        var board = openKeyboard(320, 360, false)
        var timer = find(board, "repeatTimer")
        verify(timer !== null)
        compare(timer.running, false, "idle: no timer")
        board.begin("abcdefghijklmnopqrstuvwxyz")
        compare(timer.running, false)
        var back = keyItem(board, "back")
        mousePress(back, back.width / 2, back.height / 2, Qt.LeftButton)
        compare(timer.running, true, "held: the timer runs")
        compare(board.text.length, 26, "nothing is erased by the press itself")
        tryVerify(function () { return board.text.length < 26 }, 2000)
        tryVerify(function () { return board.text.length < 22 }, 2000)
        mouseRelease(back, back.width / 2, back.height / 2, Qt.LeftButton)
        compare(timer.running, false, "released: the timer stops")
        var left = board.text.length
        wait(150)
        compare(board.text.length, left, "released: no more repeats, no extra erase on release")
        compare(timer.interval, 400, "the next hold starts with the long pause again")
        // A short tap erases exactly one character.
        tapKey(board, "back")
        compare(board.text.length, left - 1)
        compare(timer.running, false)
        // Sliding off Backspace stops it too.
        mousePress(back, back.width / 2, back.height / 2, Qt.LeftButton)
        compare(timer.running, true)
        var q = keyItem(board, "q")
        var qp = q.mapToItem(back, q.width / 2, q.height / 2)
        mouseMove(back, qp.x, qp.y, 10, Qt.LeftButton)
        compare(timer.running, false)
        mouseRelease(back, qp.x, qp.y, Qt.LeftButton)
        // Closing the keyboard with the key down cancels the press.
        compare(timer.running, false)
    }

    // Keys sit on the display, never in the shell's left and top edge bands,
    // inside the circle on a round display, at least a stated size, in four
    // rows that do not overlap.
    function test_every_key_is_in_the_safe_area_and_big_enough() {
        var all = sizes()
        var report = []
        for (var s = 0; s < all.length; s++) {
            var d = all[s]
            var label = d.w + "x" + d.h + (d.round ? " round " : " ") + d.text
            setScale(d.text)
            var board = openKeyboard(d.w, d.h, d.round)
            var style = board.style
            var band = style.edgeBand
            var minLetter = Infinity
            var minHeight = Infinity
            for (var page = 0; page < 2; page++) {
                var keys = board.keys
                compare(keys.length, 31, label + ": key count")
                for (var i = 0; i < keys.length; i++) {
                    var k = keys[i]
                    var item = keyItem(board, k.id)
                    var p = item.mapToItem(tc, 0, 0)
                    verify(p.x >= band + 0.5, label + ": " + k.id + " starts in the left band (" + p.x + " vs " + band + ")")
                    verify(p.y >= band + 0.5, label + ": " + k.id + " starts in the top band (" + p.y + " vs " + band + ")")
                    verify(p.x + item.width <= d.w + 0.5 && p.y + item.height <= d.h + 0.5, label + ": " + k.id + " leaves the display")
                    if (d.round) {
                        var cs = [[0, 0], [item.width, 0], [0, item.height], [item.width, item.height]]
                        for (var c = 0; c < 4; c++) {
                            var q = item.mapToItem(tc, cs[c][0], cs[c][1])
                            var dx = q.x - d.w / 2
                            var dy = q.y - d.h / 2
                            verify(Math.sqrt(dx * dx + dy * dy) <= d.w / 2 - 1, label + ": " + k.id + " corner outside the circle")
                        }
                    }
                    // A key is never squeezed to a sliver.
                    verify(item.width >= (k.kind === "char" ? Math.round(d.w * 0.06) : Math.round(d.w * 0.1)), label + ": " + k.id + " is " + item.width + " wide")
                    verify(item.height >= Math.round(d.h * 0.14), label + ": " + k.id + " is " + item.height + " high")
                    if (k.kind === "char")
                        minLetter = Math.min(minLetter, item.width)
                    minHeight = Math.min(minHeight, item.height)
                    // No two keys overlap.
                    for (var j = i + 1; j < keys.length; j++) {
                        var o = keys[j]
                        verify(!(k.x < o.x + o.w && o.x < k.x + k.w && k.y < o.y + o.h && o.y < k.y + k.h), label + ": " + k.id + " overlaps " + o.id)
                    }
                }
                // OK sits in the bottom-right corner.
                var ok = board.okKey
                verify(ok.x + ok.w > d.w * 0.6 && ok.y > d.h * 0.6, label + ": OK is bottom-right")
                if (page === 0)
                    tapKey(board, "page")
            }
            tapKey(board, "page")
            verify(minLetter >= Math.round(d.w * 0.06), label)
            report.push(label + ": letter keys >= " + Math.round(minLetter) + " x " + Math.round(minHeight) + " px")
            cleanup()
        }
        console.log("keyboard keys (min letter key w x h): " + report.join(" | "))
    }

    // The keyboard is built on the first tap on the title, not with the form,
    // so the first frame of the app and the form do not pay for it.
    function test_the_keyboard_is_not_built_before_it_is_needed() {
        make(320, 360, false)
        verify(find(cal, "tapKeyboard") === null)
        click(find(cal, "addButton"))
        var page = top()
        verify(find(page, "tapKeyboard") === null, "the form opens without it")
        compare(find(page, "keyboardLoader").active, false)
        click(find(page, "titleHit"))
        verify(find(page, "tapKeyboard") !== null)
        compare(find(page, "keyboardLoader").active, true)
    }

    // The hit floor binds every button and row; only keys are smaller, and
    // the keyboard's one touch area is the whole page, not a control.
    function test_the_keyboard_is_the_only_page_with_sub_floor_targets() {
        var all = sizes()
        for (var s = 0; s < all.length; s++) {
            var d = all[s]
            var label = d.w + "x" + d.h + (d.round ? " round " : " ") + d.text
            setScale(d.text)
            var page = openNewForm(d.w, d.h, d.round)
            click(find(page, "titleHit"))
            var board = find(page, "tapKeyboard")
            var areas = tapAreas(board)
            compare(areas.length, 1, label + ": one touch area on the keyboard")
            compare(areas[0].objectName, "keyboardTouch")
            compare(areas[0].width, board.width)
            compare(areas[0].height, board.height)
            // With the keyboard up there is no other page control reachable.
            verify(!find(page, "formFlick").visible)
            verify(!find(page, "rightButton").visible)
            verify(!find(page, "leftButton").visible)
            // The form's own controls, back on show, still clear the floor.
            tapKey(board, "ok")
            checkHitFloor(page, d, label)
            cleanup()
        }
    }

    // A closed form takes its chips and keyboard with it: opening and closing
    // it repeatedly (with the keyboard used and a chip tapped) leaves the
    // object count where it started.
    function test_the_form_and_its_keyboard_are_destroyed_with_the_page() {
        make(320, 360, false)
        wait(50)
        var baseline = countItems(cal)
        var gone = { n: 0 }
        for (var i = 0; i < 6; i++) {
            click(find(cal, "addButton"))
            compare(depth(), 1)
            var page = top()
            watch(page, gone)
            click(find(page, "titleHit"))
            var board = find(page, "tapKeyboard")
            typeKeys(board, "ab")
            tapKey(board, "page")
            tapKey(board, "ok")
            verify(find(page, "keyboardLoader").active)
            click(find(page, "leftButton"))
            compare(depth(), 0)
        }
        tryVerify(function () { return gone.n === 6 })
        verify(find(cal, "tapKeyboard") === null, "no form, no keyboard")
        verify(find(cal, "quickTitles") === null, "no form, no chips")
        expectItems(baseline, "items after opening and closing the form")
    }

    // ---- touch targets -------------------------------------------------------

    // Every tap handler on show (they are all MouseAreas).
    function tapAreas(root) {
        var out = []
        var stack = [root]
        while (stack.length > 0) {
            var item = stack.pop()
            for (var i = 0; i < item.children.length; i++)
                stack.push(item.children[i])
            if (item.acceptedButtons !== undefined && item.visible && item.enabled)
                out.push(item)
        }
        return out
    }

    // True when a view that can scroll sits between the item and the page.
    function inFlickable(item, page) {
        for (var p = item.parent; p && p !== page; p = p.parent)
            if (p.interactive === true && p.contentY !== undefined)
                return true
        return false
    }

    // A wheel, whose rows are tap targets of their own, counts as one control.
    function ownerOf(area, page) {
        for (var p = area.parent; p && p !== page; p = p.parent)
            if (p.snapMode === ListView.SnapToItem)
                return p
        return area
    }

    // Every control has a hit area of at least hitMin x hitBar, which follows
    // the shorter display side (see CalendarStyle). Controls outside a list
    // must also lie wholly on the display.
    function checkHitFloor(page, d, label) {
        var style = find(cal, "modeHost").style
        settle(page)
        var areas = tapAreas(page)
        var bad = []
        for (var i = 0; i < areas.length; i++) {
            var owner = ownerOf(areas[i], page)
            var w = owner.width
            var h = owner.height
            if (owner === areas[i] && !inFlickable(owner, page)) {
                var r = visibleRect(owner, d.w, d.h)
                w = r.w
                h = r.h
            }
            if (w < style.hitMin - 0.5 || h < style.hitBar - 0.5)
                bad.push(String(areas[i].objectName) + " " + Math.round(w) + "x" + Math.round(h))
        }
        verify(areas.length > 0, label + ": no controls")
        verify(bad.length === 0, label + ": under " + Math.round(style.hitMin) + "x" + Math.round(style.hitBar) + ": " + bad.join("; "))
    }

    // Hit areas must not overlap: a tap has to be unambiguous.
    function checkNoOverlap(page, d, label) {
        settle(page)
        var areas = tapAreas(page)
        var rects = []
        for (var i = 0; i < areas.length; i++) {
            var r = visibleRect(areas[i], d.w, d.h)
            if (r.w > 1 && r.h > 1)
                rects.push({ name: String(areas[i].parent.objectName) + "/" + String(areas[i].objectName)
                             + "@" + Math.round(r.x) + "," + Math.round(r.y) + " " + Math.round(r.w) + "x" + Math.round(r.h), r: r })
        }
        for (var a = 0; a < rects.length; a++) {
            for (var b = a + 1; b < rects.length; b++) {
                var p = rects[a].r
                var q = rects[b].r
                verify(!(p.x < q.x + q.w - 0.5 && q.x < p.x + p.w - 0.5 && p.y < q.y + q.h - 0.5 && q.y < p.y + p.h - 0.5),
                       label + ": " + rects[a].name + " overlaps " + rects[b].name)
            }
        }
    }

    function test_every_control_clears_the_hit_floor_and_none_overlap() {
        walkPages(function (page, d, label) {
            checkHitFloor(page, d, label)
            checkNoOverlap(page, d, label)
        })
    }

    // The floor is a share of the shorter side, not a fixed number of pixels.
    function test_the_hit_floor_follows_the_display_and_the_text_size() {
        var floors = []
        var all = sizes()
        for (var s = 0; s < all.length; s++) {
            setScale(all[s].text)
            make(all[s].w, all[s].h, all[s].round)
            var style = find(cal, "modeHost").style
            var side = Math.min(all[s].w, all[s].h)
            verify(style.hitMin >= Math.round(side * 0.24), "hitMin " + style.hitMin + " at " + side)
            verify(style.hitBar >= Math.round(side * 0.20), "hitBar " + style.hitBar + " at " + side)
            verify(style.hitMin >= 75 || side > 400, "a thumb-sized floor on a 320 px panel")
            floors.push(Math.round(style.hitMin) + "x" + Math.round(style.hitBar))
            cleanup()
        }
        console.log("hit floors (454 round std/xl, 320x360 std/xl): " + floors.join(" "))
        verify(floors[0] !== floors[2])
    }

    // A counter on a signal; the SignalSpy element cannot be created at run
    // time without "Invalid write to global property" warnings.
    function createSpy(target, signalName) {
        var spy = Qt.createQmlObject("import QtQuick 2.12; QtObject { property int count: 0; property var release }", tc)
        var bump = function () { spy.count++ }
        target[signalName].connect(bump)
        spy.release = function () {
            try { target[signalName].disconnect(bump) } catch (e) { }
        }
        return spy
    }

    function dropSpy(spy) {
        spy.release()
        spy.destroy()
    }

    function alive(item) {
        try {
            return item !== null && item !== undefined && item instanceof Item
        } catch (e) {
            return false
        }
    }

    // Press in the middle, wobble by (dx, dy) in two steps, release.
    // Returns how many clicks the area reported.
    function wobbleTap(area, dx, dy) {
        settle(area)
        reveal(area)
        var spy = createSpy(area, "clicked")
        var cx = area.width / 2
        var cy = area.height / 2
        mousePress(area, cx, cy, Qt.LeftButton)
        mouseMove(area, cx + dx / 2, cy + dy / 2, 10, Qt.LeftButton)
        mouseMove(area, cx + dx, cy + dy, 10, Qt.LeftButton)
        mouseRelease(area, cx + dx, cy + dy, Qt.LeftButton)
        var n = spy.count
        dropSpy(spy)
        return n
    }

    // Wobbles a tap on every control of a page; the page the click opens is
    // closed again. Save and Cancel (which leave the page) go last.
    function wobbleAll(page, dx, dy, label) {
        var base = depth()
        var areas = tapAreas(page).filter(function (a) {
            return a.objectName !== "timelineTouch" && ownerOf(a, page) === a
        })
        areas.sort(function (a, b) {
            var la = a.objectName === "leftButton" || a.objectName === "rightButton" ? 1 : 0
            var lb = b.objectName === "leftButton" || b.objectName === "rightButton" ? 1 : 0
            return la - lb
        })
        verify(areas.length >= 2, label + ": " + areas.length + " controls")
        var misses = []
        var tapped = 0
        var gone = []
        for (var i = 0; i < areas.length; i++) {
            var area = areas[i]
            if (depth() < base)
                break
            if (!alive(area)) {
                gone.push(i)
                continue
            }
            var name = String(area.objectName) + "#" + i
            // A scrolling view takes the press at Qt's 10 px start-drag
            // distance, so a tap inside one can wobble 8 px at most.
            var n = inFlickable(area, page) ? wobbleTap(area, Math.max(-8, Math.min(8, dx)), Math.max(-8, Math.min(8, dy)))
                                            : wobbleTap(area, dx, dy)
            tapped++
            if (n !== 1)
                misses.push(name + " clicked " + n + "x")
            for (var guard = 0; guard < 4 && depth() > base; guard++) {
                top().pop()
                wait(30)
            }
            // The title box opens the keyboard over the form, not a page
            if (page.typing === true)
                page.typing = false
        }
        verify(misses.length === 0, label + " (" + dx + "," + dy + "): " + misses.join("; "))
        verify(tapped >= 2, label + ": only " + tapped + " of " + areas.length + " controls tapped, gone " + gone.join(","))
    }

    // A thumb moves 10-15 px during a tap. Outside a scroller the control keeps
    // the press and takes 13 px and more; inside a list or a scrolling form Qt
    // gives the press to the scroller after 10 px, so there the test moves 8.
    // Before the controls were rebuilt a tap on a small target or in a list
    // was cancelled by a few pixels, so a control took many tries.
    function test_a_wobbling_tap_still_clicks_every_control() {
        var sets = [{ w: 320, h: 360, round: false }, { w: 454, h: 454, round: true }]
        for (var s = 0; s < sets.length; s++) {
            var d = sets[s]
            var label = d.w + "x" + d.h
            Calendar.reset()
            for (var i = 0; i < 6; i++)
                addEvent("e" + i, "Event " + i, i % 3, 8 + i, 45)
            addEvent("h", "Holiday", 0, 0, 1440, { allDay: true })
            make(d.w, d.h, d.round)
            var host = find(cal, "modeHost")
            var modes = ["upnext", "list", "day"]
            for (var m = 0; m < modes.length; m++) {
                modeValue().value = modes[m]
                tryCompare(host, "mode", modes[m])
                wait(30)
                wobbleAll(host, 0, 13, label + " " + modes[m])
                wobbleAll(host, 12, -9, label + " " + modes[m])
            }
            modeValue().value = "list"
            tryCompare(host, "mode", "list")
            wait(30)
            openFirstEvent()
            wobbleAll(top(), 0, 14, label + " detail")
            wobbleAll(top(), 10, 10, label + " detail")
            click(find(top(), "rightButton"))
            var form = top()
            if (find(form, "titleField") === null) {
                pickChoice(0)
                form = top()
            }
            wobbleAll(form, 0, 14, label + " form")
            cleanup()
        }
    }

    // The same slop must not stop a real drag: a list still scrolls when the
    // finger starts on a row, and the row does not click.
    function test_dragging_from_a_row_still_scrolls_the_list() {
        for (var i = 0; i < 30; i++)
            addEvent("e" + i, "Event " + i, Math.floor(i / 3), 8 + (i % 3) * 3, 45)
        make(320, 360, false)
        var host = find(cal, "modeHost")
        modeValue().value = "list"
        tryCompare(host, "mode", "list")
        var list = find(host, "eventList")
        tryVerify(function () { return eventRows(list).length > 3 })
        var row = eventRows(list)[1]
        var spy = createSpy(row.item, "clicked")
        settle(row.item)
        var before = list.contentY
        // The finger is positioned in the list's frame: the row moves while
        // the list scrolls under it.
        var p = row.item.mapToItem(list, row.item.width / 2, row.item.height / 2)
        mousePress(list, p.x, p.y, Qt.LeftButton)
        for (var k = 1; k <= 8; k++)
            mouseMove(list, p.x, p.y - k * 14, 10, Qt.LeftButton)
        mouseRelease(list, p.x, p.y - 8 * 14, Qt.LeftButton)
        verify(list.contentY > before + 20, "list scrolled " + (list.contentY - before))
        compare(spy.count, 0)
        compare(depth(), 0)
        dropSpy(spy)
    }

    // Day: the timeline takes a sloppy tap on an empty hour as "add here"
    // and a sideways swipe as a day change.
    function test_the_day_timeline_survives_a_wobbling_tap_and_swipes_days() {
        addEvent("o", "Other day", 3, 10, 30)
        make(320, 360, false)
        var host = find(cal, "modeHost")
        modeValue().value = "day"
        tryCompare(host, "mode", "day")
        tryVerify(function () { return find(host, "timelineTouch") !== null })
        var touch = find(host, "timelineTouch")
        settle(touch)
        var day = find(host, "modeCaption").text
        var flick = find(host, "timelineFlick")
        var y = flick.contentY + flick.height / 2
        var x = touch.width / 2
        mousePress(touch, x, y, Qt.LeftButton)
        mouseMove(touch, x + 3, y + 4, 10, Qt.LeftButton)
        mouseMove(touch, x + 6, y + 8, 10, Qt.LeftButton)
        mouseRelease(touch, x + 6, y + 8, Qt.LeftButton)
        compare(depth(), 1, "a wobbling tap on an empty hour opens the form")
        top().pop()
        wait(50)
        var from = touch.width * 0.8
        mousePress(touch, from, y, Qt.LeftButton)
        for (var k = 1; k <= 6; k++)
            mouseMove(touch, from - k * touch.width * 0.1, y + k, 10, Qt.LeftButton)
        mouseRelease(touch, from - 6 * touch.width * 0.1, y + 6, Qt.LeftButton)
        verify(find(host, "modeCaption").text !== day, "a left swipe moved to the next day")
    }

    // ---- navigation under rapid input -----------------------------------------

    // These run on the animated stand-in LayerStack, which slides pages for
    // 200 ms like the real one and, like it, does not stop that slide when a
    // page is popped. The page signals are emitted directly where a test must
    // act inside the slide without letting the event loop run.

    function startAnimated(w, h, round) {
        make(w, h, round)
        layers().animated = true
        wait(0)
        return find(cal, "modeHost")
    }

    function topPage() { return depth() > 0 ? top() : layers().firstPageItem }
    function pageX(page) { return page.mapToItem(layers(), 0, 0).x }
    function atRest() { return !layers().sliding && Math.abs(pageX(topPage())) < 0.000001 }

    // The black screen: the view parked on nothing. Whatever the taps did, a
    // page is on show, it is not empty, and once nothing slides the view sits
    // on the top page.
    function checkNotBlack(what) {
        var page = topPage()
        verify(alive(page) && page.visible, what + ": a page is on show")
        verify(countItems(page) > 3, what + ": the page is not empty")
        if (!layers().sliding)
            compare(layers().contentX, depth() * layers().width, what + ": at rest on the top page")
    }

    function test_a_cancel_that_lands_while_the_push_slides_is_dropped_and_the_view_is_not_stranded() {
        var host = startAnimated(320, 360, false)
        click(find(host, "addButton"))
        compare(depth(), 1)
        var form = top()
        verify(layers().sliding, "the push is still sliding")
        form.cancelled()
        compare(depth(), 1, "a pop inside the slide is dropped")
        tryVerify(atRest)
        compare(pageX(form), 0)
        form.cancelled()
        compare(depth(), 0)
        // Without the guard the slide runs on to the old target: black.
        wait(400)
        compare(pageX(layers().firstPageItem), 0)
        checkNotBlack("after the cancel")
    }

    // The slide is so flat at its end that the page sits within the geometric
    // tolerance of x = 0 for the last millisecond before the animation
    // finishes. A pop that lands there still has the animation drive the view
    // on to the old target, so it must be refused as well.
    function test_a_cancel_in_the_flat_end_of_the_slide_is_dropped() {
        var host = startAnimated(320, 360, false)
        click(find(host, "addButton"))
        compare(depth(), 1)
        var form = top()
        verify(layers().sliding, "the push is still sliding")
        layers().contentX = layers().width - 0.0000003
        verify(Math.abs(pageX(form)) < 0.000001, "the page is within the geometric tolerance")
        verify(layers().sliding, "and the animation has not finished")
        form.cancelled()
        compare(depth(), 1, "the pop is refused although the geometry looks settled")
        tryVerify(atRest)
        compare(layers().contentX, layers().width)
        form.cancelled()
        compare(depth(), 0)
        wait(300)
        compare(pageX(layers().firstPageItem), 0)
        checkNotBlack("after the late cancel")
    }

    function test_a_double_tap_or_a_double_request_pushes_one_page() {
        var host = startAnimated(320, 360, false)
        var button = find(host, "addButton")
        settle(button)
        mouseClick(button, button.width / 2, button.height / 2)
        mouseClick(button, button.width / 2, button.height / 2)
        compare(depth(), 1, "two taps on Add open one form")
        tryVerify(atRest)
        var form = top()
        form.pickDate()
        form.pickStart()
        form.pickDate()
        compare(depth(), 2, "one picker however often it is asked for")
        tryVerify(atRest)
        top().cancelled()
        compare(depth(), 1)
        verify(top() === form)
        form.pickDuration()
        form.pickRepeat()
        compare(depth(), 2, "one choice however often it is asked for")
        tryVerify(atRest)
        checkNotBlack("two taps")
    }

    function test_a_double_save_writes_one_event() {
        var host = startAnimated(320, 360, false)
        click(find(host, "addButton"))
        tryVerify(atRest)
        var form = top()
        form.change({ title: "Lunch" })
        form.trySave()
        form.trySave()
        compare(opsNamed("save").length, 1, "the second Save is ignored")
        compare(opsNamed("createNewEvent").length, 1)
        compare(depth(), 0)
        wait(300)
        checkNotBlack("after the save")
    }

    function test_a_double_confirm_deletes_once() {
        addEvent("a", "Dentist", 0, 23, 30)
        var host = startAnimated(320, 360, false)
        modeValue().value = "list"
        tryCompare(host, "mode", "list")
        openFirstEvent()
        tryVerify(atRest)
        top().deleteClicked()
        compare(depth(), 2)
        tryVerify(atRest)
        var confirm = top()
        confirm.confirmed()
        confirm.confirmed()
        compare(opsNamed("removeAll").length, 1, "the second confirm is ignored")
        compare(depth(), 0)
        wait(300)
        checkNotBlack("after the delete")
    }

    function test_the_mode_can_change_under_an_open_page() {
        var host = startAnimated(320, 360, false)
        click(find(host, "addButton"))
        tryVerify(atRest)
        var form = top()
        modeValue().value = "day"
        tryCompare(host, "mode", "day")
        compare(depth(), 1)
        verify(top() === form, "the form stays")
        compare(pageX(form), 0)
        checkNotBlack("mode changed under the form")
        form.cancelled()
        compare(depth(), 0)
        wait(300)
        modeValue().value = "list"
        tryCompare(host, "mode", "list")
        checkNotBlack("back on the root")
        // The same under the mode chooser.
        click(find(host, "modeButton"))
        tryVerify(atRest)
        modeValue().value = "upnext"
        tryCompare(host, "mode", "upnext")
        compare(depth(), 1)
        checkNotBlack("mode changed under the chooser")
    }

    function test_an_open_request_inside_a_slide_is_dropped_and_works_at_rest() {
        addEvent("a", "Dentist", 2, 10, 30)
        var host = startAnimated(320, 360, false)
        click(find(host, "addButton"))
        verify(layers().sliding)
        request(JSON.stringify({ date: dayKeyOf(2), uid: "a", ts: Date.now() }))
        compare(find(cal, "openRequest").value, "", "the one-shot key is cleared either way")
        compare(depth(), 1, "dropped, not applied half way through the slide")
        tryVerify(atRest)
        request(JSON.stringify({ date: dayKeyOf(2), uid: "a", ts: Date.now() }))
        tryVerify(function () { return depth() === 1 && find(top(), "detailTitle") !== null })
        compare(find(top(), "detailTitle").text, "Dentist")
        tryVerify(atRest)
        // The root is never popped: a request on the root only reopens it.
        request(JSON.stringify({ date: dayKeyOf(2), ts: Date.now() }))
        compare(depth(), 0)
        wait(300)
        compare(pageX(layers().firstPageItem), 0)
        checkNotBlack("after the requests")
    }

    // The back swipe is LayerStack's own: it ends in pop() without anything
    // stopping a push slide that is still running, which then carries the view
    // on to its old target. The app has to stop that slide itself.
    function test_a_back_swipe_that_ends_inside_the_push_slide_leaves_the_view_on_the_root() {
        var host = startAnimated(320, 360, false)
        click(find(host, "addButton"))
        compare(depth(), 1)
        verify(layers().sliding, "the push is still sliding")
        layers().swipeBack()
        compare(depth(), 0)
        verify(!layers().sliding, "the slide was stopped with the pop")
        verify(!cal.sliding, "and the app does not think it still runs")
        wait(400)
        compare(layers().contentX, 0, "the view did not run on to the old target")
        compare(pageX(layers().firstPageItem), 0)
        checkNotBlack("after the swipe")
        verify(cal.idle(), "the root takes taps again")
        click(find(host, "addButton"))
        compare(depth(), 1, "and Add still opens the form")
        tryVerify(atRest)
    }

    function test_a_back_swipe_inside_the_slide_of_a_deeper_page_stays_on_the_page_below() {
        var host = startAnimated(320, 360, false)
        click(find(host, "addButton"))
        tryVerify(atRest)
        var form = top()
        form.pickDate()
        compare(depth(), 2)
        verify(layers().sliding)
        layers().swipeBack()
        compare(depth(), 1)
        wait(400)
        verify(top() === form)
        compare(layers().contentX, layers().width, "parked on the form")
        compare(pageX(form), 0)
        checkNotBlack("after the swipe off the picker")
        verify(cal.idle())
        form.pickDate()
        compare(depth(), 2, "the picker opens again")
        tryVerify(atRest)
    }

    // A swipe that begins inside a slide and is cancelled: the state revert
    // leaves contentX where it was when the swipe began, and the cancel
    // animation then tells the window, which must put the view back.
    function test_a_cancelled_swipe_that_began_inside_the_slide_does_not_strand_the_view() {
        var host = startAnimated(320, 360, false)
        click(find(host, "addButton"))
        tryVerify(atRest)
        layers().cancelSwipe(layers().width * 0.4)
        compare(layers().contentX, layers().width, "back on the form")
        compare(pageX(top()), 0)
        checkNotBlack("after the cancelled swipe")
        verify(cal.idle())
    }

    // The end of a normal slide, and of a pop with nothing sliding, leave the
    // view where they put it; the repair only acts on a stranded one.
    function test_the_repair_leaves_a_normal_slide_and_a_pop_alone() {
        var host = startAnimated(320, 360, false)
        click(find(host, "addButton"))
        tryVerify(atRest)
        compare(layers().contentX, layers().width)
        layers().swipeBack()
        compare(depth(), 0)
        compare(layers().contentX, 0)
        compare(pageX(layers().firstPageItem), 0)
        verify(cal.idle())
    }


    function lcg(seed) {
        var state = seed
        return function (n) {
            state = (state * 48271) % 2147483647
            return Math.floor(state / 2147483647 * n)
        }
    }

    // Taps anywhere, as fast as a thumb can: on a control of the page on
    // top, at a random spot, or again on the spot just hit.
    function stress(w, h, round, seed, steps) {
        addEvent("a", "Dentist appointment", 0, 23, 30, { location: "Far away 12" })
        addEvent("b", "Lunch", 1, 12, 60)
        addEvent("h", "Holiday", 0, 0, 1440, { allDay: true })
        addEvent("r", "Standup", 0, 9, 15, { recur: CalendarEvent.RecurDaily, baseStart: at(-3, 9, 0) })
        var host = startAnimated(w, h, round)
        modeValue().value = "upnext"
        tryCompare(host, "mode", "upnext")
        wait(100)
        var baseline = countItems(cal)
        var biggest = baseline
        var deepest = 0
        var modes = {}
        var next = lcg(seed)
        var waits = [0, 0, 5, 20, 100, 250]
        var lastX = -1
        var lastY = -1
        var onScreen = function (a) {
            var r = visibleRect(a, w, h)
            return r.w >= 4 && r.h >= 4
        }
        for (var i = 0; i < steps; i++) {
            var x = 0
            var y = 0
            var roll = next(100)
            var areas = roll < 40 ? [] : tapAreas(topPage()).filter(onScreen)
            if (roll < 15 && lastX >= 0) {
                x = lastX
                y = lastY
            } else if (areas.length === 0) {
                x = next(w)
                y = next(h)
            } else {
                var r = visibleRect(areas[next(areas.length)], w, h)
                x = r.x + r.w / 2
                y = r.y + r.h / 2
            }
            mouseClick(tc, x, y)
            lastX = x
            lastY = y
            wait(waits[next(waits.length)])
            var what = w + "x" + h + " seed " + seed + " step " + i
            verify(depth() >= 0 && depth() <= 4, what + ": stack depth " + depth())
            checkNotBlack(what)
            compare(Calendar.agendas, 1, what)
            biggest = Math.max(biggest, countItems(cal))
            deepest = Math.max(deepest, depth())
            modes[host.mode] = true
        }
        console.log("stress " + w + "x" + h + " seed " + seed + ": " + steps + " taps, deepest stack " + deepest
                    + ", modes " + Object.keys(modes).join("/") + ", items " + baseline + " -> max " + biggest)
        verify(deepest >= 2, "the taps reached pages of their own")
        verify(biggest < baseline * 8, "bounded item count: " + biggest + " from " + baseline)
        // Unwind to the root: every page and picker is gone again.
        tryVerify(atRest, 3000)
        while (depth() > 0) {
            var page = top()
            layers().pop(page)
            wait(20)
        }
        modeValue().value = "upnext"
        tryCompare(host, "mode", "upnext")
        tryVerify(atRest, 3000)
        checkNotBlack("unwound")
        expectItems(baseline, "no pages left behind")
        compare(Calendar.agendas, 1)
    }

    function test_random_taps_on_the_320x360_display_never_leave_the_view_black() {
        stress(320, 360, false, 7, 150)
    }

    function test_random_taps_on_the_round_display_never_leave_the_view_black() {
        stress(454, 454, true, 11, 110)
    }
}
