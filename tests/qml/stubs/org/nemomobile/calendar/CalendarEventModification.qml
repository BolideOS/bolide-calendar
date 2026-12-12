import QtQuick 2.12

// Host test stand-in for the plugin's CalendarEventModification. Every
// property write and call is appended to Calendar.log, so tests can assert
// exactly what the app wrote (and that it never wrote location or description).
QtObject {
    id: mod

    property string uniqueId: ""
    property string recurrenceId: ""
    // The value-carrying properties start as null so that writing any value,
    // even the one the real object already held, is observable.
    property var calendarUid: null
    property var displayLabel: null
    property var description: null
    property var location: null
    property var allDay: null
    property var recur: null
    property var reminder: null

    onUniqueIdChanged: Calendar.record("set", "uniqueId", uniqueId)
    onRecurrenceIdChanged: Calendar.record("set", "recurrenceId", recurrenceId)
    onCalendarUidChanged: Calendar.record("set", "calendarUid", calendarUid)
    onDisplayLabelChanged: Calendar.record("set", "displayLabel", displayLabel)
    onDescriptionChanged: Calendar.record("set", "description", description)
    onLocationChanged: Calendar.record("set", "location", location)
    onAllDayChanged: Calendar.record("set", "allDay", allDay)
    onRecurChanged: Calendar.record("set", "recur", recur)
    onReminderChanged: Calendar.record("set", "reminder", reminder)

    function setStartTime(value, spec) { Calendar.record("setStartTime", spec, value) }
    function setEndTime(value, spec) { Calendar.record("setEndTime", spec, value) }
    function setRecurEndDate(value) { Calendar.record("setRecurEndDate", "", value) }
    function unsetRecurEndDate() { Calendar.record("unsetRecurEndDate", "", null) }
    function save() { Calendar.record("save", uniqueId, recurrenceId); Calendar.saved(mod) }
}
