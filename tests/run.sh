#!/bin/sh
# Host-only test run for bolide-calendar: JS logic (node), a source lint for
# idle work and transparency, and the offscreen Qt Quick UI tests. Touches no
# device.
#
#   tests/run.sh            everything
#   tests/run.sh node       only the node logic tests
#   tests/run.sh lint       only the source lint
#   tests/run.sh qml        only the offscreen QML tests
set -eu

BASE=$(cd "$(dirname "$0")/.." && pwd)
REPO=$(cd "$BASE/.." && pwd)
UI=${BOLIDE_UI_DIR:-$REPO/meta-bolide/recipes-bolide/bolide-ui}
WHAT=${1:-all}

run_node() {
    TZ=Europe/Berlin node --test "$BASE/tests/calendar.test.js"
}

# No timers, animations or other idle work anywhere in the app, and no
# transparency: foreground is always fully opaque. The one Timer allowed is the
# Backspace repeat of TapKeyboard.qml, which runs only while the key is held
# (a literal `running: true` is forbidden below, so it must be bound).
run_lint() {
    bad=0
    if grep -nE '^\s*([A-Za-z]*Animation|Behavior|Transition|ParticleSystem|Canvas|ShaderEffect|WorkerScript)\b' \
        "$BASE"/src/*.qml; then
        echo "lint: forbidden idle-work element in src/*.qml" >&2
        bad=1
    fi
    if grep -nE '^\s*Timer\b' "$BASE"/src/*.qml | grep -v '/TapKeyboard\.qml:'; then
        echo "lint: Timer outside TapKeyboard.qml" >&2
        bad=1
    fi
    if [ "$(grep -cE '^\s*Timer\b' "$BASE/src/TapKeyboard.qml")" -gt 1 ]; then
        echo "lint: more than one Timer in TapKeyboard.qml" >&2
        bad=1
    fi
    # Signal connections are made declaratively (Connections, on<Signal>) so
    # they die with their item; only main.qml wires the pages it pushes.
    if grep -nE '\.(connect|disconnect)\(' "$BASE"/src/*.qml | grep -v '/main\.qml:'; then
        echo "lint: imperative signal connection outside main.qml" >&2
        bad=1
    fi
    if grep -nE 'running:\s*true|Qt\.callLater|setTimeout|setInterval|XMLHttpRequest' \
        "$BASE"/src/*.qml "$BASE"/src/*.js ||
        grep -nE '^[^/]*\beval\(' "$BASE"/src/*.qml "$BASE"/src/*.js; then
        echo "lint: forbidden construct in src" >&2
        bad=1
    fi
    if grep -nE '#[0-9A-Fa-f]{8}\b|\bopacity\b|Qt\.(rgba|alpha|tint)|transparent' \
        "$BASE"/src/*.qml; then
        echo "lint: transparent colour or opacity in src/*.qml" >&2
        bad=1
    fi
    [ "$bad" -eq 0 ] || exit 1
    echo "lint: ok"
}

run_qml() {
    command -v qmltestrunner >/dev/null 2>&1 ||
        { echo "qmltestrunner is required" >&2; exit 1; }
    [ -f "$UI/files/UiScale.qml" ] ||
        { echo "UiScale.qml not found under $UI (set BOLIDE_UI_DIR)" >&2; exit 1; }
    TMP=$(mktemp -d "${TMPDIR:-/tmp}/bolide-cal.XXXXXX")
    trap 'find "$TMP" -depth -delete' EXIT
    # The real, unmodified UiScale singleton and its Nemo mock.
    mkdir -p "$TMP/qml/org/bolide/ui"
    cp "$UI/files/qmldir" "$UI/files/UiScale.qml" "$TMP/qml/org/bolide/ui/"
    # QML reports binding loops, type errors and unassignable properties as
    # warnings (QWARN) and the test runner still passes, so any warning at all
    # fails the run: the suite is expected to be silent. The one exception is
    # Qt 5.15's deprecation notice for `Connections { onFoo: }`, the only
    # syntax the Qt 5.12 target understands.
    OUT="$TMP/qml-run.txt"
    status=0
    TZ=Europe/Berlin QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
    QML2_IMPORT_PATH="$TMP/qml:$UI/tests/mock-qml:$BASE/tests/qml/stubs" \
        qmltestrunner -input "$BASE/tests/qml/tst_calendar.qml" > "$OUT" 2>&1 || status=$?
    grep -v 'Implicitly defined onFoo properties in Connections' "$OUT" > "$OUT.shown" || true
    cat "$OUT.shown"
    if grep -E 'QWARN|Binding loop' "$OUT.shown" >&2; then
        echo "qml: the run printed warnings (binding loops count)" >&2
        status=1
    fi
    return "$status"
}

case "$WHAT" in
    node) run_node ;;
    lint) run_lint ;;
    qml) run_qml ;;
    all) run_node; run_lint; run_qml ;;
    *) echo "usage: $0 [all|node|lint|qml]" >&2; exit 2 ;;
esac
