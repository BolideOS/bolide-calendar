# BolideOS Calendar: data, contracts and resource design

Reference for `bolide-calendar` and the shell pieces that talk to it. The
approved design is `CALENDAR_SPEC.md` at the top of the tree; this file says
what was built and where it deviates or decided something the spec left open.

## Storage

Events live in the mkcal store that the stock calendar already used
(`/home/ceres/.local/share/system/privileged/Calendar`), reached only through
`nemo-qml-plugin-calendar` (`org.nemomobile.calendar`: `AgendaModel`,
`Calendar`, `CalendarEventModification`). The app never opens a database, so
events already on a watch keep working and the future sync with the smplOS
calendar has one store to talk to.

Field mapping (spec section 7):

| Spec field       | Plugin property                         |
|------------------|-----------------------------------------|
| `id`             | `uniqueId`                              |
| `title`          | `displayLabel`                          |
| `description`    | empty in v1 (never read, never written) |
| `start`, `end`   | `startTime`, `endTime`                  |
| `all_day`        | `allDay`                                |
| `recurrence`     | `recur`: `RecurOnce` / `RecurDaily` / `RecurWeekly` / `RecurBiweekly` / `RecurMonthly` / `RecurYearly` |
| `recurrence_end` | `recurEndDate`, `hasRecurEndDate`       |
| `alert_minutes`  | `reminder`: phase 2, no row in the form |

Rules: timed events store an exclusive end (`start + duration`), all-day
events an inclusive end date; the form's "All day" span is a number of days.
Dates use `Qt.LocalTime` and wall-clock arithmetic (never fixed 24 h steps) so
a DST change does not move an event. Anything stored that the form cannot
express (other recurrence rules) is shown as "Custom" and its recurrence is
left untouched on save.

## Recurring events: what the plugin allows

Checked in the plugin source at the pinned SRCREV (`7b37d588...`):

- Edit a whole series, or a single non-recurring event: `createModification(event)`
  edits in place and keeps the UID. This is "All events".
- Edit one occurrence: `createModification(event, occurrence)` creates a
  recurrence exception (it dissociates the occurrence on the plugin's worker).
  This is "This event only". Exceptions themselves are edited as "this event
  only", with no scope question.
- Delete one occurrence: `remove(uid, recurrenceId, time)` adds an EXDATE to the
  base event; on an exception it deletes the exception and adds the EXDATE to its
  parent.
- Delete a whole series, or a single event: `removeAll(uid)`.

App behaviour on top of that:

- Editing "All events" from a later occurrence moves the stored base start by
  the same number of days as the occurrence was moved, so the series keeps its
  anchor.
- A monthly repeat on the 29th to 31st follows mkcal's own rule, which skips
  months without that day. Not verified on a watch.
- An "until" date before the start date is refused on save with a message.
- A recurrence is never changed through "This event only".
- Switching a series to Repeat None always writes a null end date, so
  `unsetRecurEndDate()` is called and an old Until cannot come back when Repeat
  is turned on again. In the plugin this is defensive: `toKRecurrence()` clears
  the whole recurrence rule for `RecurOnce` and the end date is only written for
  a recurring event. Tests: node `switching an event with an Until date to None
  clears the end date` and the QML tests through `CalendarData`.

## Settings and dconf keys

| Key                                      | Values                      | Owner |
|------------------------------------------|-----------------------------|-------|
| `/org/bolideos/calendar/view-mode`       | `upnext` (default), `list`, `day` | Calendar header button and Settings -> Calendar (same key) |
| `/org/bolideos/calendar/week-start`      | `monday` (default), `sunday` | Settings -> Calendar, also read by the Calendar |
| `/org/bolideos/calendar/open-request`    | one-shot JSON, see below    | written by the shell, cleared by the Calendar |
| `/org/bolideos/settings/use-12h-format`  | bool                        | shared with the rest of the shell |

Unknown values fall back to the defaults. Both Calendar and the settings page
declare their `ConfigurationValue`s statically (no dynamic key creation).

## Deep link: Today page and Calendar glance

The Calendar glance launches `bolide-calendar.desktop` (it used to resolve a
non-existent desktop id, so a tap launched nothing). All glance `app:` targets
are checked against the shipped desktop ids by `tst_glances.qml` and
`bolide-shell/tests/test_battery_ui_static.py`; the Weather glance had the same
mismatch and now targets `asteroid-weather.desktop`.

Tapping an event on the swipe-left Today page writes

```
/org/bolideos/calendar/open-request = {"date":"YYYY-MM-DD","uid":"<event uid>","ts":<ms since epoch>}
```

and then launches the app. The Calendar, when it starts or is already running:

1. clears the key first (so it is one-shot),
2. ignores a request whose `ts` is more than 120 s from now (a stale one from a
   launch that never happened),
3. goes back to its first page (the mode view),
4. for a request with a `uid`: pins that day on the single `AgendaModel`, finds
   the event and opens its detail page; an event that is not found is ignored
   and the pin is released; the pin is also released when the detail page is
   popped,
5. a request with only a date just leaves the app on its saved mode.

The Today list itself is a fixed compact list with the weather header: it is
not tied to the selected mode and it shows all of today's events (ended events
are not hidden there; hiding them would need a clock timer, which the battery
rules forbid). Up Next hides events that already ended when it was built; it is
rebuilt when the app becomes active again.

