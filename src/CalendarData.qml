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
import org.nemomobile.calendar 1.0
import "CalendarLogic.js" as Logic

// The one data layer of the Calendar: a single AgendaModel over the date
// range the active view asked for, flattened into plain entries. It reads the
// existing mkcal store through the Nemo calendar plugin and never opens a
// second database. Nothing here polls: the model signals `updated` after each
// refresh and after every change in the store.
Item {
    id: store

    visible: false
    width: 0
    height: 0

    readonly property var enums: ({
        RecurOnce: CalendarEvent.RecurOnce,
        RecurDaily: CalendarEvent.RecurDaily,
        RecurWeekly: CalendarEvent.RecurWeekly,
        RecurBiweekly: CalendarEvent.RecurBiweekly,
        RecurMonthly: CalendarEvent.RecurMonthly,
        RecurYearly: CalendarEvent.RecurYearly
    })

    // Plain snapshots of the occurrences in the loaded range (never the
    // model's own objects, which it deletes on refresh).
    property var entries: []
    // More occurrences were in range than the Logic.MAX_ENTRIES kept.
    property bool truncated: false
    property bool loaded: false
    property alias agendaModel: agenda
    property var now: new Date()

    // The range the active view wants, plus one pinned day for a deep link.
    property var viewStart: null
    property var viewEnd: null
    property var pinDay: null
    property string pendingUid: ""
    property string appliedKey: ""

    // A deep link resolved: the entry, or null when it is gone.
    signal opened(var entry)
    // The entries were rebuilt (for a request, or because the store changed).
    // Emitted after `entries` and `loaded` are final, from the store's own
    // update and never from a binding, so a view may change its range here.
    signal answered()

    function request(start, end) {
        viewStart = Logic.startOfDay(start)
        viewEnd = Logic.startOfDay(end)
        apply()
    }

    function pin(day, uid) {
        pinDay = Logic.startOfDay(day)
        pendingUid = uid
        apply()
    }

    function unpin() {
        if (pinDay === null)
            return
        pinDay = null
        pendingUid = ""
    }

    function apply() {
        var s = viewStart
        var e = viewEnd
        if (pinDay !== null) {
            if (s === null || pinDay < s)
                s = pinDay
            if (e === null || pinDay > e)
                e = pinDay
        }
        if (s === null)
            return
        if (e === null)
            e = s
        var key = Logic.dayKey(s) + "/" + Logic.dayKey(e)
        if (key === appliedKey) {
            rebuild()
            return
        }
        appliedKey = key
        loaded = false
        agenda.startDate = s
        agenda.endDate = e
    }

    function rebuild() {
        var out = []
        var total = agenda.count
        var count = Math.min(total, Logic.MAX_ENTRIES)
        for (var i = 0; i < count; ++i) {
            var event = agenda.get(i, AgendaModel.EventObjectRole)
            var occurrence = agenda.get(i, AgendaModel.OccurrenceObjectRole)
            if (!event || !occurrence)
                continue
            var entry = Logic.normalizeEntry({
                uid: event.uniqueId,
                recurrenceId: event.recurrenceId,
                title: event.displayLabel,
                location: event.location,
                allDay: event.allDay,
                start: occurrence.startTime,
                end: occurrence.endTime,
                recur: event.recur,
                hasRecurEnd: event.hasRecurEndDate,
                recurEnd: event.recurEndDate,
                baseStart: event.startTime,
                readOnly: event.readOnly
            })
            entry.modelIndex = i
            out.push(entry)
        }
        now = new Date()
        truncated = total > count
        entries = out
        loaded = true
        if (pendingUid !== "" && pinDay !== null) {
            var day = []
            for (var j = 0; j < out.length; ++j)
                if (Logic.entryOnDay(out[j], pinDay))
                    day.push(out[j])
            var found = Logic.findEntry(day, pendingUid, undefined, undefined)
            pendingUid = ""
            opened(found)
        }
        answered()
    }

    // The live plugin objects for a snapshot. The model owns and replaces
    // them on every refresh, so they are looked up again at write time.
    function locate(uid, recurrenceId, startMs) {
        var count = Math.min(agenda.count, Logic.MAX_ENTRIES)
        for (var i = 0; i < count; ++i) {
            var event = agenda.get(i, AgendaModel.EventObjectRole)
            var occurrence = agenda.get(i, AgendaModel.OccurrenceObjectRole)
            if (event && occurrence && event.uniqueId === uid
                    && event.recurrenceId === recurrenceId
                    && occurrence.startTime.getTime() === startMs)
                return { event: event, occurrence: occurrence }
        }
        return null
    }

    // Writes the form through the plugin. Returns false when the event could
    // not be found again, in which case nothing is written.
    function saveForm(form) {
        var write = Logic.buildWrite(form, enums)
        var modification
        if (form.mode === "new") {
            modification = Calendar.createNewEvent()
            modification.calendarUid = Calendar.defaultNotebook
        } else {
            var hit = locate(form.uid, form.recurrenceId, form.origStartMs)
            if (!hit)
                return false
            if (form.scope === "this" && form.recurrenceId === "")
                modification = Calendar.createModification(hit.event, hit.occurrence)
            else
                modification = Calendar.createModification(hit.event)
        }
        if (!modification)
            return false
        modification.displayLabel = write.displayLabel
        modification.allDay = write.allDay
        modification.setStartTime(write.start, Qt.LocalTime)
        modification.setEndTime(write.end, Qt.LocalTime)
        if (write.recur !== undefined) {
            modification.recur = write.recur
            if (write.recurEnd === null)
                modification.unsetRecurEndDate()
            else if (write.recurEnd)
                modification.setRecurEndDate(write.recurEnd)
        }
        modification.save()
        return true
    }

    // scope "this" removes one occurrence (an exception date on a series),
    // anything else removes the event with all of its occurrences.
    function removeEntry(entry, scope) {
        if (scope === "this")
            Calendar.remove(entry.uid, entry.recurrenceId, entry.start)
        else
            Calendar.removeAll(entry.uid)
    }

    AgendaModel {
        id: agenda

        onUpdated: store.rebuild()
    }
}
