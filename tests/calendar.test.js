'use strict';
// A DST-observing zone so the wall-clock arithmetic is actually exercised.
process.env.TZ = 'Europe/Berlin';

const test = require('node:test');
const assert = require('node:assert');
const { Logic: L } = require('./loader');
// The logic runs in a separate vm realm, so arrays are compared with the
// loose deepEqual (prototypes differ across realms).

const ENUMS = {
    RecurOnce: 0, RecurDaily: 1, RecurWeekly: 2, RecurBiweekly: 3, RecurWeeklyByDays: 4,
    RecurMonthly: 5, RecurMonthlyByDayOfWeek: 6, RecurMonthlyByLastDayOfWeek: 7,
    RecurYearly: 8, RecurCustom: 9
};

const d = (y, m, day, h = 0, min = 0) => new Date(y, m - 1, day, h, min);

function ev(over) {
    return L.normalizeEntry(Object.assign({
        uid: 'u1', title: 'Event', start: d(2026, 5, 14, 10), end: d(2026, 5, 14, 11),
        allDay: false, recur: 0
    }, over));
}

test('mode and week start normalisation', () => {
    assert.strictEqual(L.normalizeMode('upnext'), 'upnext');
    assert.strictEqual(L.normalizeMode(' LIST '), 'list');
    assert.strictEqual(L.normalizeMode('day'), 'day');
    assert.strictEqual(L.normalizeMode('week'), 'upnext');
    assert.strictEqual(L.normalizeMode(undefined), 'upnext');
    assert.strictEqual(L.normalizeMode(null), 'upnext');
    assert.strictEqual(L.normalizeWeekStart('Sunday'), 'sunday');
    assert.strictEqual(L.normalizeWeekStart('x'), 'monday');
});

test('addDays is wall-clock and survives DST changes', () => {
    const before = d(2026, 3, 28, 9, 30);
    const after = L.addDays(before, 1);
    assert.strictEqual(after.getDate(), 29);
    assert.strictEqual(after.getHours(), 9);
    assert.strictEqual(after.getMinutes(), 30);
    assert.strictEqual(L.daysBetween(d(2026, 3, 28), d(2026, 3, 30)), 2);
    assert.strictEqual(L.daysBetween(d(2026, 10, 24, 23), d(2026, 10, 26, 1)), 2);
    assert.strictEqual(L.dayKey(d(2026, 1, 5)), '2026-01-05');
});

test('parseDayKey rejects impossible dates', () => {
    assert.strictEqual(L.dayKey(L.parseDayKey('2026-02-28')), '2026-02-28');
    assert.strictEqual(L.parseDayKey('2026-02-30'), null);
    assert.strictEqual(L.parseDayKey('2026-13-01'), null);
    assert.strictEqual(L.parseDayKey('nonsense'), null);
});

test('week starts on the configured day', () => {
    const wed = d(2026, 5, 13);
    assert.strictEqual(L.dayKey(L.weekStartOf(wed, 'monday')), '2026-05-11');
    assert.strictEqual(L.dayKey(L.weekStartOf(wed, 'sunday')), '2026-05-10');
    assert.strictEqual(L.dayKey(L.weekStartOf(d(2026, 5, 10), 'monday')), '2026-05-04');
    assert.strictEqual(L.weekDays(wed, 'monday').length, 7);
});

test('formatTime in 24 h and 12 h', () => {
    assert.strictEqual(L.formatTime(d(2026, 5, 14, 14, 5), false), '14:05');
    assert.strictEqual(L.formatTime(d(2026, 5, 14, 0, 0), false), '00:00');
    assert.strictEqual(L.formatTime(d(2026, 5, 14, 14, 5), true), '2:05 PM');
    assert.strictEqual(L.formatTime(d(2026, 5, 14, 0, 7), true), '12:07 AM');
    assert.strictEqual(L.formatTime(d(2026, 5, 14, 12, 0), true), '12:00 PM');
});

test('durations: fixed list plus the event\'s own custom length', () => {
    assert.deepEqual(L.durationOptions(), [15, 30, 45, 60, 90, 120, 180]);
    assert.deepEqual(L.durationOptions(60), [15, 30, 45, 60, 90, 120, 180]);
    assert.deepEqual(L.durationOptions(75), [15, 30, 45, 60, 75, 90, 120, 180]);
    assert.strictEqual(L.formatDuration(30), '30 min');
    assert.strictEqual(L.formatDuration(60), '1 h');
    assert.strictEqual(L.formatDuration(90), '1.5 h');
    assert.strictEqual(L.formatDuration(135), '2 h 15 min');
    assert.strictEqual(L.formatDuration(1440), '1 d');
});