## Modes

- **Up Next**: the next 7 days, at most 50 events, grouped under day headers.
- **List**: from 14 days back to 2 years ahead, loaded in month-sized chunks
  (see below). The Today button returns to today.
- **Day**: one day as an hour grid with a compact week strip (hidden below 40 %
  of the display height); swipe or arrows move by day. Overlapping events share
  up to two columns; the rest of an overlap group is an informational "+N" chip.

Every mode has the mode button in its header, an Add button, and opens the
detail page on a tap. The mode switch is a destructive replace: the old view is
destroyed, not stacked.

## Memory, hang and battery design

The watch has little memory headroom, so everything is bounded and owned:

- **One data layer.** A single `CalendarData` owns the only `AgendaModel`. Views
  ask it for a date range; it never creates a second model. The range is only
  re-requested when it actually changes. The plugin coalesces start/end changes
  into one asynchronous refresh and refreshes itself on store changes, so there
  is no polling here.
- **Entry cap.** At most `MAX_ENTRIES` (600) entries are copied out of the
  model; `truncated` flags a larger result. The entries are snapshots
  (`get()` returns model-owned objects), and a write re-locates the entry by uid
  and time.
- **Up Next** requests 7 days and keeps at most 50 rows.
- **List sliding window.** The window starts at 14 days back to 30 days ahead
  (rounded up to the end of that month) and grows one calendar month at a time when the user reaches the bottom (backward, when the
  user stops scrolling at the top of a window that starts after the earliest
  day). Past `LIST_WINDOW_ROWS` (240) rows the side the user has scrolled away
  from is released, keeping `LIST_KEEP_DAYS` (45) beyond the top day. So the
  list holds roughly 240 to 310 rows however far one scrolls. A sparse calendar
  (fewer than 12 rows) takes the whole 2 years at once instead of paging.
  Delegates are created by the `ListView` only for the visible rows.
- **Day view.** The agenda range is one day. Event blocks are capped at
  `DAY_BLOCK_CAP` (96). The week strip is a fixed 7-delegate `Repeater`
  (`model: 7`), so navigating days re-binds the same delegates instead of
  creating new ones.
- **Pages are popped, not stacked.** Detail and form pages are destroyed when
  closed, and switching modes replaces the view in a single `Loader`. The host
  tests count live items and live `AgendaModel`s across repeated mode switches,
  day navigation and open/close cycles.
- **Nothing runs while idle.** There is no `Timer` (but one, below),
  animation, `Behavior`, `Canvas`, polling or `Qt.callLater` in `src/*.qml`
  (`tests/run.sh lint` fails the build otherwise), and no imperative
  `.connect()` outside `main.qml`. The one exception is the Backspace repeat of
  `TapKeyboard.qml`: its `Timer` is bound to `visible` and a Backspace press, so
  it is stopped whenever the key is up or the keyboard is closed (the lint
  allows one `Timer`, in that file, and forbids `running: true`).
  The clock is refreshed by a property binding on `Qt.application.state`: when
  the app returns to the active state it re-reads "now", and only a day change
  causes a new range request. While inactive nothing happens.
