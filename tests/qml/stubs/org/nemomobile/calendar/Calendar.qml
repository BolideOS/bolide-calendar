pragma Singleton
import QtQuick 2.12

// Host test stand-in for the plugin's Calendar singleton and its backing
// store. `store` holds occurrences ({event, occurrence}); AgendaModel stubs
// read it. `log` records every write the app makes.
QtObject {
    id: calendar

    property string defaultNotebook: "notebook-1"
    property var store: []
    property var log: []
    // Live AgendaModel instances (leak checks).
    property int agendas: 0
    // The real AgendaModel answers a range change later, from the event loop.
    // While `deferred`, the stub does the same: it answers on deliver().
    property bool deferred: false
    signal deliver()
    signal changed()
    signal saved(var modification)

    function reset() {
        store = []
        log = []
        deferred = false
    }

    function record(op, name, value) {
        var entry = { op: op, name: name, value: value }
        log.push(entry)
    }

    function opsOf(kind) {
        var out = []
        for (var i = 0; i < log.length; i++)
            if (log[i].op === kind)
                out.push(log[i])
        return out
    }

    function written() {
        var names = {}
        for (var i = 0; i < log.length; i++)
            if (log[i].op === "set")
                names[log[i].name] = log[i].value
        return names
    }

    // A fixture: one occurrence in the store.
    function add(fields) {
        var f = fields
        var start = f.start
        var end = f.end || start
        var event = {
            uniqueId: f.uid,
            recurrenceId: f.recurrenceId || "",
            displayLabel: f.title,
            location: f.location || "",
            allDay: !!f.allDay,
            recur: f.recur !== undefined ? f.recur : 0,
            hasRecurEndDate: !!f.recurEnd,
            recurEndDate: f.recurEnd || new Date(0),
            startTime: f.baseStart || start,
            readOnly: !!f.readOnly
        }
        var occurrence = { startTime: start, endTime: end }
        store.push({ event: event, occurrence: occurrence })
        changed()
    }

    function createNewEvent() {
        record("createNewEvent", "", null)
        var before = log.length
        var mod = modComponent.createObject(calendar, { uniqueId: "new-" + before })
        // Opening a modification must not count as the app writing fields.
        log.length = before
        return mod
    }

    function createModification(event, occurrence) {
        record(occurrence ? "createModificationOccurrence" : "createModification", event.uniqueId, event.recurrenceId)
        var before = log.length
        var mod = modComponent.createObject(calendar, {
            uniqueId: event.uniqueId,
            recurrenceId: occurrence ? occurrence.startTime.toISOString() : event.recurrenceId
        })
        // Opening a modification must not count as the app writing fields.
        log.length = before
        return mod
    }

    function remove(uid, recurrenceId, time) {
        record("remove", uid, { recurrenceId: recurrenceId, time: time })
    }

    function removeAll(uid) {
        record("removeAll", uid, null)
    }

    property Component modComponent: Component {
        CalendarEventModification { }
    }
}
