/*
 * Copyright (C) 2017 - Florent Revest <revestflo@gmail.com>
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

#include <asteroidapp.h>

#include <QGuiApplication>
#include <QQuickView>
#include <QScopedPointer>
#include <QScreen>
#include <QStyleHints>
#include <QUrl>
#include <QtGlobal>

// The same sequence as AsteroidApp::main(), with one addition: a thumb moves
// 10-15 px during a tap, and a list or a scrolling form takes the press from a
// control once the finger has moved Qt's start-drag distance (10 px by
// default), which cancels the tap. So the distance is raised to 5.5% of the
// shorter display side, clamped to 16-20 px: below the 36 px edge band, and
// well inside the half height of the smallest hit area.
int main(int argc, char *argv[])
{
    QScopedPointer<QGuiApplication> app(AsteroidApp::application(argc, argv));
    const QSize screen = app->primaryScreen()->size();
    app->styleHints()->setStartDragDistance(
        qBound(16, qRound(qMin(screen.width(), screen.height()) * 0.055), 20));

    QScopedPointer<QQuickView> view(AsteroidApp::createView());
    view->setSource(QUrl(QStringLiteral("qrc:/main.qml")));
    view->resize(screen);
    view->show();
    return app->exec();
}