- **No work in the shell wake path.** The only shell additions are the Today tap
  handler and a settings page loaded lazily with the rest of Settings. The
  Calendar glance resolves its launcher item when tapped, not at startup.
- **No synchronous storage access in the app.** Reads come through the model;
  saves and deletes are queued to the plugin's worker. The one exception is the
  plugin's own `createModification(event, occurrence)` for "This event only" on a
  series, which waits (blocking queued connection) for an in-memory call on the
  worker. It happens once, on Save, and is short unless the worker is busy.

## Look and accessibility rules

- Foreground is fully opaque (no alpha, `opacity` or `rgba` in `src`); only
  backgrounds darken. Controls that do not apply are hidden, never greyed out.
- All sizes come from `Dims` and `UiScale` (`org.bolide.ui`); text uses
  `Text.Fit` where it could overflow. The side inset keeps rows inside a round
  display. The host tests lay out every page at four display/text sizes (454 x 454
  and 320 x 360, standard and extra-large text) and assert nothing leaves the
  display and no text overflows its box.
- Wheels, switches and buttons are the app's own opaque controls
  (`WheelPicker`, `PillButton`, `ActionBar`) instead of the stock translucent
  ones. `CalendarStyle` is a plain (non-singleton) object created once.
- **The shell's edge band.** The compositor puts a `BorderGestureArea` over
  every app that takes any touch starting within
  `DeviceSpecs.borderGestureWidth` (a fraction, 0.1 by default) of the top or
  left edge: swipe down closes the app, swipe right minimises it. A tap there
  never reaches the app. `CalendarStyle.edgeBand` is that distance (the larger
  display side times the fraction, which is 36 px on 320 x 360), and every
  control starts below `controlTop` (band + 2 px); small controls also stay
  right of `controlInset`. Text cannot be tapped, so the mode bar's date caption
  sits inside the band and the mode pill just under it. Full-width rows may
  cross the left band because most of the row lies outside it. The rule is
  applied to round displays too. The host test `test_no_control_starts_in_the_edge_band`
  walks every view and page at four display/text sizes and fails if the top of
  any tappable item, or the left of a small one, is inside the band. Keep the
  stub `DeviceSpecs.borderGestureWidth` a 0.1 double like the real property.
