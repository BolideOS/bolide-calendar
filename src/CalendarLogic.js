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

.pragma library

// Pure calendar logic: dates, view modes, grouping, the event form and its
// mapping onto the Nemo calendar plugin. No QML types are used here so the
// whole file runs under node (tests/loader.js). All date arithmetic is on
// wall-clock fields, never on fixed 24 h millisecond steps, so DST changes
// do not shift an event.

var MODES = ["upnext", "list", "day"]
var DEFAULT_MODE = "upnext"
var WEEK_STARTS = ["monday", "sunday"]
var DEFAULT_WEEK_START = "monday"

var UP_NEXT_DAYS = 7
var UP_NEXT_CAP = 50
var LIST_DAYS_BACK = 14
var LIST_YEARS_AHEAD = 2
// Fewer rows than this means a sparse calendar: take the whole range at once.
var LIST_SPARSE_ROWS = 12
// Rows kept loaded in List mode. Past this the side of the window the user
// has scrolled away from is released.
var LIST_WINDOW_ROWS = 240
// Days kept beyond the top of the list when the far end is released.
var LIST_KEEP_DAYS = 45

// Hard bounds on what one view holds, whatever the store contains.
var MAX_ENTRIES = 600
var DAY_BLOCK_CAP = 96

var DEFAULT_DURATION = 30
var DURATIONS = [15, 30, 45, 60, 90, 120, 180]

// Form option -> Nemo CalendarEvent.Recur enumerator name. Only these six are
// ever written; anything else already stored is shown as "custom".
var REPEAT_OPTIONS = ["none", "daily", "weekly", "biweekly", "monthly", "yearly"]
var RECUR_NAMES = {
    none: "RecurOnce",
    daily: "RecurDaily",
    weekly: "RecurWeekly",
    biweekly: "RecurBiweekly",
    monthly: "RecurMonthly",
    yearly: "RecurYearly"
}

// A deep-link request older than this is stale (the launch never happened).
var OPEN_REQUEST_MAX_AGE_MS = 120000

// ---------------------------------------------------------------- settings

function normalizeMode(value) {
    var mode = String(value === undefined || value === null ? "" : value)
        .trim().toLowerCase()
    return MODES.indexOf(mode) >= 0 ? mode : DEFAULT_MODE
}

function normalizeWeekStart(value) {
    var week = String(value === undefined || value === null ? "" : value)
        .trim().toLowerCase()
    return WEEK_STARTS.indexOf(week) >= 0 ? week : DEFAULT_WEEK_START
}

// ------------------------------------------------------------------- dates

function pad2(n) {
    return n < 10 ? "0" + n : String(n)
}

function startOfDay(d) {
    return new Date(d.getFullYear(), d.getMonth(), d.getDate())
}

function addDays(d, n) {
    return new Date(d.getFullYear(), d.getMonth(), d.getDate() + n,
                    d.getHours(), d.getMinutes(), d.getSeconds(), d.getMilliseconds())
}

function dayNumber(d) {
    return Math.round(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) / 86400000)
}

function daysBetween(a, b) {
    return dayNumber(b) - dayNumber(a)
}

function sameDay(a, b) {
    return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth()
        && a.getDate() === b.getDate()
}

function dayKey(d) {
    return d.getFullYear() + "-" + pad2(d.getMonth() + 1) + "-" + pad2(d.getDate())
}

function parseDayKey(text) {
    var m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(text))
    if (!m)
        return null
    var y = Number(m[1]), mo = Number(m[2]) - 1, da = Number(m[3])
    var d = new Date(y, mo, da)
    return d.getFullYear() === y && d.getMonth() === mo && d.getDate() === da ? d : null
}

function daysInMonth(year, month) {
    return new Date(year, month + 1, 0).getDate()
}

function startOfMonth(d) {
    return new Date(d.getFullYear(), d.getMonth(), 1)
}

function endOfMonth(d) {
    return new Date(d.getFullYear(), d.getMonth() + 1, 0)
}

