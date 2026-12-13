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

// A one-line Label that is only lineBox font sizes high. The font's own line
// is about 1.36 font sizes (Open Sans) but its glyphs span only about 1.0 (0.76
// above the baseline, 0.24 below), so stacked rows of big text lose a third of
// their height to empty leading. The text is centred in the shorter box, nudged
// up a little so that descenders (common) and accents on capitals (rare) both
// stay close to it. The stock Label clips to its box, which would cut them, so
// this one does not clip (a long text is elided or fitted to the width instead).
Label {
    property real lineBox: 1.05

    height: font.pixelSize * lineBox
    bottomPadding: font.pixelSize * 0.12
    verticalAlignment: Text.AlignVCenter
    clip: false
}
