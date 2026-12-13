# bolide-calendar

The BolideOS calendar app (AsteroidOS based), replacing the stock
`asteroid-calendar`. Three view modes, an add/edit form with recurrence and a
detail view with delete. Events are stored locally in the existing mkcal store
through `nemo-qml-plugin-calendar`; no second database is created.

> **Status: host-tested only.** Nothing here was built with BitBake, installed
> or run on a watch. See "Verified / not verified" at the end.

Design and contracts: `docs/CALENDAR.md` (data mapping, recurrence semantics,
dconf keys, the Today deep link, the memory and battery design) and the
approved spec `CALENDAR_SPEC.md` at the top of the tree.

## Using it

- **Up Next** (default): the next 7 days, grouped by day, events that already
  ended today are hidden.
- **List**: every day that has events, from two weeks back to two years ahead,
  loaded a month at a time while scrolling. The Today button jumps back.
- **Day**: one day as an hour grid with a week strip; swipe or use the arrows
  to change day, tap an empty hour to add an event there.
- The header button switches mode (the choice is saved). The same choice is in
  Settings -> Calendar, along with the first day of the week.
- **Add** (all modes): title, date, all day, start time, duration (15 min to
  3 h, default 30 min) and repeat (none, daily, weekly, every 2 weeks, monthly,
  yearly) with an optional end date.
- The title is typed on a real on-screen tap keyboard (`TapKeyboard.qml`) that
  takes the whole page: the text so far, with a caret, in a large field at the
  top, then QWERTY (a capital for the first letter, a Shift key), a "123" page
  with digits and symbols, space, backspace (hold to repeat) and an OK check.
  A pressed key turns the accent colour and a preview bubble shows it above the
  finger. The one-tap quick titles (Meeting, Call, ...) stay on the form.
- Text is about twice the size of the first version (see `docs/CALENDAR.md`,
  "Text size") and the rows keep their height: event and form rows are two
  tight lines (`TightLabel.qml`) and at most 10 % taller than before at the
  standard text size.
- Controls are large (at least about 24 % x 20 % of the shorter display side)
  and sit in the bottom corners: Today left and Add right in the views, Cancel
  left and OK right (Delete left and Edit right in the detail) on every form
  and confirmation page.
- Tap an event for its detail, then Edit or Delete. For a repeating event both
  ask first: this event only or all events.
- Tapping an event on the swipe-left Today page, or the Calendar glance, opens
  this app (on that event).

## Layout

```
src/
  main.qml           app root: settings, navigation, deep link, writes
  ModeHost.qml       one Loader for the three modes; refreshes the clock
  CalendarData.qml   the single AgendaModel and the capped entry snapshot
  CalendarLogic.js   pure logic (dates, grouping, windows, form, plugin write)
  UpNextView.qml  ListModeView.qml  DayView.qml  EventList.qml  EventRow.qml
  EventDetail.qml  EventForm.qml  FormRow.qml  ChoicePage.qml  ConfirmPage.qml
  DatePage.qml  TimePage.qml  WheelPicker.qml  ModeBar.qml  BottomBar.qml
  ActionBar.qml  PillButton.qml  TapArea.qml  DayHeader.qml  EmptyNote.qml
  TapKeyboard.qml  KeyArrow.qml     the title keyboard (reusable, see below)
  TightLabel.qml                    one-line Label with a tight, non-clipping box
  CalendarStyle.qml
  main.cpp, CMakeLists.txt, resources.qrc     as upstream asteroid-calendar
tests/
  calendar.test.js   node tests: CalendarLogic.js
  qml/               offscreen Qt Quick tests and the Nemo/Asteroid stubs
  run.sh             lint, node tests, QML tests
i18n/               desktop-entry name and strings (en_GB)
docs/CALENDAR.md    contracts and design
```

`CalendarLogic.js` is plain `.pragma library` JavaScript with no QML types, so
it is tested with node. The QML only renders and wires it.

## Zero background work

No `Timer`, animation, `Behavior`, canvas, shader, worker, network, polling or
`Qt.callLater` in `src/*.qml`, and no imperative `.connect()` outside
`main.qml`; `tests/run.sh lint` fails otherwise. The one exception is the
Backspace repeat in `TapKeyboard.qml`: a single `Timer` bound to
`running: visible && a backspace press is down`, so it exists only while that
key is held (the lint allows one `Timer`, in that file only, and still forbids
`running: true`). The clock is refreshed by a
binding on `Qt.application.state` when the app comes back to the foreground.
The app touches neither the display, the wake path, MCE nor powerd, and adds
nothing to the shell's startup path.

## Tests

```
tests/run.sh          # lint + node + QML (offscreen)
tests/run.sh node
tests/run.sh lint
tests/run.sh qml      # about 100 s
```