// First day of the week containing d. weekStart is "monday" or "sunday".
function weekStartOf(d, weekStart) {
    var first = normalizeWeekStart(weekStart) === "sunday" ? 0 : 1
    var back = (d.getDay() - first + 7) % 7
    return addDays(startOfDay(d), -back)
}

function weekDays(d, weekStart) {
    var first = weekStartOf(d, weekStart)
    var out = []
    for (var i = 0; i < 7; i++)
        out.push(addDays(first, i))
    return out
}

// Minutes since the start of the wall-clock day.
function minutesOfDay(d) {
    return d.getHours() * 60 + d.getMinutes()
}

function formatTime(d, use12h) {
    var h = d.getHours(), m = d.getMinutes()
    if (!use12h)
        return pad2(h) + ":" + pad2(m)
    var h12 = h % 12 === 0 ? 12 : h % 12
    return h12 + ":" + pad2(m) + " " + (h < 12 ? "AM" : "PM")
}

var DEFAULT_LABELS = {
    today: "Today",
    tomorrow: "Tomorrow",
    allDay: "All day",
    until: "Until",
    never: "Never",
    repeat: {
        none: "None",
        daily: "Daily",
        weekly: "Weekly",
        biweekly: "Every 2 weeks",
        monthly: "Monthly",
        yearly: "Yearly",
        custom: "Custom"
    },
    weekdaysShort: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"],
    monthsShort: ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
}

function label(labels, name) {
    return labels && labels[name] !== undefined ? labels[name] : DEFAULT_LABELS[name]
}

// "Wed 14 May"; the app injects a locale-aware formatDate through labels.
function formatDate(d, labels) {
    if (labels && labels.formatDate)
        return labels.formatDate(d)
    return label(labels, "weekdaysShort")[d.getDay()] + " " + d.getDate() + " "
        + label(labels, "monthsShort")[d.getMonth()]
}

// "Wed 14 May 2026"; the app may inject a locale-aware formatDateFull.
function fullDate(d, labels) {
    if (labels && labels.formatDateFull)
        return labels.formatDateFull(d)
    return formatDate(d, labels) + " " + d.getFullYear()
}

function dayHeader(d, today, labels) {
    var diff = daysBetween(today, d)
    if (diff === 0)
        return label(labels, "today")
    if (diff === 1)
        return label(labels, "tomorrow")
    return formatDate(d, labels)
}

// ------------------------------------------------------------------ events

// Builds the plain entry the views work with from raw event fields. All-day
// events end on an inclusive day; timed events end exclusively.
function normalizeEntry(raw) {
    var allDay = !!raw.allDay
    var start = new Date(raw.start.getTime())
    var end = raw.end ? new Date(raw.end.getTime()) : new Date(start.getTime())
    if (allDay) {
        start = startOfDay(start)
        end = startOfDay(end)
        if (end < start)
            end = new Date(start.getTime())
    } else if (end < start) {
        end = new Date(start.getTime())
    }
    return {
        uid: raw.uid ? String(raw.uid) : "",
        recurrenceId: raw.recurrenceId ? String(raw.recurrenceId) : "",
        title: raw.title ? String(raw.title) : "",
        location: raw.location ? String(raw.location) : "",
        allDay: allDay,
        start: start,
        end: end,
        recur: raw.recur === undefined ? 0 : raw.recur,
        hasRecurEnd: !!raw.hasRecurEnd,
        recurEnd: raw.hasRecurEnd && raw.recurEnd ? startOfDay(raw.recurEnd) : null,
        baseStart: raw.baseStart ? new Date(raw.baseStart.getTime()) : new Date(start.getTime()),
        readOnly: !!raw.readOnly
    }
}

function entryFirstDay(e) {
    return startOfDay(e.start)
}

function entryLastDay(e) {
    if (e.allDay)
        return startOfDay(e.end)
    if (e.end > e.start)
        return startOfDay(new Date(e.end.getTime() - 1))
    return startOfDay(e.start)
}

function entryOnDay(e, day) {
    var n = dayNumber(day)
    return dayNumber(entryFirstDay(e)) <= n && n <= dayNumber(entryLastDay(e))
}

function isEnded(e, now) {
    if (e.allDay)
        return false
    return e.end > e.start ? e.end <= now : e.start < now
}