test('timed events end exclusively, all-day events inclusively', () => {
    const midnight = ev({ start: d(2026, 5, 14, 22), end: d(2026, 5, 15, 0) });
    assert.strictEqual(L.dayKey(L.entryLastDay(midnight)), '2026-05-14');
    const overnight = ev({ start: d(2026, 5, 14, 22), end: d(2026, 5, 15, 1) });
    assert.strictEqual(L.dayKey(L.entryLastDay(overnight)), '2026-05-15');
    const allDay = ev({ allDay: true, start: d(2026, 5, 14), end: d(2026, 5, 16) });
    assert.strictEqual(L.dayKey(L.entryFirstDay(allDay)), '2026-05-14');
    assert.strictEqual(L.dayKey(L.entryLastDay(allDay)), '2026-05-16');
    assert.ok(L.entryOnDay(allDay, d(2026, 5, 15, 13)));
    assert.ok(!L.entryOnDay(allDay, d(2026, 5, 17)));
    const zero = ev({ start: d(2026, 5, 14, 9), end: d(2026, 5, 14, 9) });
    assert.strictEqual(L.dayKey(L.entryLastDay(zero)), '2026-05-14');
});

test('buildSections orders all-day first, then start, then title', () => {
    const entries = [
        ev({ uid: 'b', title: 'Beta', start: d(2026, 5, 14, 9), end: d(2026, 5, 14, 10) }),
        ev({ uid: 'a', title: 'Alpha', start: d(2026, 5, 14, 9), end: d(2026, 5, 14, 10) }),
        ev({ uid: 'c', title: 'Gamma', start: d(2026, 5, 14, 8), end: d(2026, 5, 14, 8, 30) }),
        ev({ uid: 'd', title: 'Holiday', allDay: true, start: d(2026, 5, 14), end: d(2026, 5, 14) })
    ];
    const sections = L.buildSections(entries, d(2026, 5, 14), d(2026, 5, 14), {});
    assert.strictEqual(sections.length, 1);
    assert.deepEqual(sections[0].items.map((e) => e.title),
                           ['Holiday', 'Gamma', 'Alpha', 'Beta']);
});

test('a multi-day event appears on each day in range with continuation labels', () => {
    const trip = ev({ uid: 't', title: 'Trip', start: d(2026, 5, 14, 20), end: d(2026, 5, 16, 8) });
    const sections = L.buildSections([trip], d(2026, 5, 13), d(2026, 5, 20), {});
    assert.deepEqual(sections.map((s) => s.key), ['2026-05-14', '2026-05-15', '2026-05-16']);
    assert.strictEqual(L.timeLabel(trip, d(2026, 5, 14), false), '20:00');
    assert.strictEqual(L.timeLabel(trip, d(2026, 5, 15), false), 'All day');
    assert.strictEqual(L.timeLabel(trip, d(2026, 5, 16), false), 'Until 08:00');
    assert.strictEqual(L.timeLabel(trip, d(2026, 5, 16), true), 'Until 8:00 AM');
    const holiday = ev({ allDay: true, start: d(2026, 5, 14), end: d(2026, 5, 14) });
    assert.strictEqual(L.timeLabel(holiday, d(2026, 5, 14), false), 'All day');
});

test('Up Next: window, ended events, cap, markers', () => {
    const now = d(2026, 5, 14, 12, 0);
    const entries = [
        ev({ uid: 'past', title: 'Past', start: d(2026, 5, 14, 8), end: d(2026, 5, 14, 9) }),
        ev({ uid: 'now', title: 'Running', start: d(2026, 5, 14, 11, 30), end: d(2026, 5, 14, 12, 30) }),
        ev({ uid: 'next', title: 'Later', start: d(2026, 5, 14, 15), end: d(2026, 5, 14, 16) }),
        ev({ uid: 'ad', title: 'Birthday', allDay: true, start: d(2026, 5, 14), end: d(2026, 5, 14) }),
        ev({ uid: 'tom', title: 'Tomorrow thing', start: d(2026, 5, 15, 9), end: d(2026, 5, 15, 10) }),
        ev({ uid: 'far', title: 'Too far', start: d(2026, 5, 30, 9), end: d(2026, 5, 30, 10) })
    ];
    const rows = L.upNextRows(entries, now, undefined, false);
    const titles = rows.filter((r) => r.kind === 'event').map((r) => r.entry.title);
    assert.deepEqual(titles, ['Birthday', 'Running', 'Later', 'Tomorrow thing']);
    assert.strictEqual(rows[0].kind, 'header');
    assert.strictEqual(rows[0].label, 'Today');
    const markers = rows.filter((r) => r.kind === 'event').map((r) => r.marker);
    assert.deepEqual(markers, ['', 'now', '', '']);
    assert.strictEqual(rows.find((r) => r.kind === 'header' && r.dayKey === '2026-05-15').label, 'Tomorrow');

    const noneRunning = L.upNextRows(entries.filter((e) => e.uid !== 'now'), now, undefined, false);
    const m2 = noneRunning.filter((r) => r.kind === 'event').map((r) => r.marker);
    assert.deepEqual(m2, ['', 'next', '']);
});

