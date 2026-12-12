import QtQuick 2.12

// Host test stand-in for qml-asteroid's TextField: white field, dark text,
// the same property names (previewText, text, fontPixelSize) and the same
// implicit height rule as the real TextBase.
FocusScope {
    id: field

    property alias text: input.text
    property alias color: input.color
    property string previewText: ""
    property int fontPixelSize: 32

    implicitHeight: input.height + 12

    Rectangle {
        anchors.fill: parent
        radius: 5
        color: "#FFFFFF"
    }

    Text {
        y: 8
        anchors { left: parent.left; right: parent.right; margins: 12 }
        visible: !input.activeFocus && input.text.length === 0
        text: field.previewText
        color: "#a0a1a2"
        font.pixelSize: 28
    }

    TextInput {
        id: input

        objectName: "input"
        focus: true
        x: 12
        y: 6
        width: field.width - 24
        color: "#2B2C2E"
        font.pixelSize: field.fontPixelSize
    }
}