function isNow(e, now) {
    return !e.allDay && e.start <= now && now < e.end
}

function compareEntries(a, b) {
    if (a.allDay !== b.allDay)
        return a.allDay ? -1 : 1
    if (a.start.getTime() !== b.start.getTime())
        return a.start.getTime() - b.start.getTime()
    if (a.title !== b.title)
        return a.title < b.title ? -1 : 1
    return a.uid < b.uid ? -1 : (a.uid > b.uid ? 1 : 0)
}

// Row time text for entry e as shown on day: start time on the first day,
// "All day" for all-day and middle days, "Until hh:mm" on the last day.
function timeLabel(e, day, use12h, labels) {
    if (e.allDay)
        return label(labels, "allDay")
    var first = sameDay(e.start, day)
    var last = sameDay(entryLastDay(e), day)
    if (first)
        return formatTime(e.start, use12h)
    if (last)
        return label(labels, "until") + " " + formatTime(e.end, use12h)
    return label(labels, "allDay")
}

// Groups entries by day for [rangeStart, rangeEnd] (inclusive). Days without
// events are skipped. When opts.now is given, entries that already ended are
// dropped from today. opts: {now, today, labels, use12h, cap}.
function buildSections(entries, rangeStart, rangeEnd, opts) {
    var o = opts || {}
    var now = o.now || null
    var today = o.today || (now ? startOfDay(now) : startOfDay(new Date()))
    var first = dayNumber(rangeStart), last = dayNumber(rangeEnd)
    var buckets = {}
    var order = []
    var i, d
    for (i = 0; i < entries.length; i++) {
        var e = entries[i]
        var from = Math.max(first, dayNumber(entryFirstDay(e)))
        var to = Math.min(last, dayNumber(entryLastDay(e)), from + 366)
        for (var n = from; n <= to; n++) {
            d = new Date(Date.UTC(1970, 0, 1 + n))
            var day = new Date(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate())
            if (now && sameDay(day, now) && isEnded(e, now))
                continue
            var key = dayKey(day)
            if (!buckets[key]) {
                buckets[key] = { key: key, date: day, items: [] }
                order.push(key)
            }
            buckets[key].items.push(e)
        }
    }
    order.sort()
    var sections = []
    var count = 0
    var cap = o.cap > 0 ? o.cap : 0
    for (i = 0; i < order.length; i++) {
        var b = buckets[order[i]]
        b.items.sort(compareEntries)
        if (cap) {
            if (count >= cap)
                break
            if (count + b.items.length > cap)
                b.items = b.items.slice(0, cap - count)
        }
        count += b.items.length
        b.label = dayHeader(b.date, today, o.labels)
        b.isToday = sameDay(b.date, today)
        sections.push(b)
    }
    return sections
}

// Flat row model for a ListView: one "header" row per day followed by its
// "event" rows. Rows carry the marker "now" / "next" / "" for the accent.
function flattenSections(sections, opts) {
    var o = opts || {}
    var now = o.now || null
    var rows = []
    var marked = false
    for (var s = 0; s < sections.length; s++) {
        var sec = sections[s]
        rows.push({ kind: "header", key: "h" + sec.key, dayKey: sec.key, date: sec.date,
                    label: sec.label, isToday: sec.isToday })
        for (var i = 0; i < sec.items.length; i++) {
            var e = sec.items[i]
            var marker = ""
            if (now && !marked && !e.allDay) {
                marker = isNow(e, now) ? "now" : (e.start >= now ? "next" : "")
                marked = marker !== ""
            }
            rows.push({
                kind: "event",
                key: sec.key + "|" + e.uid + "|" + e.recurrenceId + "|" + e.start.getTime(),
                dayKey: sec.key,
                date: sec.date,
                entry: e,
                time: timeLabel(e, sec.date, !!o.use12h, o.labels),
                marker: marker
            })
        }
    }
    return rows
}

function upNextRange(now) {
    var today = startOfDay(now)
    return { start: today, end: addDays(today, UP_NEXT_DAYS) }
}