test('Up Next keeps ended events on later days and caps the total', () => {
    const now = d(2026, 5, 14, 23, 0);
    const many = [];
    for (let i = 0; i < 80; i++)
        many.push(ev({ uid: 'e' + i, title: 'E' + String(i).padStart(2, '0'),
                       start: d(2026, 5, 15, 8, i % 60), end: d(2026, 5, 15, 9, i % 60) }));
    const rows = L.upNextRows(many, now, undefined, false);
    assert.strictEqual(rows.filter((r) => r.kind === 'event').length, L.UP_NEXT_CAP);
});

test('List mode window and chunks', () => {
    const today = d(2026, 5, 14, 15);
    assert.strictEqual(L.dayKey(L.listBegin(today)), '2026-04-30');
    assert.strictEqual(L.dayKey(L.listLimit(today)), '2028-05-14');
    assert.strictEqual(L.dayKey(L.listInitialEnd(today)), '2026-06-30');
    let end = L.listInitialEnd(today);
    end = L.listNextEnd(end, today);
    assert.strictEqual(L.dayKey(end), '2026-07-31');
    let guard = 0;
    while (L.dayKey(end) !== L.dayKey(L.listLimit(today)) && guard++ < 40)
        end = L.listNextEnd(end, today);
    assert.strictEqual(L.dayKey(end), '2028-05-14');
    assert.strictEqual(L.dayKey(L.listNextEnd(end, today)), '2028-05-14');

    const entries = [ev({ uid: 'p', start: d(2026, 5, 1, 9), end: d(2026, 5, 1, 10) }),
                     ev({ uid: 'f', start: d(2026, 5, 20, 9), end: d(2026, 5, 20, 10) })];
    const rows = L.listRows(entries, today, L.listInitialEnd(today), undefined, false);
    assert.strictEqual(rows.filter((r) => r.kind === 'header').length, 2);
    assert.strictEqual(L.rowIndexForDay(rows, today), 2);
    assert.strictEqual(L.rowIndexForDay(rows, d(2026, 7, 1)), -1);
});

test('List window grows by months and releases the far side past the row budget', () => {
    const today = d(2026, 5, 14, 15);
    const start = L.listInitialWindow(today);
    assert.strictEqual(L.dayKey(start.begin), '2026-04-30');
    assert.strictEqual(L.dayKey(start.end), '2026-06-30');
    assert.ok(L.sameWindow(start, { begin: L.listBegin(today), end: L.listInitialEnd(today) }));

    // Within budget: forward growth only adds a month at the end.
    const grown = L.listGrowForward(start, today, 100, d(2026, 6, 1));
    assert.strictEqual(L.dayKey(grown.begin), '2026-04-30');
    assert.strictEqual(L.dayKey(grown.end), '2026-07-31');

    // Over budget: everything above the day at the top is released.
    const trimmed = L.listGrowForward(grown, today, L.LIST_WINDOW_ROWS + 1, d(2026, 6, 20, 13));
    assert.strictEqual(L.dayKey(trimmed.begin), '2026-06-20');
    assert.strictEqual(L.dayKey(trimmed.end), '2026-08-31');
    // A top day before the window start never moves it backwards.
    const noMove = L.listGrowForward(trimmed, today, L.LIST_WINDOW_ROWS + 1, d(2026, 5, 1));
    assert.strictEqual(L.dayKey(noMove.begin), '2026-06-20');
    assert.strictEqual(L.dayKey(L.listGrowForward(start, today, 100, null).begin), '2026-04-30');

    // A sparse calendar takes the whole range in one step.
    const sparse = L.listGrowForward(start, today, L.LIST_SPARSE_ROWS - 1, null);
    assert.strictEqual(L.dayKey(sparse.end), L.dayKey(L.listLimit(today)));
    // The end never passes the limit.
    let win = start;
    for (let i = 0; i < 40; i++)
        win = L.listGrowForward(win, today, 100, null);
    assert.strictEqual(L.dayKey(win.end), L.dayKey(L.listLimit(today)));

    // Backwards: nothing to do at the earliest day, a month at a time otherwise.
    assert.strictEqual(L.listGrowBackward(start, today, 100, null), null);
    const back = L.listGrowBackward(trimmed, today, 100, d(2026, 6, 20));
    assert.strictEqual(L.dayKey(back.begin), '2026-06-01');
    assert.strictEqual(L.dayKey(back.end), L.dayKey(trimmed.end), 'within budget the end stays');
    const floorHit = L.listGrowBackward({ begin: d(2026, 5, 1), end: d(2026, 8, 31) }, today, 100, null);
    assert.strictEqual(L.dayKey(floorHit.begin), '2026-04-30', 'clamped to the earliest day');
    // Over budget the far end is released to LIST_KEEP_DAYS beyond the top.
    const released = L.listGrowBackward({ begin: d(2026, 6, 20), end: d(2027, 3, 31) }, today,
                                        L.LIST_WINDOW_ROWS + 1, d(2026, 6, 20));
    assert.strictEqual(L.dayKey(released.end), '2026-08-31');
    assert.ok(released.end >= released.begin);
});