- **Title field and tap keyboard.** The title box on the form only shows the
  title (`titleText`, a placeholder while empty); a `TapArea` (`titleHit`) fills
  the whole box and opens the keyboard. Typing happens on `TapKeyboard.qml`
  (with `KeyArrow.qml`, its arrow glyphs), a self-contained component that
  needs only a `style` object, so another app can reuse it. It replaces the
  stock `HandWritingKeyboard`, a blank finger-drawing pad whose recognition was
  slow and wrong and which showed neither a keyboard nor the strokes (the user
  typed "PPPPJILR" for a title). While it is open the keyboard takes the whole
  page and the rest of the form and the Cancel/OK bar are hidden (`typing`), so
  the keys can be as big as the display allows.
  - Layout: a display-only text field (16 % of the usable height) showing the
    title with a caret, then four rows of keys: `qwertyuiop`, `asdfghjkl`,
    Shift + `zxcvbnm` + Backspace, and "123" + Space + OK (a check). The "123"
    page has `1234567890`, `-/:;()&@"` and `.,?!'%+#` and "ABC" to go back; both
    pages have 31 keys. Letters are lower case; the first letter, and the first
    after ". ", "! " or "? ", is a capital (Backspace to an empty field turns it
    on again); Shift toggles it for one letter. Space is ignored at the start
    and after a space.
  - Feedback: the key under the finger is opaque `keyPressed`/`keyPressedText`
    and, for a character key, an opaque preview bubble (`keyPreviewFill`) sits
    above it, clamped to the display, because the finger hides the key. A key is typed when the
    finger lifts over it (a slip is corrected by sliding before letting go); a
    press in the gap goes to the nearest key. There is no recognition and no
    animation, so it answers on the next frame.
  - Backspace repeats while held: 400 ms, then every 70 ms. That is the app's
    only `Timer`; it is bound to `visible && the pressed key is Backspace`, so
    it exists only during the press. `tests/run.sh lint` allows one `Timer`, in
    `TapKeyboard.qml`, and still forbids `running: true`.
  - Geometry: no key starts in the shell's left or top edge band (`safeLeft` =
    `controlInset`, `safeTop` = `controlTop`); on a round display every row is
    cut to the circle (`build()` computes each row's chord minus an edge), and
    the field is display-only so it may use the band. Measured by the host test:
    letter keys are at least 24 x 71 px on 320 x 360 and 31 x 75 px on 454 x 454
    (the narrowest are in the rows nearest the circle's edge). That is below
    the 77 x 64 hit floor on purpose, since ten letters cannot be wider. The
    test fixes the minimums: a letter key at least 6 % of the display width,
    any other key at least 10 %, every key at least 14 % of the height, no key
    overlapping another, and OK bottom-right. Nothing else in the app may go
    below the floor: `test_the_keyboard_is_the_only_page_with_sub_floor_targets`
    checks that the keyboard has one touch area and that the form is back at
    the floor when it closes.
  - Lazy: the keyboard is a `Loader` that is `active` only after the first tap
    on the title, so the form's first frame and the app's start do not pay for
    it. The Loader is destroyed with the form page.
  - Not verified: how the keys feel under a real finger, and whether 24 px wide
    keys are enough for the user (that is what the 36 px band and the 320 px
    width leave for ten keys in a row).
- **Quick titles.** For a title without typing, `EventForm` shows quick-title
  chips (Meeting, Call, Lunch, Workout, Birthday, Reminder; `pickTitle()`)
  between the field and the error line. Chips are `PillButton`s with the usual
  hit floor, start right of the left band, are hidden (never greyed) once a
  title is present, and are absent when editing an existing event.
  `PillButton.fitText` shrinks a label to its pill and elides what still does
  not fit, so a long word or translation cannot overflow (found at 454 x 454
  extra-large with "Birthday").
- **Text size.** All text is about twice the size of the first version. Sizes
  are a percentage of the shorter display side times `textScale`
  (`min(UiScale.textPx(100) / 100, 1.25)`):

  | Style size | Used for | Before | Now | Factor |
  |---|---|---|---|---|
  | `fontButton` | pills, chips, mode button, all-day pill | 4.8 % | 9.6 % | 2.0 x |
  | `fontTitle` | title field, choice rows, detail title | 6.5 % | 13 % | 2.0 x |
  | `fontWheel` | date and time wheels | 6.5 % | 13 % | 2.0 x |
  | `fontValue` | event row title, form values, detail time, messages | 6.5 % | 11.5 % | 1.8 x |
  | `fontHeader` | headings, day header | 5.6 % | 9 % | 1.6 x |
  | `fontTime` | event row time, detail date, repeat, location | 5.2 % | 7.8 % | 1.5 x |
  | `fontSmall` | captions, hour labels, week strip, block text, location | 4.8 % | 7.2 % | 1.5 x |

  At 320 x 360 that is 31 px (buttons), 42 px (titles, wheels), 37 px (values),
  29 px (headings), 25 px (times) and 23 px (small) at the standard text size;
  at 454 x 454 it is 44, 59, 52, 41, 35 and 33 px.
  Not everything reached 2 x: values 1.8 x, headings 1.6 x, times and small
  text 1.5 x. That is the most that fits a row of about the old height: the
  watch font (Open Sans) has a line box of 1.36 font sizes but its glyphs span
  only about 1.0 (0.76 above the baseline, 0.24 below), so the rows are built
  from `TightLabel`s, one-line Labels that are only `lineBox` (1.05 to 1.08)
  font sizes high, text centred and nudged up by 0.06 font sizes, so the
  descenders of one line do not touch the ascenders of the next (about 0.4 px
  apart at 320 x 360) and nothing leaves the row. The stock Label clips to its
  box, which would cut the glyphs of a tight box, so `TightLabel` sets
  `clip: false`; its width is bounded by fit/elide instead. Padding was trimmed:
  `pillPadding` 1.5, `rowPadding` 0.7, `rowInset` 2.2, `rowGap` 0.8,
  `formRowPadding` 0.8 (percent of the shorter side), the corner buttons are 42 %
  of the width, and `EventRow`'s spacing is 0. The mode button drops its
  dropdown icon in Day mode to give the label room.
  `textScale` is capped at 1.25: the real `UiScale.textPx` multiplies by 1.25
  (large) and 1.5 (extra-large), and on top of the doubled base that made the
  bars 112 px high at 454 x 454 and pushed the Add button onto the all-day strip.
  So large and extra-large look the same, 1.25 x the new size (about 2.5 x the old
  one at standard); the user's setting still enlarges the text, just not past
  what the layout can take.
  **Rows.** An event row is the title (`fontValue`, one line, shrunk down to
  `minTitleScale` = 0.72 of it, then elided) over one line with the time
  (`fontTime`, accent colour for the current event) and, beside it in whatever
  room is left, the location (`fontSmall`; hidden if narrower than three
  `fontSmall`, it is on the detail page). A form row is the caption
  (`fontSmall`) over the value (`fontValue`). At the standard text size an event
  row is 70.3 px at 320 x 360 (first version 64 without and about 67 with a
  location; hit floor 64) and 98.8 px at 454 x 454 (hit floor 91), a form row
  68.1 and 96.5 px: at most 10 % over the hit floor, which no old row was
  below. At extra-large the rows grow with the text, as the first version's did
  (86 and 122 px; the first version's would have been an estimated 114 and 160
  px with the 1.5 x setting). The Day view's hour height is as before at 320 x
  360 (54 px) and 5 % more at 454 x 454 (72 px); the bars are as before.
  Up Next and the list show two full rows (and part of a third) at 320 x 360,
  as before, and one at 454 x 454. Long text never spills: labels elide, shrink
  (`Text.HorizontalFit`, down to 50-72 %) or, for the detail title and location,
  wrap anywhere, so an unbroken word is cut at the line end instead of leaving
  the row. Host tests: `test_the_text_is_about_twice_the_old_size_and_every_row_holds_it`
  (each font against its old size, each bar against a 1.4 line height),
  `test_rows_are_at_most_ten_percent_taller_than_before_with_the_bigger_text`
  (row heights against `1.1 x hitBar + 1`, scaled by the text size above
  standard, and the glyph ink of every line, computed from the Open Sans metrics
  above, inside the row and clear of the line above, at four sizes),
  `test_no_text_overflows_its_box_on_any_page_at_any_size` (every visible text on
  every page at four sizes) and
  `test_a_long_unbroken_title_is_wrapped_elided_or_fitted_at_every_size`. The
  host renders DejaVu, not Open Sans, so the ink is computed from the metrics,
  not rendered; the label heights are explicit, so row heights are the same on
  the host and the watch.
- **Touch targets.** Every tappable control has a hit rectangle of at least
  `hitMin` x `hitBar` (24 % x 20 % of the shorter display side, grown by
  `UiScale`): 77 x 64 px on 320 x 360 and 109 x 91 px on 454 x 454. The drawn
  pill sits inside it and the hit area reaches `hitGap` beyond the drawing.
  Hit rectangles never overlap. `TapArea` is the one tap primitive: a plain
  `MouseArea` inside a `Flickable`/`ListView`/`PageStack` loses the press to a
  few pixels of finger jitter and the click is cancelled, so `TapArea` only
  uses `preventStealing` outside interactive scrollers; inside lists and forms
  the tolerance is Qt's `startDragDistance`, which `main.cpp` raises from the
  stock 10 px to 5.5 % of the shorter display side, clamped to 16-20 px (18 px
  on 320 x 360, 20 px on 454 x 454): under half the 36 px edge band and well
  inside the hit floor. The price is that a list or form needs that much
  finger travel before it starts scrolling. The host tests run in
  `qmltestrunner`, which cannot change `QStyleHints`, so they keep the stock
  10 px and wobble 8 px inside scrollers. Host tests:
  `test_every_control_clears_the_hit_floor_and_none_overlap` (four sizes),
  the press-move-release "wobble" tests and the drag tests.
- **Corner buttons.** Cancel is in the bottom-left corner and OK in the
  bottom-right corner on every page that has the pair (`EventForm`,
  `EventDetail` as Delete/Edit, `DatePage`, `TimePage`, the repeat-until page,
  `ConfirmPage` for deleting a single event, and the cancelable scope pages
  pushed by `ChoicePage`). The views have Today bottom-left and Add
  bottom-right. `ActionBar` and `BottomBar` anchor each button to its own
  corner (`cornerWidth` wide), clear of the left edge band; a lone button keeps
  its corner. On a round display the bar is `Dims.w(62)` wide and
  `bottomMargin` lifts it so the outer corners of both hit rectangles stay
  inside the circle. Host tests: `test_ok_and_cancel_sit_in_the_bottom_corners`
  and `test_taps_in_the_corners_hit_cancel_and_ok` (taps near the corners at
  four sizes; a tap in the left band hits nothing).
- **Navigation robustness.** A black page after rapid taps was traced to the
  stock `LayerStack`: `pop()` does not stop the 200 ms push
  slide. `main.qml` therefore never pops the root, never leaves the stack
  empty, ignores a push of a page that is already open or while a page is
  sliding, drops open requests that arrive during a slide, and checks that the
  page it is about to act on is the settled top page. "Sliding" is exact:
  `LayerStack { win: navWin }` is told when the slide ends (`animIndicators()`)
  and `pushPage` sets the flag before pushing; a geometry check is the second
  guard. Taps during a slide are dropped, not queued. The back swipe is
  LayerStack's own and ends in `pop()` inside a slide the app did not start
  with a tap, so it is repaired instead of guarded: `main.qml` watches
  `layersChanged` for a depth that falls while `sliding`, stops the push
  animation (found by its members in `LayerStack.data`, no qml-asteroid
  change), and puts `contentX` on the top page (`depth * width`, what `pop()`
  itself assigns). The same re-settle runs from `animIndicators()`, which also
  covers a swipe that began inside a slide and was cancelled (its state revert
  leaves `contentX` stale); it is skipped while the gesture area is in its
  `swipe` state and while the slide runs. Verified only against the stand-in
  `LayerStack`, whose `swipeBack()` and `cancelSwipe()` hooks mimic the two
  ends of the real swipe; the real `BorderGestureArea` is not on the host. Host
  tests: the deterministic navigation tests, the back-swipe tests and two
  seeded stress tests that tap every control in random order and assert stack
  depth, a visible page, no warnings and bounded item/`AgendaModel` counts.
  Upstream fix still worth asking for: `LayerStack.pop()` should call
  `pushAnim.stop()`.
- **Lazy loading and precompiled QML.** The first frame holds only the mode
  view: `ModeHost` loads a single mode view with `Loader.setSource`, and the
  form, detail, choice, confirm, date and time pages are created on first use
  (`pageComponent`/`pushPage`), as is the tap keyboard inside the form (a `Loader`
  that is inactive until the title is first tapped).
  `src/CMakeLists.txt` compiles the QML with `Qt5QuickCompiler`
  (`qtquick_compiler_add_resources`, falling back to `qt5_add_resources` as
  `bolide-settings` does); every file passes the Yocto `qmlcachegen`.
  Real launch time is not measured on the host. Startup audit: deferred are the
  views of the modes that are not shown, the form with its tap keyboard,
  the detail, choice, confirm, date and time
  pages, and the quick-title chips (they live in the form). Still created for
  the first frame, all cheap: the labels (about 50 `qsTrId` strings), four
  `ConfigurationValue`s, `CalendarStyle`, `CalendarData` with its `AgendaModel`
  and one `LayerStack` with one mode view. The calendar plugin opens the
  database on its own worker thread (queued init), not on the UI thread. What
  remains of the launch time (invoker start, library and plugin loading, the
  Wayland surface, the first frame) cannot be measured on the host. `main.cpp`
  is the `AsteroidApp::main()` sequence spelled out (the same as
  `bolide-fitness`), because the start-drag distance can only be set once the
  `QGuiApplication` exists.
- **No binding loops.** `tests/run.sh qml` fails on any Qt warning, including
  "Binding loop". A change handler must not change a property that a binding it
  is running inside depends on: views react to the store's `answered()` signal
  (never to a bound `loaded`), and `EventList.placing` keeps the model swap in
  `place()` from being taken for a scroll to the end.

## Left out on purpose (spec sections 9 and 10)

Reminders and notifications (phase 2), description/location, sync with the
smplOS calendar, multiple calendars, week/month grids, invitations.