function upNextRows(entries, now, labels, use12h) {
    var range = upNextRange(now)
    var sections = buildSections(entries, range.start, range.end,
                                 { now: now, today: range.start, labels: labels, cap: UP_NEXT_CAP })
    return flattenSections(sections, { now: now, use12h: use12h, labels: labels })
}

// List mode window: from 14 days back; the forward end grows in month chunks
// up to two years ahead of today. A window is {begin, end}, both days.
function listBegin(today) {
    return addDays(startOfDay(today), -LIST_DAYS_BACK)
}

function listLimit(today) {
    var t = startOfDay(today)
    return new Date(t.getFullYear() + LIST_YEARS_AHEAD, t.getMonth(), t.getDate())
}

function listInitialEnd(today) {
    return endOfMonth(addDays(startOfDay(today), 30))
}

function listInitialWindow(today) {
    return { begin: listBegin(today), end: listInitialEnd(today) }
}

// Next chunk end after currentEnd, one calendar month at a time, capped.
function listNextEnd(currentEnd, today) {
    var limit = listLimit(today)
    var next = endOfMonth(new Date(currentEnd.getFullYear(), currentEnd.getMonth() + 1, 1))
    return next > limit ? limit : next
}

// The window after the list reached its end. rowCount is the number of rows
// now loaded and topDay the day at the top of the view (or null). A sparse
// calendar jumps to the limit; otherwise the end grows by a month and, once
// more than LIST_WINDOW_ROWS rows are loaded, everything above the top day is
// released.
function listGrowForward(win, today, rowCount, topDay) {
    var begin = win.begin
    if (rowCount > LIST_WINDOW_ROWS && topDay && startOfDay(topDay) > begin)
        begin = startOfDay(topDay)
    var end = rowCount < LIST_SPARSE_ROWS ? listLimit(today) : listNextEnd(win.end, today)
    return { begin: begin, end: end }
}

// The window after the user scrolled back to the top. Null when the window
// already starts at the earliest day the list ever shows. Past
// LIST_WINDOW_ROWS rows the far end is released down to LIST_KEEP_DAYS beyond
// the top day.
function listGrowBackward(win, today, rowCount, topDay) {
    var floor = listBegin(today)
    if (win.begin <= floor)
        return null
    var previous = startOfMonth(addDays(win.begin, -1))
    var end = win.end
    if (rowCount > LIST_WINDOW_ROWS && topDay) {
        var keep = endOfMonth(addDays(startOfDay(topDay), LIST_KEEP_DAYS))
        if (keep < end)
            end = keep
    }
    return { begin: previous < floor ? floor : previous, end: end }
}

function sameWindow(a, b) {
    return a.begin.getTime() === b.begin.getTime() && a.end.getTime() === b.end.getTime()
}

// Rows for the loaded window. loadedBegin defaults to the earliest day.
function listRows(entries, today, loadedEnd, labels, use12h, loadedBegin) {
    var begin = loadedBegin ? loadedBegin : listBegin(today)
    var sections = buildSections(entries, begin, loadedEnd,
                                 { today: startOfDay(today), labels: labels })
    return flattenSections(sections, { use12h: use12h, labels: labels })
}

// Index of the first row at or after the given day (the list's start
// position: today, or the next day that has events).
function rowIndexForDay(rows, day) {
    var key = dayKey(day)
    for (var i = 0; i < rows.length; i++)
        if (rows[i].kind === "header" && rows[i].dayKey >= key)
            return i
    return -1
}

// ---------------------------------------------------------------- day view