test('List window stays bounded while scrolling forward and back', () => {
    const today = d(2026, 5, 14, 15);
    // A daily event for three years: two rows per day.
    const entries = [];
    for (let i = -20; i < 1100; i++)
        entries.push(ev({ uid: 'daily', start: d(2026, 5, 14 + i, 9), end: d(2026, 5, 14 + i, 10) }));
    let win = L.listInitialWindow(today);
    let widest = 0;
    let rows = L.listRows(entries, today, win.end, undefined, false, win.begin);
    for (let step = 0; step < 60; step++) {
        const top = rows.length > 10 ? rows[rows.length - 10].date : null;
        win = L.listGrowForward(win, today, rows.length, top);
        rows = L.listRows(entries, today, win.end, undefined, false, win.begin);
        widest = Math.max(widest, rows.length);
    }
    assert.strictEqual(L.dayKey(win.end), L.dayKey(L.listLimit(today)));
    assert.ok(widest <= L.LIST_WINDOW_ROWS + 2 * 31 + 4, 'rows stay near the budget: ' + widest);
    assert.ok(win.begin > L.listBegin(today), 'the window slid forward');
    // Scrolling back to the top walks to the earliest day, still bounded.
    for (let step = 0; step < 60 && win.begin > L.listBegin(today); step++) {
        win = L.listGrowBackward(win, today, rows.length, rows.length ? rows[0].date : null);
        rows = L.listRows(entries, today, win.end, undefined, false, win.begin);
        widest = Math.max(widest, rows.length);
    }
    assert.strictEqual(L.dayKey(win.begin), L.dayKey(L.listBegin(today)));
    assert.ok(widest <= L.LIST_WINDOW_ROWS + 2 * 31 + 4, 'rows stay near the budget: ' + widest);
});

test('A day never lays out more than DAY_BLOCK_CAP blocks', () => {
    const day = d(2026, 5, 14);
    const many = [];
    for (let i = 0; i < 300; i++)
        many.push(ev({ uid: 'm' + i, title: 'M' + i, start: d(2026, 5, 14, Math.floor(i / 12), (i % 12) * 5),
                       end: d(2026, 5, 14, Math.floor(i / 12), (i % 12) * 5 + 5) }));
    const layout = L.layoutDay(many, day);
    assert.strictEqual(layout.blocks.length, L.DAY_BLOCK_CAP);
    assert.ok(layout.blocks[0].startMin <= layout.blocks[layout.blocks.length - 1].startMin);
    assert.strictEqual(L.layoutDay(many, day, { maxBlocks: 10 }).blocks.length, 10);
});

