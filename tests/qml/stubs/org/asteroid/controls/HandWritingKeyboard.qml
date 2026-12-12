import QtQuick 2.12

// Host test stand-in: the real keyboard only appears while a text field has
// focus; here it is inert and records that it was instantiated.
Item {
    objectName: "keyboard"
}
