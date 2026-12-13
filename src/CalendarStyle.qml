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
import org.asteroid.utils 1.0
import org.bolide.ui 1.0

// Every size, font and colour of the Calendar lives here so the look can be
// tuned in one place. One instance is created by main.qml and handed to the
// views. Sizes derive from the display and UiScale only. Colours are opaque:
// foreground is never faded, only backgrounds are tinted.
QtObject {
    readonly property bool round: DeviceSpecs.hasRoundScreen

    // Colours
    readonly property color text: "#FFFFFF"
    readonly property color textPast: "#BDB3A8"
    readonly property color accent: "#FFB74D"
    readonly property color danger: "#FF8A80"
    readonly property color rowFill: "#2E1C08"
    readonly property color rowFillActive: "#4A2C05"
    readonly property color barFill: "#1A0E03"
    readonly property color buttonFill: "#5B3A0E"
    readonly property color buttonFillPressed: "#7A4E12"
    readonly property color primaryFill: "#B36200"
    readonly property color primaryFillPressed: "#D17800"
    readonly property color dangerFill: "#7A1F18"
    readonly property color dangerFillPressed: "#9C2A21"
    readonly property color line: "#5A4120"
    readonly property color blockFill: "#8A5200"
    readonly property color blockPastFill: "#5A4A3A"
    readonly property color nowLine: "#FF5252"
    readonly property color fieldFill: "#FFFFFF"
    readonly property color fieldText: "#2B2C2E"
    readonly property color switchOff: "#6B5A45"
    readonly property color fieldHint: "#6F7072"

    // On-screen keyboard (TapKeyboard). A pressed key turns opaque amber and
    // is shown again, large and white, above the finger.
    readonly property color keyFill: "#5B3A0E"
    readonly property color keySpecialFill: "#3A2409"
    readonly property color keyPressed: "#FFB74D"
    readonly property color keyPressedText: "#2B2C2E"
    readonly property color keyPreviewFill: "#FFFFFF"
    readonly property color keyPreviewText: "#2B2C2E"

    // Fonts (UiScale applies the text-size setting). Roughly twice the first
    // version, which left most of every row empty: Title and Button are 2x,
    // the others as large as their rows allow (see docs/CALENDAR.md).
    //   fontButton  pills, chips, the mode button       (was 4.8 -> 9.6)
    //   fontTitle   one-line headlines: the title field, wheels, choices (6.5 -> 13)
    //   fontValue   text that may wrap to two lines     (6.5 -> 11.5)
    //   fontHeader  page headings                       (5.6 -> 9)
    //   fontTime    times, secondary lines              (5.2 -> 7.8)
    //   fontSmall   captions, hour labels, locations    (4.8 -> 7.2)
    // The text-size setting scales the fonts below, but only up to 1.25x:
    // they are already about twice the first version, and the extra-large
    // setting's 1.5x on top would not fit any row. Large and extra-large
    // therefore look the same.
    readonly property real textScale: Math.min(UiScale.textPx(100) / 100, 1.25)
    readonly property real fontButton: Dims.l(9.6) * textScale
    readonly property real fontTitle: Dims.l(13) * textScale
    readonly property real fontValue: Dims.l(11.5) * textScale
    readonly property real fontTime: Dims.l(7.8) * textScale
    readonly property real fontSmall: Dims.l(7.2) * textScale
    readonly property real fontHeader: Dims.l(9) * textScale
    readonly property real fontWheel: Dims.l(13) * textScale

    // Round displays clip the corners, so lists keep a wider side inset.
    readonly property real inset: round ? Dims.w(13) : Dims.w(4)
    readonly property real barMargin: Dims.h(round ? 8 : 1.5)

    // The shell's BorderGestureArea sits over every app and takes any touch
    // that starts within this distance of the top or left edge (swipe down
    // closes, swipe right minimises), so a control there never sees a tap.
    // Controls start below controlTop and small ones right of controlInset;
    // text, which cannot be tapped, may sit in the band.
    readonly property real edgeBand: Math.max(Dims.w(100), Dims.h(100)) * DeviceSpecs.borderGestureWidth
    readonly property real controlTop: Math.max(barMargin, edgeBand + 2)
    readonly property real controlInset: Math.max(inset, edgeBand + 2)
    readonly property real shortSide: Math.min(Dims.w(100), Dims.h(100))

    // Touch targets. A thumb on a wrist is imprecise, so every control has a
    // hit area of at least hitMin x hitBar (77 x 64 px on a 320 px panel, twice
    // the old 36 x 32 pills). They follow the shorter display side and grow
    // with the control size setting, never shrink. Wide bars and rows only
    // need the bar height: a row spanning the display is easy to land on.
    readonly property real hitMin: Math.max(Math.round(shortSide * 0.24), UiScale.controlPx(Math.round(shortSide * 0.24)))
    readonly property real hitBar: Math.max(Math.round(shortSide * 0.20), UiScale.controlPx(Math.round(shortSide * 0.20)))
    readonly property real hitGap: Dims.h(1.5)
    // Finger wobble a tap may have before it counts as a drag (TapArea).
    readonly property real tapSlop: Math.round(shortSide * 0.07)

    // A drawn pill sits inside its hit area, which reaches hitGap beyond it.
    readonly property real pillHeight: Math.max(hitBar - 2 * hitGap, fontButton * 1.5)
    // Labels run nearly edge to edge: the pill is rounded, so a small inset
    // is enough.
    readonly property real pillPadding: Dims.l(1.5)
    readonly property real barHeight: pillHeight + 2 * hitGap
    readonly property real topBarHeight: controlTop + barHeight
    // Gap under a bottom bar. On a round display the bar's lower corners must
    // stay inside the circle, so the gap grows when the bar is wide.
    readonly property real bottomMargin: round ? Math.max(barMargin, chordDepth(barWidth / 2 + 2)) : barMargin
    readonly property real bottomBarHeight: bottomMargin + barHeight
    // Width of a bottom bar: everything right of the band on a square panel,
    // a centred chord on a round one, where the corners are cut off.
    readonly property real barWidth: Math.max(round ? Dims.w(62) : Dims.w(100) - controlInset, 2 * hitMin)
    // The buttons of a bar sit in its two outer corners with a gap between
    // them (cancel left, confirm right), so a thumb never has to pick one of
    // two neighbours. Each is at least hitMin wide and at most 42% of the bar.
    readonly property real cornerWidth: Math.max(hitMin, Math.round(barWidth * 0.42))
    // Where a centred row of the given width first fits inside a round
    // display (its top edge is the widest-needed point).
    function chordTop(rowWidth) {
        return chordDepth(rowWidth / 2)
    }
    // Distance from the circle's edge (top or bottom) to where its half-width
    // reaches the given value.
    function chordDepth(half) {
        var r = Dims.w(100) / 2
        var h = Math.min(half, r)
        return r - Math.sqrt(r * r - h * h)
    }
    readonly property real rowGap: Dims.h(0.8)
    // Space above and below the text of a row, and beside it
    readonly property real rowPadding: Dims.l(0.7)
    // A long event title shrinks to this share of fontValue before it is elided
    readonly property real minTitleScale: 0.72
    readonly property real rowInset: Dims.l(2.2)
    readonly property real rowRadius: Dims.l(3)
    readonly property real markerWidth: Math.max(4, Dims.l(1.2))
    readonly property real headerHeight: Math.max(fontHeader * 1.5, UiScale.controlPx(Dims.l(8)))
    readonly property real iconSize: Math.max(24, Dims.l(6))

    // Day timeline
    readonly property real hourHeight: Math.max(Dims.h(15), fontSmall * 2.2)
    readonly property real hourLabelWidth: fontSmall * 3
    readonly property real stripHeight: Math.max(fontSmall * 1.45, Dims.l(8))
    readonly property real chipHeight: fontSmall * 1.5

    // Wheels
    readonly property real wheelItemHeight: Math.max(fontWheel * 1.45, UiScale.controlPx(Dims.l(10)))
    readonly property real wheelHeight: wheelItemHeight * 3

    // Form
    readonly property real fieldHeight: Math.max(UiScale.controlPx(Dims.l(11)), fontTitle * 1.5)
    readonly property real formRowPadding: Dims.l(0.8)
    readonly property real switchWidth: Math.max(UiScale.controlPx(Dims.l(14)), 56)
    readonly property real switchHeight: switchWidth * 0.55
}