// Lays out the timed entries of one day. Overlapping events share columns, up
// to maxColumns; the rest of an overlap group collapses into a "+N" chip.
// Returns {allDay: [entries], blocks: [{entry, startMin, endMin, col, cols}],
// chips: [{startMin, count}]}.
function layoutDay(entries, day, opts) {
    var o = opts || {}
    var maxColumns = o.maxColumns > 0 ? o.maxColumns : 2
    var maxBlocks = o.maxBlocks > 0 ? o.maxBlocks : DAY_BLOCK_CAP
    var minMinutes = o.minMinutes > 0 ? o.minMinutes : 30
    var allDay = []
    var timed = []
    var i
    for (i = 0; i < entries.length; i++) {
        var e = entries[i]
        if (!entryOnDay(e, day))
            continue
        if (e.allDay) {
            allDay.push(e)
            continue
        }
        var startMin = sameDay(e.start, day) ? minutesOfDay(e.start) : 0
        var lastDay = entryLastDay(e)
        var endMin = sameDay(lastDay, day) && e.end > e.start ? minutesOfDay(e.end) : 1440
        if (sameDay(lastDay, day) && e.end > e.start && endMin === 0)
            endMin = 1440
        var visualEnd = Math.min(1440, Math.max(endMin, startMin + minMinutes))
        timed.push({ entry: e, startMin: startMin, endMin: Math.max(endMin, startMin),
                     visualEnd: visualEnd })
    }
    allDay.sort(compareEntries)
    timed.sort(function (a, b) {
        return a.startMin - b.startMin || a.visualEnd - b.visualEnd || compareEntries(a.entry, b.entry)
    })

    var blocks = []
    var chips = []
    var group = []
    var groupEnd = -1

    function flush() {
        if (group.length === 0)
            return
        var columnEnds = []
        var placed = []
        var overflow = []
        for (var g = 0; g < group.length; g++) {
            var item = group[g]
            var col = -1
            for (var c = 0; c < columnEnds.length; c++) {
                if (columnEnds[c] <= item.startMin) {
                    col = c
                    break
                }
            }
            if (col < 0)
                col = columnEnds.length
            if (col >= maxColumns) {
                overflow.push(item)
                continue
            }
            columnEnds[col] = item.visualEnd
            placed.push({ item: item, col: col })
        }
        var cols = Math.max(1, columnEnds.length)
        for (var p = 0; p < placed.length; p++)
            blocks.push({ entry: placed[p].item.entry, startMin: placed[p].item.startMin,
                          endMin: placed[p].item.endMin, visualEnd: placed[p].item.visualEnd,
                          col: placed[p].col, cols: cols })
        if (overflow.length > 0)
            chips.push({ startMin: overflow[0].startMin, count: overflow.length })
        group = []
        groupEnd = -1
    }

    for (i = 0; i < timed.length; i++) {
        if (group.length > 0 && timed[i].startMin >= groupEnd)
            flush()
        group.push(timed[i])
        groupEnd = Math.max(groupEnd, timed[i].visualEnd)
    }
    flush()
    if (blocks.length > maxBlocks)
        blocks.length = maxBlocks
    return { allDay: allDay, blocks: blocks, chips: chips }
}

// Minute the Day view should open at: now (minus a lead) today, otherwise the
// first timed event, otherwise 08:00.
function dayScrollMinute(layout, isToday, now) {
    var lead = 60
    var minute
    if (isToday)
        minute = minutesOfDay(now)
    else if (layout.blocks.length > 0)
        minute = layout.blocks[0].startMin
    else
        minute = 8 * 60 + lead
    return Math.max(0, minute - lead)
}

// Two lines for the detail page: the date (range) and the time (range).
function detailTime(e, use12h, labels) {
    var lastDay = entryLastDay(e)
    var multi = !sameDay(e.start, lastDay)
    if (e.allDay) {
        return {
            date: multi ? fullDate(e.start, labels) + " \u2013 " + fullDate(lastDay, labels)
                        : fullDate(e.start, labels),
            time: label(labels, "allDay")
        }
    }
    var from = formatTime(e.start, use12h)
    if (e.end <= e.start)
        return { date: fullDate(e.start, labels), time: from }
    if (multi) {
        return {
            date: fullDate(e.start, labels) + " " + from,
            time: "\u2013 " + formatDate(e.end, labels) + " " + formatTime(e.end, use12h)
        }
    }
    return { date: fullDate(e.start, labels), time: from + " \u2013 " + formatTime(e.end, use12h) }
}

function repeatLabel(option, labels) {
    var map = label(labels, "repeat")
    if (map && map[option] !== undefined)
        return map[option]
    return DEFAULT_LABELS.repeat[option]
}

