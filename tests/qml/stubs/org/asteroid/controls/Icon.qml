import QtQuick 2.12

// Host test stand-in for qml-asteroid's Icon: a plain square carrying the
// icon name and colour so tests can read them.
Item {
    property string name: ""
    property color color: "white"

    Rectangle {
        anchors.fill: parent
        anchors.margins: parent.width * 0.2
        radius: width / 2
        color: parent.color
    }
}