test('Day layout: overlap columns, minimum height, overflow chip', () => {
    const day = d(2026, 5, 14);
    const a = ev({ uid: 'a', title: 'A', start: d(2026, 5, 14, 9), end: d(2026, 5, 14, 10) });
    const b = ev({ uid: 'b', title: 'B', start: d(2026, 5, 14, 9, 30), end: d(2026, 5, 14, 10, 30) });
    const c = ev({ uid: 'c', title: 'C', start: d(2026, 5, 14, 9, 45), end: d(2026, 5, 14, 10, 15) });
    const e = ev({ uid: 'e', title: 'E', start: d(2026, 5, 14, 13), end: d(2026, 5, 14, 13, 5) });
    const ad = ev({ uid: 'x', title: 'X', allDay: true, start: d(2026, 5, 14), end: d(2026, 5, 14) });
    const layout = L.layoutDay([a, b, c, e, ad], day);
    assert.strictEqual(layout.allDay.length, 1);
    const byTitle = {};
    layout.blocks.forEach((x) => { byTitle[x.entry.title] = x; });
    assert.strictEqual(byTitle.A.col, 0);
    assert.strictEqual(byTitle.B.col, 1);
    assert.strictEqual(byTitle.A.cols, 2);
    assert.ok(!byTitle.C, 'the third overlapping event collapses into the chip');
    assert.deepEqual(layout.chips, [{ startMin: 9 * 60 + 45, count: 1 }]);
    assert.strictEqual(byTitle.E.cols, 1);
    assert.strictEqual(byTitle.E.visualEnd - byTitle.E.startMin, 30, '5 minute event is drawn 30 minutes tall');
    assert.strictEqual(byTitle.E.endMin - byTitle.E.startMin, 5);
});

test('Day layout clamps multi-day events to the viewed day', () => {
    const trip = ev({ uid: 't', title: 'Trip', start: d(2026, 5, 13, 20), end: d(2026, 5, 15, 8) });
    const mid = L.layoutDay([trip], d(2026, 5, 14));
    assert.strictEqual(mid.blocks[0].startMin, 0);
    assert.strictEqual(mid.blocks[0].endMin, 1440);
    const last = L.layoutDay([trip], d(2026, 5, 15));
    assert.strictEqual(last.blocks[0].startMin, 0);
    assert.strictEqual(last.blocks[0].endMin, 8 * 60);
    const first = L.layoutDay([trip], d(2026, 5, 13));
    assert.strictEqual(first.blocks[0].startMin, 20 * 60);
    assert.strictEqual(first.blocks[0].endMin, 1440);
    assert.strictEqual(L.layoutDay([trip], d(2026, 5, 16)).blocks.length, 0);
});

test('Day view scroll target', () => {
    const empty = { blocks: [] };
    assert.strictEqual(L.dayScrollMinute(empty, true, d(2026, 5, 14, 15, 20)), 15 * 60 + 20 - 60);
    assert.strictEqual(L.dayScrollMinute(empty, false, d(2026, 5, 14, 15)), 8 * 60);
    assert.strictEqual(L.dayScrollMinute({ blocks: [{ startMin: 10 * 60 }] }, false, d(2026, 5, 14)), 9 * 60);
    assert.strictEqual(L.dayScrollMinute(empty, true, d(2026, 5, 14, 0, 10)), 0);
});

test('default start: next half hour today, 09:00 elsewhere, tapped hour wins', () => {
    const now = d(2026, 5, 14, 12, 10);
    assert.strictEqual(L.formatTime(L.defaultStart(now, now), false), '12:30');
    const exact = d(2026, 5, 14, 12, 30);
    assert.strictEqual(L.formatTime(L.defaultStart(exact, exact), false), '13:00');
    assert.strictEqual(L.formatTime(L.defaultStart(d(2026, 5, 20), now), false), '09:00');
    assert.strictEqual(L.formatTime(L.defaultStart(now, now, 15), false), '15:00');
    const late = d(2026, 5, 14, 23, 50);
    const next = L.defaultStart(late, late);
    assert.strictEqual(L.dayKey(next), '2026-05-15');
    assert.strictEqual(L.formatTime(next, false), '00:00');
});

test('a new form defaults to 30 minutes, no repeat, and validates the title', () => {
    const form = L.newForm({ now: d(2026, 5, 14, 12, 10) });
    assert.strictEqual(form.duration, 30);
    assert.strictEqual(form.repeat, 'none');
    assert.strictEqual(form.hour, 12);
    assert.strictEqual(form.minute, 30);
    assert.strictEqual(L.validateForm(form), 'title');
    form.title = '  Lunch ';
    assert.strictEqual(L.validateForm(form), '');
    const rows = L.formRows(form);
    assert.ok(rows.start && rows.duration && rows.repeat);
    assert.ok(!rows.until, 'Until is hidden while repeat is none');
    form.repeat = 'weekly';
    assert.ok(L.formRows(form).until);
    form.allDay = true;
    const allDayRows = L.formRows(form);
    assert.ok(!allDayRows.start && !allDayRows.duration, 'time rows are hidden for all-day');
});