// "Weekly until Wed 14 May 2027", or "" for a single event or an exception.
function repeatSummary(e, enums, labels) {
    if (e.recurrenceId !== "")
        return ""
    var option = optionForRecur(e.recur, enums)
    if (option === "none")
        return ""
    var text = repeatLabel(option, labels)
    if (e.hasRecurEnd && e.recurEnd)
        text += " \u00b7 " + label(labels, "until") + " " + fullDate(e.recurEnd, labels)
    return text
}

// ----------------------------------------------------------- form helpers

function durationOptions(extraMinutes) {
    var list = DURATIONS.slice()
    var extra = Math.round(Number(extraMinutes))
    if (extra > 0 && list.indexOf(extra) < 0) {
        list.push(extra)
        list.sort(function (a, b) { return a - b })
    }
    return list
}

function formatDuration(minutes, units) {
    var u = units || {}
    var unitMin = u.min || "min", unitH = u.h || "h", unitD = u.d || "d"
    var m = Math.max(0, Math.round(minutes))
    if (m < 60)
        return m + " " + unitMin
    if (m % 1440 === 0)
        return (m / 1440) + " " + unitD
    var h = Math.floor(m / 60), rest = m % 60
    if (rest === 0)
        return h + " " + unitH
    if (rest === 30 && h < 24)
        return h + ".5 " + unitH
    return h + " " + unitH + " " + rest + " " + unitMin
}

// Default start for a new event: the tapped hour, else the next full half
// hour after now (on the viewed day when it is today, otherwise 09:00).
function defaultStart(day, now, tappedHour) {
    var d = startOfDay(day)
    if (tappedHour !== undefined && tappedHour !== null && tappedHour >= 0 && tappedHour <= 23)
        return new Date(d.getFullYear(), d.getMonth(), d.getDate(), tappedHour, 0)
    if (sameDay(d, now)) {
        var mins = minutesOfDay(now)
        var next = (Math.floor(mins / 30) + 1) * 30
        return new Date(d.getFullYear(), d.getMonth(), d.getDate(), 0, next)
    }
    return new Date(d.getFullYear(), d.getMonth(), d.getDate(), 9, 0)
}

function newForm(opts) {
    var o = opts || {}
    var now = o.now || new Date()
    var start = defaultStart(o.day || now, now, o.hour)
    return {
        mode: "new",
        uid: "",
        recurrenceId: "",
        scope: "",
        title: "",
        date: startOfDay(start),
        allDay: false,
        hour: start.getHours(),
        minute: start.getMinutes(),
        duration: DEFAULT_DURATION,
        spanDays: 0,
        repeat: "none",
        until: null,
        origDate: null,
        origStartMs: null,
        baseStart: null,
        recurrenceKnown: true
    }
}

// Copy of form with the given fields replaced (forms are treated as values).
function updateForm(form, changes) {
    var out = {}
    var key
    for (key in form)
        out[key] = form[key]
    for (key in changes)
        out[key] = changes[key]
    return out
}

function optionForRecur(recur, enums) {
    for (var i = 0; i < REPEAT_OPTIONS.length; i++) {
        var key = REPEAT_OPTIONS[i]
        if (enums && enums[RECUR_NAMES[key]] === recur)
            return key
    }
    return "custom"
}

function recurValue(option, enums) {
    var name = RECUR_NAMES[option]
    return name && enums ? enums[name] : undefined
}

// scope: "all" edits the whole series (or a single event), "this" edits one
// occurrence of a repeating event as an exception.
function formFromEntry(entry, scope, enums) {
    var minutes = Math.round((entry.end.getTime() - entry.start.getTime()) / 60000)
    var isException = entry.recurrenceId !== ""
    var repeat = isException ? "none" : optionForRecur(entry.recur, enums)
    return {
        mode: "edit",
        uid: entry.uid,
        recurrenceId: entry.recurrenceId,
        scope: scope || "all",
        title: entry.title,
        date: startOfDay(entry.start),
        allDay: entry.allDay,
        hour: entry.allDay ? 9 : entry.start.getHours(),
        minute: entry.allDay ? 0 : entry.start.getMinutes(),
        duration: entry.allDay || minutes <= 0 ? DEFAULT_DURATION : minutes,
        spanDays: entry.allDay ? daysBetween(entry.start, entry.end) : 0,
        repeat: repeat,
        until: entry.hasRecurEnd ? entry.recurEnd : null,
        origDate: startOfDay(entry.start),
        origStartMs: entry.start.getTime(),
        baseStart: entry.baseStart,
        recurrenceKnown: repeat !== "custom"
    }
}

