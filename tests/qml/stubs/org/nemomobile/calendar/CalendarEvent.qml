import QtQuick 2.12

// Host test stand-in: only the Recur enum of the Nemo plugin's CalendarEvent,
// with the same names and order.
QtObject {
    enum Recur {
        RecurOnce,
        RecurDaily,
        RecurWeekly,
        RecurBiweekly,
        RecurWeeklyByDays,
        RecurMonthly,
        RecurMonthlyByDayOfWeek,
        RecurMonthlyByLastDayOfWeek,
        RecurYearly,
        RecurCustom
    }
}