test('until before the start date is rejected', () => {
    const form = L.newForm({ now: d(2026, 5, 14, 12) });
    form.title = 'X';
    form.repeat = 'daily';
    form.until = d(2026, 5, 10);
    assert.strictEqual(L.validateForm(form), 'until');
    form.until = d(2026, 5, 14);
    assert.strictEqual(L.validateForm(form), '');
});

test('buildWrite for a new timed event never carries placeholder fields', () => {
    const form = L.newForm({ now: d(2026, 5, 14, 12, 10) });
    form.title = ' Dentist ';
    form.duration = 45;
    const w = L.buildWrite(form, ENUMS);
    assert.deepEqual(Object.keys(w).sort(),
                           ['allDay', 'displayLabel', 'end', 'recur', 'recurEnd', 'start']);
    assert.strictEqual(w.displayLabel, 'Dentist');
    assert.strictEqual(w.allDay, false);
    assert.strictEqual(L.formatTime(w.start, false), '12:30');
    assert.strictEqual((w.end - w.start) / 60000, 45);
    assert.strictEqual(w.recur, ENUMS.RecurOnce);
    assert.strictEqual(w.recurEnd, null, 'a repeat of None always clears the end date');
});

test('switching an event with an Until date to None clears the end date', () => {
    const series = ev({ uid: 's', recur: ENUMS.RecurWeekly, hasRecurEnd: true, recurEnd: d(2026, 12, 31),
                        start: d(2026, 5, 14, 9), end: d(2026, 5, 14, 10), baseStart: d(2026, 5, 14, 9) });
    const f = L.formFromEntry(series, 'all', ENUMS);
    assert.strictEqual(f.repeat, 'weekly');
    assert.strictEqual(L.dayKey(f.until), '2026-12-31');
    assert.strictEqual(L.dayKey(L.buildWrite(f, ENUMS).recurEnd), '2026-12-31', 'unchanged keeps it');
    const none = L.updateForm(f, { repeat: 'none' });
    const w = L.buildWrite(none, ENUMS);
    assert.strictEqual(w.recur, ENUMS.RecurOnce);
    assert.strictEqual(w.recurEnd, null, 'None clears the stored end date');
    // Back to a repeat in the same form: the Until the user had is still offered.
    const again = L.updateForm(none, { repeat: 'daily' });
    assert.strictEqual(L.dayKey(L.buildWrite(again, ENUMS).recurEnd), '2026-12-31');
});

test('buildWrite maps every repeat option and Until/Never', () => {
    const base = () => {
        const f = L.newForm({ now: d(2026, 5, 14, 12) });
        f.title = 'R';
        return f;
    };
    const expect = { none: 0, daily: 1, weekly: 2, biweekly: 3, monthly: 5, yearly: 8 };
    for (const k of Object.keys(expect)) {
        const f = base();
        f.repeat = k;
        assert.strictEqual(L.buildWrite(f, ENUMS).recur, expect[k], k);
    }
    const never = base();
    never.repeat = 'weekly';
    assert.strictEqual(L.buildWrite(never, ENUMS).recurEnd, null, 'Never clears the end date');
    const until = base();
    until.repeat = 'weekly';
    until.until = d(2026, 6, 30, 15);
    const w = L.buildWrite(until, ENUMS);
    assert.strictEqual(L.dayKey(w.recurEnd), '2026-06-30');
});

test('all-day events are written with an inclusive same-day end', () => {
    const f = L.newForm({ now: d(2026, 5, 14, 12) });
    f.title = 'Holiday';
    f.allDay = true;
    const w = L.buildWrite(f, ENUMS);
    assert.strictEqual(w.allDay, true);
    assert.strictEqual(L.dayKey(w.start), '2026-05-14');
    assert.strictEqual(L.dayKey(w.end), '2026-05-14');
    assert.strictEqual(w.start.getHours(), 0);
});

test('editing keeps the span of a multi-day all-day event', () => {
    const entry = ev({ uid: 'm', title: 'Conference', allDay: true,
                       start: d(2026, 5, 14), end: d(2026, 5, 16) });
    const f = L.formFromEntry(entry, 'all', ENUMS);
    assert.strictEqual(f.spanDays, 2);
    f.date = d(2026, 5, 20);
    const w = L.buildWrite(f, ENUMS);
    assert.strictEqual(L.dayKey(w.start), '2026-05-20');
    assert.strictEqual(L.dayKey(w.end), '2026-05-22');
});