// Which rows the form shows. Hidden, never disabled.
function formRows(form) {
    var recurring = form.repeat !== "none"
    var single = form.mode === "edit" && form.scope === "this"
    return {
        title: true,
        date: true,
        allDay: true,
        start: !form.allDay,
        duration: !form.allDay,
        repeat: !single,
        until: !single && recurring && form.repeat !== "custom"
    }
}

// Returns "" when valid, else a short error code for the UI.
function validateForm(form) {
    if (String(form.title).trim() === "")
        return "title"
    var rows = formRows(form)
    if (rows.until && form.until && daysBetween(form.date, form.until) < 0)
        return "until"
    return ""
}

// Turns the form into the values to write through CalendarEventModification.
// recur === undefined means "leave the stored recurrence alone". The base
// start of a series is moved by the same number of days as the occurrence the
// user edited, so editing "All events" from a later occurrence keeps the
// series anchored. Nothing here ever carries a location or description.
function buildWrite(form, enums) {
    var rows = formRows(form)
    var day = form.date
    // Editing the whole series: move the stored base start by the same number
    // of days as the occurrence the user was looking at. For a single event
    // the base start is the event start, so this is just the chosen date.
    if (form.mode === "edit" && form.scope === "all" && form.baseStart && form.origDate)
        day = addDays(startOfDay(form.baseStart), daysBetween(form.origDate, form.date))
    var start = new Date(day.getFullYear(), day.getMonth(), day.getDate(),
                         form.allDay ? 0 : form.hour, form.allDay ? 0 : form.minute)
    var end
    if (form.allDay)
        end = new Date(start.getFullYear(), start.getMonth(), start.getDate() + form.spanDays)
    else
        end = new Date(start.getTime() + form.duration * 60000)

    var write = {
        displayLabel: String(form.title).trim(),
        allDay: !!form.allDay,
        start: start,
        end: end,
        recur: undefined,
        recurEnd: undefined
    }
    if (rows.repeat && form.repeat !== "custom") {
        write.recur = recurValue(form.repeat, enums)
        // Always decided together with the recurrence: null (clear the end
        // date) for Never and for a repeat of None, so an old Until never
        // survives a change of repeat.
        write.recurEnd = form.repeat !== "none" && form.until ? startOfDay(form.until) : null
    }
    return write
}

// ------------------------------------------------------------- deep links

// Parses the one-shot dconf value written by the shell. Returns null for an
// empty, malformed or stale request, else {date: Date, uid: string}.
function parseOpenRequest(text, nowMs) {
    if (text === undefined || text === null || String(text).trim() === "")
        return null
    var data
    try {
        data = JSON.parse(String(text))
    } catch (e) {
        return null
    }
    if (!data || typeof data !== "object")
        return null
    var date = parseDayKey(data.date)
    if (!date)
        return null
    if (data.ts !== undefined && nowMs !== undefined) {
        var age = Number(nowMs) - Number(data.ts)
        if (!isFinite(age) || age > OPEN_REQUEST_MAX_AGE_MS || age < -OPEN_REQUEST_MAX_AGE_MS)
            return null
    }
    return { date: date, uid: data.uid ? String(data.uid) : "" }
}

function findEntry(entries, uid, recurrenceId, startMs) {
    var best = null
    for (var i = 0; i < entries.length; i++) {
        var e = entries[i]
        if (e.uid !== uid)
            continue
        if (recurrenceId !== undefined && recurrenceId !== null && e.recurrenceId !== recurrenceId)
            continue
        if (startMs !== undefined && startMs !== null && e.start.getTime() !== startMs) {
            if (!best)
                best = e
            continue
        }
        return e
    }
    return startMs === undefined || startMs === null ? best : null
}
