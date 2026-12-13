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

// Top bar: the current mode as a wide button; tapping it opens the mode
// chooser. Day mode adds previous and next buttons in the two corners. The
// row sits below the shell's edge band, where taps never arrive; the band
// itself carries a plain caption. On a round display the corners are cut off,
// so a row with corner buttons moves down to where the display is wide enough.
Item {
    id: bar

    property var style
    property string modeName: ""
    property string caption: ""
    property color captionColor: style.textPast
    property bool showNav: false
    readonly property real rowWidth: showNav && style.round
        ? Math.max(style.barWidth, 3 * style.hitMin) : style.barWidth
    readonly property real rowTop: style.round
        ? Math.max(style.controlTop, style.chordTop(rowWidth) + 2) : style.controlTop
    signal clicked()
    signal previousClicked()
    signal nextClicked()

    height: rowTop + style.barHeight

    Label {
        objectName: "modeCaption"

        visible: bar.caption !== ""
        text: bar.caption
        color: bar.captionColor
        font.pixelSize: bar.style.fontSmall
        minimumPixelSize: bar.style.fontSmall * 0.6
        fontSizeMode: Text.Fit
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        width: bar.style.round ? bar.width * 0.4 : bar.width - 2 * bar.style.controlInset
        height: bar.style.edgeBand
        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
        }
    }

    Row {
        id: row

        width: bar.rowWidth
        height: bar.style.barHeight
        y: bar.rowTop
        x: bar.style.round ? (bar.width - width) / 2 : bar.width - width

        PillButton {
            objectName: "previousDay"

            visible: bar.showNav
            style: bar.style
            width: bar.showNav ? bar.style.hitMin : 0
            iconName: "ios-arrow-back"
            onClicked: bar.previousClicked()
        }

        PillButton {
            objectName: "modeButton"

            style: bar.style
            width: row.width - (bar.showNav ? 2 * bar.style.hitMin : 0)
            shapeWidth: width - 2 * bar.style.hitGap
            fitText: true
            text: bar.modeName
            // The dropdown arrow gives way to the label between the day
            // arrows, where the button is narrow.
            iconName: bar.showNav ? "" : "ios-arrow-dropdown"
            onClicked: bar.clicked()
        }

        PillButton {
            objectName: "nextDay"

            visible: bar.showNav
            style: bar.style
            width: bar.showNav ? bar.style.hitMin : 0
            iconName: "ios-arrow-forward"
            onClicked: bar.nextClicked()
        }
    }
}