test('editing an existing event preserves identity and its custom duration', () => {
    const entry = ev({ uid: 'abc', title: 'Standup', start: d(2026, 5, 14, 9), end: d(2026, 5, 14, 9, 25) });
    const f = L.formFromEntry(entry, 'all', ENUMS);
    assert.strictEqual(f.uid, 'abc');
    assert.strictEqual(f.duration, 25);
    assert.ok(L.durationOptions(f.duration).indexOf(25) >= 0);
    f.title = 'Standup!';
    const w = L.buildWrite(f, ENUMS);
    assert.strictEqual((w.end - w.start) / 60000, 25);
    assert.strictEqual(w.displayLabel, 'Standup!');
});

test('recurrence mapping from stored values; unknown ones read as custom and are left alone', () => {
    const weekly = ev({ uid: 'w', recur: ENUMS.RecurWeekly });
    assert.strictEqual(L.formFromEntry(weekly, 'all', ENUMS).repeat, 'weekly');
    const custom = ev({ uid: 'c', recur: ENUMS.RecurWeeklyByDays });
    const f = L.formFromEntry(custom, 'all', ENUMS);
    assert.strictEqual(f.repeat, 'custom');
    assert.strictEqual(f.recurrenceKnown, false);
    f.title = 'Gym';
    const w = L.buildWrite(f, ENUMS);
    assert.strictEqual(w.recur, undefined, 'unsupported recurrence is not rewritten');
    assert.strictEqual(w.recurEnd, undefined);
    assert.ok(!L.formRows(f).until);
});

test('series edit shifts the stored base start by the same number of days', () => {
    // Weekly series started on 2026-05-07; the user opened the 2026-05-21
    // occurrence and moved it to 2026-05-22 at 10:30.
    const occurrence = ev({ uid: 's', title: 'Class', recur: ENUMS.RecurWeekly,
                            start: d(2026, 5, 21, 9), end: d(2026, 5, 21, 10),
                            baseStart: d(2026, 5, 7, 9) });
    const f = L.formFromEntry(occurrence, 'all', ENUMS);
    assert.strictEqual(L.dayKey(f.origDate), '2026-05-21');
    f.date = d(2026, 5, 22);
    f.hour = 10;
    f.minute = 30;
    const w = L.buildWrite(f, ENUMS);
    assert.strictEqual(L.dayKey(w.start), '2026-05-08', 'base moved by +1 day');
    assert.strictEqual(L.formatTime(w.start, false), '10:30');
    assert.strictEqual(w.recur, ENUMS.RecurWeekly);
});

test('series edit with the date unchanged keeps the base date', () => {
    const occurrence = ev({ uid: 's', recur: ENUMS.RecurDaily,
                            start: d(2026, 5, 21, 9), end: d(2026, 5, 21, 10),
                            baseStart: d(2026, 5, 1, 9) });
    const f = L.formFromEntry(occurrence, 'all', ENUMS);
    f.hour = 11;
    const w = L.buildWrite(f, ENUMS);
    assert.strictEqual(L.dayKey(w.start), '2026-05-01');
    assert.strictEqual(w.start.getHours(), 11);
});

test('"this event only" hides repeat rows and never rewrites the recurrence', () => {
    const occurrence = ev({ uid: 's', recur: ENUMS.RecurWeekly,
                            start: d(2026, 5, 21, 9), end: d(2026, 5, 21, 10),
                            baseStart: d(2026, 5, 7, 9) });
    const f = L.formFromEntry(occurrence, 'this', ENUMS);
    const rows = L.formRows(f);
    assert.ok(!rows.repeat && !rows.until);
    f.date = d(2026, 5, 22);
    const w = L.buildWrite(f, ENUMS);
    assert.strictEqual(L.dayKey(w.start), '2026-05-22', 'exception uses the chosen date directly');
    assert.strictEqual(w.recur, undefined);
    assert.strictEqual(w.recurEnd, undefined);
});

test('an existing exception is edited as a single event', () => {
    const exception = ev({ uid: 's', recurrenceId: '20260521T090000', recur: ENUMS.RecurOnce,
                           start: d(2026, 5, 21, 9), end: d(2026, 5, 21, 10) });
    const f = L.formFromEntry(exception, 'this', ENUMS);
    assert.strictEqual(f.recurrenceId, '20260521T090000');
    assert.strictEqual(f.repeat, 'none');
});

