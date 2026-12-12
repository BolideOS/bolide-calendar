import QtQuick 2.12

// Host test stand-in for the plugin's AgendaModel: filters Calendar.store by
// the inclusive [startDate, endDate] days, then emits `updated` (the real one
// emits it after each refresh and after every store change).
QtObject {
    id: model

    enum AgendaRoles {
        EventObjectRole = 256,
        OccurrenceObjectRole,
        SectionBucketRole
    }

    property var startDate
    property var endDate
    property int count: items.length
    property var items: []
    property int refreshes: 0
    signal updated()

    function dayStart(d) {
        return new Date(d.getFullYear(), d.getMonth(), d.getDate(), 0, 0, 0, 0)
    }

    function refresh() {
        if (!startDate)
            return
        var from = dayStart(startDate)
        var to = dayStart(endDate ? endDate : startDate)
        to.setDate(to.getDate() + 1)
        var out = []
        var all = Calendar.store
        for (var i = 0; i < all.length; i++) {
            var o = all[i].occurrence
            var allDay = all[i].event.allDay
            var last = allDay ? new Date(o.endTime.getFullYear(), o.endTime.getMonth(), o.endTime.getDate() + 1) : o.endTime
            var overlaps = o.startTime < to && (last > from || (o.startTime >= from && o.startTime < to))
            if (overlaps)
                out.push(all[i])
        }
        out.sort(function (a, b) { return a.occurrence.startTime - b.occurrence.startTime })
        items = out
        refreshes++
        updated()
    }

    function get(index, role) {
        if (index < 0 || index >= items.length)
            return null
        return role === 256 ? items[index].event : items[index].occurrence
    }

    property bool dirty: false

    function ask() {
        if (Calendar.deferred)
            dirty = true
        else
            refresh()
    }

    function answer() {
        if (!dirty)
            return
        dirty = false
        refresh()
    }

    onStartDateChanged: ask()
    onEndDateChanged: ask()

    Component.onCompleted: {
        Calendar.agendas++
        Calendar.changed.connect(refresh)
        Calendar.saved.connect(refresh)
        Calendar.deliver.connect(answer)
    }

    Component.onDestruction: {
        Calendar.agendas--
        Calendar.changed.disconnect(refresh)
        Calendar.saved.disconnect(refresh)
        Calendar.deliver.disconnect(answer)
    }
}
