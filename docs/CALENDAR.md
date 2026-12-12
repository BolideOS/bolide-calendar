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
- **Nothing runs while idle.** There is no `Timer`, animation, `Behavior`,
  `Canvas`, polling or `Qt.callLater` in `src/*.qml` (`tests/run.sh lint` fails
  the build otherwise), and no imperative `.connect()` outside `main.qml`.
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
  display. The host tests lay out every page at 320 x 360 and 454 x 454 at the
  three text sizes and assert nothing leaves the display.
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
- **Title field hit area.** The stock `TextField` only takes a tap over its own
  text line, and ours is taller, so a `TapArea` (`titleHit`, z above the input)
  fills the whole box and focuses the input and shows the keyboard on a tap
  anywhere in it. It sits above the `TextInput`, so a tap places no cursor.
  It is unverified whether that changes the keyboard path on the real launch.
- **Keyboard hint and quick titles.** The stock `HandWritingKeyboard` shows,
  ~0.85 s after the tap, a dim overlay (z 99) with a lone check button and no
  words. While the input method is up (`Qt.inputMethod.visible`, mirrored in
  `EventForm.keyboardUp`) the form shows an opaque hint card above that overlay
  (z 100, `keyboardHint`: "Write the title with your finger, then tap the check mark",
  plus the title written so far). It has no tap areas, so it may sit in the
  edge band. For a title without writing, `EventForm` shows quick-title chips
  (Meeting, Call, Lunch, Workout, Birthday, Reminder; `pickTitle()`) between the
  field and the error line. Chips are `PillButton`s with the usual hit floor,
  start right of the left band, are hidden (never greyed) once a title is
  present, and are absent when editing an existing event. `PillButton.fitText`
  shrinks a label to its pill so a long word or translation cannot overflow
  (found at 454 x 454 extra-large with "Birthday"). Whether
  `Qt.inputMethod.visible` turns true on the watch, and how the card looks over
  the real panel, are not verified on the host.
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
  (`pageComponent`/`pushPage`), as is the handwriting keyboard inside the form.
  `src/CMakeLists.txt` compiles the QML with `Qt5QuickCompiler`
  (`qtquick_compiler_add_resources`, falling back to `qt5_add_resources` as
  `bolide-settings` does); every file passes the Yocto `qmlcachegen`.
  Real launch time is not measured on the host. Startup audit: deferred are the
  views of the modes that are not shown, the form with its handwriting keyboard
  (and the VirtualKeyboard import), the detail, choice, confirm, date and time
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