test('open-request parsing and staleness', () => {
    const now = 1_800_000_000_000;
    const ok = L.parseOpenRequest(JSON.stringify({ date: '2026-05-14', uid: 'abc', ts: now - 5000 }), now);
    assert.strictEqual(L.dayKey(ok.date), '2026-05-14');
    assert.strictEqual(ok.uid, 'abc');
    assert.strictEqual(L.parseOpenRequest(JSON.stringify({ date: '2026-05-14', ts: now - 500000 }), now), null);
    assert.strictEqual(L.parseOpenRequest(JSON.stringify({ date: '2026-05-14', ts: now + 500000 }), now), null);
    assert.strictEqual(L.parseOpenRequest(JSON.stringify({ date: '2026-05-14' }), now).uid, '');
    assert.strictEqual(L.parseOpenRequest('', now), null);
    assert.strictEqual(L.parseOpenRequest('{bad json', now), null);
    assert.strictEqual(L.parseOpenRequest(JSON.stringify({ date: 'x' }), now), null);
    assert.strictEqual(L.parseOpenRequest('[]', now), null);
    assert.strictEqual(L.parseOpenRequest(undefined, now), null);
});

test('findEntry prefers the exact occurrence and falls back to the uid', () => {
    const a = ev({ uid: 'r', start: d(2026, 5, 14, 9), end: d(2026, 5, 14, 10) });
    const b = ev({ uid: 'r', start: d(2026, 5, 21, 9), end: d(2026, 5, 21, 10) });
    const entries = [a, b, ev({ uid: 'z' })];
    assert.strictEqual(L.findEntry(entries, 'r', '', b.start.getTime()), b);
    assert.strictEqual(L.findEntry(entries, 'r', '', undefined), a);
    assert.strictEqual(L.findEntry(entries, 'r', '', d(2026, 6, 1).getTime()), null);
    assert.strictEqual(L.findEntry(entries, 'nope', '', undefined), null);
});

test('detail time and repeat summary text', () => {
    const timed = ev({ start: d(2026, 5, 14, 9), end: d(2026, 5, 14, 10, 30) });
    assert.strictEqual(L.detailTime(timed, false).date, 'Thu 14 May 2026');
    assert.strictEqual(L.detailTime(timed, false).time, '09:00 \u2013 10:30');
    assert.strictEqual(L.detailTime(timed, true).time, '9:00 AM \u2013 10:30 AM');
    const overnight = ev({ start: d(2026, 5, 14, 22), end: d(2026, 5, 15, 6) });
    assert.strictEqual(L.detailTime(overnight, false).date, 'Thu 14 May 2026 22:00');
    assert.strictEqual(L.detailTime(overnight, false).time, '\u2013 Fri 15 May 06:00');
    const allDay = ev({ allDay: true, start: d(2026, 5, 14), end: d(2026, 5, 16) });
    assert.strictEqual(L.detailTime(allDay, false).date, 'Thu 14 May 2026 \u2013 Sat 16 May 2026');
    assert.strictEqual(L.detailTime(allDay, false).time, 'All day');

    const weekly = ev({ recur: ENUMS.RecurWeekly, hasRecurEnd: true, recurEnd: d(2027, 1, 31) });
    assert.strictEqual(L.repeatSummary(weekly, ENUMS), 'Weekly \u00b7 Until Sun 31 Jan 2027');
    assert.strictEqual(L.repeatSummary(ev({ recur: ENUMS.RecurBiweekly }), ENUMS), 'Every 2 weeks');
    assert.strictEqual(L.repeatSummary(ev({ recur: ENUMS.RecurCustom }), ENUMS), 'Custom');
    assert.strictEqual(L.repeatSummary(ev({}), ENUMS), '');
    assert.strictEqual(L.repeatSummary(
        ev({ recur: ENUMS.RecurWeekly, recurrenceId: '20260521T090000' }), ENUMS), '');
    // translated labels win over the English defaults
    assert.strictEqual(L.repeatLabel('daily', { repeat: { daily: 'Täglich' } }), 'Täglich');
});

test('updateForm returns a changed copy and leaves the original alone', () => {
    const f = L.newForm({ now: d(2026, 5, 14, 10, 10) });
    const g = L.updateForm(f, { title: 'X', repeat: 'daily' });
    assert.strictEqual(f.title, '');
    assert.strictEqual(g.title, 'X');
    assert.strictEqual(g.repeat, 'daily');
    assert.strictEqual(g.duration, f.duration);
});

test('normalizeEntry tolerates missing and inverted ends', () => {
    const e = L.normalizeEntry({ title: 'T', start: d(2026, 5, 14, 10), end: d(2026, 5, 14, 9), allDay: false });
    assert.strictEqual(e.end.getTime(), e.start.getTime());
    const n = L.normalizeEntry({ title: 'T', start: d(2026, 5, 14, 10), allDay: false });
    assert.strictEqual(n.end.getTime(), n.start.getTime());
    assert.strictEqual(n.uid, '');
});