Needs `node` and Qt's `qmltestrunner` (Qt 5.15 on the host; the code sticks to
QtQuick 2.12). `QT_QPA_PLATFORM=offscreen`, the software backend and
`TZ=Europe/Berlin` are set by the script. `org.bolide.ui` is read from
`meta-bolide/recipes-bolide/bolide-ui` (override with `BOLIDE_UI_DIR`);
`org.asteroid.controls`, `org.asteroid.utils` and `org.nemomobile.calendar` are
stubbed under `tests/qml/stubs`. The Nemo stub records every write, so the
tests assert exactly which plugin calls a save or delete makes. The run fails on
any Qt warning (a "Binding loop" included); the Qt 5.15 "Implicitly defined
onFoo" deprecation lines from `Connections` are filtered, because the code
targets Qt 5.12. No browser.

Last run: node 37/37, QML 78/78 (76 tests), lint ok; `qmllint` and the Qt 5.15
`qmlcachegen` run clean over every `src/*.qml` (not part of `run.sh`).

## Integration (for the parent session)

Already done in `meta-bolide` and `bolide-shell`:

- recipe `meta-bolide/recipes-bolide/bolide-calendar/bolide-calendar_git.bb`
  (placeholder SRCREV, requires `../bolide-app.inc`);
- `asteroid-image.bbappend` installs `bolide-calendar` and removes
  `asteroid-calendar`; the stock adaptation (`asteroid-calendar_%.bbappend`,
  `asteroid-calendar-accessible-ui.patch`) and its row in
  `asteroid-app-coverage.txt` are gone (`test-asteroid-ui-scale.sh` counts 9);
- both `lipstick.conf` launcher orders name `bolide-calendar.desktop`;
- Calendar glance and Today tap resolve `bolide-calendar.desktop` (the glance
  used to launch nothing); Weather glance targets `asteroid-weather.desktop`;
- Settings -> Calendar (`bolide-shell/src/qml/settings/CalendarPage.qml`).

Still needed before a build: the repository is not published, so add

```
EXTERNALSRC:pn-bolide-calendar = "/mnt/code/sources/bolideos/bolide-calendar"
```

next to the other `EXTERNALSRC:pn-bolide-*` lines in
`asteroid/build/conf/local.conf`. Only `bolide-shell` is shipped in the image;
`bolide-launcher/` and `bolide-settings/` are stale copies that were left
untouched.

## Verified / not verified

Verified on the host (Qt 5.15 offscreen, software renderer, Nemo plugin
stubbed):

- logic: dates, DST, grouping, caps, windows, layout, form, plugin writes,
  deep-link parsing (node);
- the three modes, mode switch, Add/Edit/Delete including the recurrence scope
  pages, the deep link, layout at 320 x 360 and 454 x 454 at standard and
  extra-large text, no overflow, no timers while idle (the Backspace repeat runs
  only while the key is held), bounded List window, entry and block caps, no
  growth in live items or `AgendaModel`s across repeated mode switches, day
  navigation and page open/close;
- the tap keyboard: keys type letters, digits, symbols, space and backspace;
  Shift and the automatic capital; the typed title is shown live with a
  caret; every key lies outside the left/top 36 px band and inside the round
  display; a pressed key is highlighted and previewed; the keyboard is not built
  until the title is tapped and is destroyed with the form;
- the text sizes against the old ones, event and form rows against the
  "at most 10 % taller" bound with their glyph ink inside the row (Open Sans
  metrics) and clear of the neighbouring line, and long unbroken titles and
  locations in every view at four sizes.

Not verified:

- anything on a real watch: no BitBake build, install, touch, wake time or
  memory measurement; the Qt 5.12 runtime (the host runs Qt 5.15) and the
  Yocto `qmlcachegen` build;
- how the keyboard feels and how fast it answers under a real finger, and
  whether 24 px wide letter keys are comfortable;
- real Open Sans line heights (the host uses DejaVu, about 1.17 against about
  1.36), so vertical fit is checked with a conservative 1.4 line height;
- the real shell `BorderGestureArea` (the keys avoid the 36 px band by
  geometry only);
- the real `nemo-qml-plugin-calendar`, mkcal and `calendardataservice`
  (checked in source only), including the one blocking call in "This event
  only" on a series and monthly repeats on days 29 to 31;
- `Qt.application.state` changes across a real screen off/on;
- `Locale` day names and the 12/24 h key on the device.

## License

GPL-3.0-or-later (see `LICENSE`). `main.cpp`, the CMake files, the launcher
script and the desktop template derive from the upstream AsteroidOS app
template (as `bolide-calculator` does) and keep its copyright notices. No new third-party dependencies.
