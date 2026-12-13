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

import QtQuick 2.12
import org.asteroid.controls 1.0

// A full-page tap keyboard for short single-line text. Self-contained: it
// needs only a `style` (see below) and the Label and Icon of qml-asteroid, so
// any other app can reuse it together with KeyArrow.qml.
//
//   TapKeyboard {
//       anchors.fill: parent        // the whole display, edge to edge
//       style: myStyle
//       placeholder: "Title"
//       onTextChanged: ...          // live, after every key
//       onAccepted: ...             // the check key: close the keyboard
//       Component.onCompleted: begin("existing text")
//   }
//
// The top of the page is the typed text with a caret, in a large field, and
// below it four rows of keys: QWERTY (lower case, a capital for the first
// letter and after ". ", a Shift key), digits and symbols, space, Backspace
// and an OK check. It reacts to the finger immediately: no recognition, no
// animation. The key under the finger is shown opaque in the accent colour and
// again as a large preview bubble above it, because the finger hides the key.
// A key is typed when the finger lifts, over the key it is on, so a slip is
// corrected by sliding before letting go. Holding Backspace repeats it. The
// only timer is that repeat; it exists only while Backspace is held down.
//
// Geometry: the shell takes touches in a band along the left and top edge, so
// no key starts left of `safeLeft` or above `safeTop`; the text field is
// display-only and may use the band. On a round display every row is cut to
// the circle: its corners stay inside it. Keys fill what is left, and a press
// in the gap between two keys goes to the nearest one.
//
// `style` supplies: round, controlInset, controlTop, fontTitle and the
// colours text, accent, primaryFill, fieldFill, fieldText, fieldHint, keyFill,
// keySpecialFill, keyPressed, keyPressedText, keyPreviewFill, keyPreviewText.
Item {
    id: board

    objectName: "tapKeyboard"

    property var style
    // The text being typed. Assign it only through begin(), so that edits made
    // here are not overwritten by a binding.
    property string text: ""
    // Shown, grey, while the text is empty
    property string placeholder: ""
    property int maxLength: 120
    property bool round: style.round
    property real safeLeft: style.controlInset
    property real safeTop: style.controlTop
    // Whether the next letter is a capital (Shift, first letter, after ". ")
    property bool upper: true
    // The digits and symbols page instead of the letters
    property bool symbols: false

    // The key under the finger, an index into layout.keys, or -1
    property int pressedIndex: -1
    // Backspace has already repeated while this press lasted
    property bool repeated: false

    signal accepted()

    readonly property var letterRows: ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
    readonly property var symbolRows: ["1234567890", "-/:;()&@\"", ".,?!'%+#"]

    readonly property var layout: build(width, height, symbols, safeLeft, safeTop, round)
    readonly property var keys: layout.keys
    readonly property string pressedKind: keyKind(pressedIndex)
    readonly property var backKey: keyOfKind("back")
    readonly property var shiftKey: keyOfKind("shift")
    readonly property var spaceKey: keyOfKind("space")
    readonly property var okKey: keyOfKind("ok")

    // Start a new line of text.
    function begin(initial) {
        pressedIndex = -1
        repeated = false
        symbols = false
        text = initial
        upper = autoUpper()
    }

    function autoUpper() {
        return text === "" || /[.!?] $/.test(text)
    }

    function shown(key) {
        return key.kind === "char" && !symbols && upper ? key.label.toUpperCase() : key.label
    }

    function keyKind(index) {
        return index >= 0 && index < keys.length ? keys[index].kind : ""
    }

    function keyOfKind(kind) {
        for (var i = 0; i < keys.length; ++i) {
            if (keys[i].kind === kind)
                return keys[i]
        }
        return null
    }

    // The key at a point, a press between keys going to the nearest one.
    function keyAt(x, y) {
        var slack = layout.gap / 2
        for (var i = 0; i < keys.length; ++i) {
            var k = keys[i]
            if (x >= k.x - slack && x <= k.x + k.w + slack && y >= k.y - slack && y <= k.y + k.h + slack)
                return i
        }
        return -1
    }

    function erase() {
        if (text.length === 0)
            return
        text = text.slice(0, -1)
        if (text === "")
            upper = true
    }

    function type(key) {
        if (key.kind === "char") {
            if (text.length < maxLength)
                text = text + shown(key)
            if (!symbols)
                upper = false
        } else if (key.kind === "space") {
            if (text !== "" && text.charAt(text.length - 1) !== " " && text.length < maxLength) {
                text = text + " "
                upper = !symbols && autoUpper()
            }
        } else if (key.kind === "back") {
            erase()
        } else if (key.kind === "shift") {
            upper = !upper
        } else if (key.kind === "page") {
            symbols = !symbols
            if (!symbols)
                upper = autoUpper()
        } else if (key.kind === "ok") {
            accepted()
        }
    }

    function rowSpecs(sym) {
        var rows = sym ? symbolRows : letterRows
        var out = []
        for (var r = 0; r < 3; ++r) {
            var row = []
            for (var i = 0; i < rows[r].length; ++i)
                row.push({ kind: "char", id: rows[r].charAt(i), label: rows[r].charAt(i), units: 1 })
            out.push(row)
        }
        out[2].push({ kind: "back", id: "back", label: "", units: sym ? 2 : 1.5 })
        if (!sym)
            out[2].unshift({ kind: "shift", id: "shift", label: "", units: 1.5 })
        out.push([
            { kind: "page", id: "page", label: sym ? "ABC" : "123", units: 2.5 },
            { kind: "space", id: "space", label: "", units: 5 },
            { kind: "ok", id: "ok", label: "", units: 2.5 }
        ])
        return out
    }

    // Everything the keyboard draws, from the size alone: the text field and
    // four rows of keys, each cut to the display and kept out of the left band.
    function build(w, h, sym, left, safeTop, isRound) {
        var out = { keys: [], font: 10, gap: 2, edge: 2, field: { x: 0, y: 0, w: 0, h: 0 } }
        if (w <= 0 || h <= 0)
            return out
        var edge = Math.max(2, Math.round(w * 0.012))
        var gap = Math.max(2, Math.round(w * 0.009))
        var rad = Math.min(w, h) / 2
        out.gap = gap
        out.edge = edge

        // Horizontal room for a box spanning y1..y2, right of `from`
        function room(y1, y2, from) {
            if (!isRound)
                return { l: from, r: w - edge }
            var dy = Math.max(Math.abs(y1 - h / 2), Math.abs(y2 - h / 2))
            var half = Math.sqrt(Math.max(0, rad * rad - dy * dy)) - edge
            return { l: Math.max(from, w / 2 - half), r: w / 2 + half }
        }
        function chord(half) {
            return Math.sqrt(Math.max(0, rad * rad - half * half))
        }

        // The field needs a chord of 60% of the width, the bottom row 50%
        var top = isRound ? h / 2 - chord(w * 0.3) : edge
        var bottom = isRound ? h / 2 + chord(w * 0.25) : h - edge
        var fieldH = Math.round((bottom - top) * 0.16)
        var rowsTop = Math.max(top + fieldH + gap, safeTop)
        var keyH = Math.floor((bottom - rowsTop - 3 * gap) / 4)
        var fr = room(top, top + fieldH, edge)
        out.field = { x: Math.ceil(fr.l), y: Math.round(top), w: Math.floor(fr.r) - Math.ceil(fr.l), h: fieldH }

        var specs = rowSpecs(sym)
        var narrowest = w
        for (var r = 0; r < 4; ++r) {
            var y = Math.round(rowsTop + r * (keyH + gap))
            var sp = room(y, y + keyH, left)
            var row = specs[r]
            var units = 0
            for (var i = 0; i < row.length; ++i)
                units += row[i].units
            var unit = (sp.r - sp.l - (row.length - 1) * gap) / units
            var x = sp.l
            for (var j = 0; j < row.length; ++j) {
                var kw = row[j].units * unit
                var kx = Math.ceil(x)
                var key = { kind: row[j].kind, id: row[j].id, label: row[j].label, row: r,
                            x: kx, y: y, w: Math.floor(x + kw) - kx, h: keyH }
                if (key.kind === "char")
                    narrowest = Math.min(narrowest, key.w)
                out.keys.push(key)
                x += kw + gap
            }
        }
        out.font = Math.max(10, Math.floor(Math.min(style.fontTitle, keyH * 0.5, narrowest * 0.95)))
        return out
    }

    // The preview bubble for a key: above it, over the row above or the
    // field, and inside the display.
    function previewBox(key) {
        var edge = layout.edge
        var gap = layout.gap
        var bh = Math.floor(Math.max(Math.min(key.h * 0.95, key.y - 2 * gap), key.h * 0.6))
        var bw = Math.floor(Math.max(key.w * 1.5, bh * 0.8))
        var by = Math.max(2, key.y - bh - gap)
        var l = edge
        var r = width - edge
        if (round) {
            var dy = Math.max(Math.abs(by - height / 2), Math.abs(by + bh - height / 2))
            var half = Math.sqrt(Math.max(0, width * width / 4 - dy * dy)) - edge
            l = Math.max(edge, width / 2 - half)
            r = width / 2 + half
        }
        var bx = Math.max(l, Math.min(key.x + (key.w - bw) / 2, r - bw))
        return { x: Math.floor(bx), y: by, w: bw, h: bh }
    }

    // The text typed so far, large, with a caret
    Rectangle {
        id: field

        objectName: "keyboardField"

        x: board.layout.field.x
        y: board.layout.field.y
        width: board.layout.field.w
        height: board.layout.field.h
        radius: board.style.rowRadius
        color: board.style.fieldFill

        readonly property real pad: Math.round(height * 0.2)
        readonly property real fontPx: Math.floor(Math.min(height * 0.62, board.style.fontTitle))
        readonly property real caretWidth: Math.max(2, Math.round(fontPx * 0.09))

        Label {
            id: typed

            objectName: "typedText"

            x: field.pad
            width: field.width - 2 * field.pad - field.caretWidth - 2
            height: parent.height
            text: board.text
            color: board.style.fieldText
            font.pixelSize: field.fontPx
            elide: Text.ElideLeft
            verticalAlignment: Text.AlignVCenter
        }

        Label {
            objectName: "typedPlaceholder"

            visible: board.text === ""
            x: field.pad + field.caretWidth + 4
            width: field.width - 2 * field.pad - field.caretWidth - 6
            height: parent.height
            text: board.placeholder
            color: board.style.fieldHint
            font.pixelSize: field.fontPx
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
        }

        // A steady caret: blinking would need a timer running while idle.
        Rectangle {
            objectName: "caret"

            x: typed.x + Math.min(typed.contentWidth, typed.width) + 2
            y: (field.height - height) / 2
            width: field.caretWidth
            height: Math.round(field.fontPx * 1.15)
            color: board.style.accent
        }
    }

    Repeater {
        model: board.keys

        Rectangle {
            readonly property bool pressed: index === board.pressedIndex

            objectName: "key_" + modelData.id
            x: modelData.x
            y: modelData.y
            width: modelData.w
            height: modelData.h
            radius: Math.round(Math.min(width, height) * 0.16)
            color: pressed ? board.style.keyPressed
                : (modelData.kind === "ok" || (modelData.kind === "shift" && board.upper) ? board.style.primaryFill
                : (modelData.kind === "char" || modelData.kind === "space" ? board.style.keyFill
                : board.style.keySpecialFill))

            Label {
                anchors.centerIn: parent
                visible: modelData.kind === "char" || modelData.kind === "page"
                text: board.shown(modelData)
                color: parent.pressed ? board.style.keyPressedText : board.style.text
                font.pixelSize: modelData.kind === "page" ? Math.round(board.layout.font * 0.8) : board.layout.font
                elide: Text.ElideNone
            }
        }
    }

    // Glyphs of the keys that carry a symbol instead of a letter
    KeyArrow {
        objectName: "backGlyph"

        visible: board.backKey !== null
        width: board.backKey ? Math.round(Math.min(board.backKey.w, board.backKey.h) * 0.5) : 0
        x: board.backKey ? board.backKey.x + (board.backKey.w - width) / 2 : 0
        y: board.backKey ? board.backKey.y + (board.backKey.h - height) / 2 : 0
        color: board.pressedKind === "back" ? board.style.keyPressedText : board.style.text
    }

    KeyArrow {
        objectName: "shiftGlyph"

        visible: board.shiftKey !== null
        rotation: 90
        width: board.shiftKey ? Math.round(Math.min(board.shiftKey.w, board.shiftKey.h) * 0.5) : 0
        x: board.shiftKey ? board.shiftKey.x + (board.shiftKey.w - width) / 2 : 0
        y: board.shiftKey ? board.shiftKey.y + (board.shiftKey.h - height) / 2 : 0
        color: board.pressedKind === "shift" ? board.style.keyPressedText : board.style.text
    }

    Rectangle {
        objectName: "spaceGlyph"

        visible: board.spaceKey !== null
        width: board.spaceKey ? Math.round(board.spaceKey.w * 0.4) : 0
        height: Math.max(3, Math.round(board.layout.font * 0.12))
        radius: height / 2
        x: board.spaceKey ? board.spaceKey.x + (board.spaceKey.w - width) / 2 : 0
        y: board.spaceKey ? board.spaceKey.y + (board.spaceKey.h - height) / 2 : 0
        color: board.pressedKind === "space" ? board.style.keyPressedText : board.style.text
    }

    Icon {
        objectName: "okGlyph"

        visible: board.okKey !== null
        name: "ios-checkmark"
        width: board.okKey ? Math.round(Math.min(board.okKey.w, board.okKey.h) * 0.7) : 0
        height: width
        x: board.okKey ? board.okKey.x + (board.okKey.w - width) / 2 : 0
        y: board.okKey ? board.okKey.y + (board.okKey.h - height) / 2 : 0
        color: board.pressedKind === "ok" ? board.style.keyPressedText : board.style.text
    }

    // The finger hides the key, so the character that will be typed is shown
    // above it. Letters and digits only.
    Rectangle {
        id: preview

        objectName: "keyPreview"

        readonly property var key: board.pressedIndex >= 0 && board.pressedIndex < board.keys.length
            ? board.keys[board.pressedIndex] : null
        readonly property var box: key ? board.previewBox(key) : ({ x: 0, y: 0, w: 0, h: 0 })

        visible: key !== null && key.kind === "char"
        x: box.x
        y: box.y
        width: box.w
        height: box.h
        radius: Math.round(Math.min(width, height) * 0.2)
        color: board.style.keyPreviewFill
        border.color: board.style.accent
        border.width: Math.max(2, Math.round(height * 0.04))

        Label {
            anchors.centerIn: parent
            text: preview.key ? board.shown(preview.key) : ""
            color: board.style.keyPreviewText
            font.pixelSize: Math.round(preview.height * 0.62)
            elide: Text.ElideNone
        }
    }

    // Backspace held down deletes again after a short pause. This is the only
    // timer in the app: it runs while Backspace is under the finger and stops
    // the moment it lifts, slides away or the page closes.
    Timer {
        id: repeatTimer

        objectName: "repeatTimer"

        interval: 400
        repeat: true
        running: board.visible && board.pressedKind === "back"
        onTriggered: {
            board.erase()
            board.repeated = true
            interval = 70
        }
        onRunningChanged: {
            if (!running)
                interval = 400
        }
    }

    MouseArea {
        objectName: "keyboardTouch"

        anchors.fill: parent
        preventStealing: true
        onPressed: {
            board.repeated = false
            board.pressedIndex = board.keyAt(mouse.x, mouse.y)
        }
        onPositionChanged: {
            var index = board.keyAt(mouse.x, mouse.y)
            if (index !== board.pressedIndex) {
                board.pressedIndex = index
                board.repeated = false
            }
        }
        onReleased: {
            var index = board.pressedIndex
            board.pressedIndex = -1
            if (index >= 0 && !board.repeated)
                board.type(board.keys[index])
        }
        onCanceled: board.pressedIndex = -1
    }
}
