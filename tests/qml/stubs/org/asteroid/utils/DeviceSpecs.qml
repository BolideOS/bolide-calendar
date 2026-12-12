pragma Singleton
import QtQuick 2.12

// Host test stand-in for the qml-asteroid DeviceSpecs singleton.
QtObject {
    property bool hasRoundScreen: false
    property int flatTireHeight: 0
    // A fraction of the display (the shell's BorderGestureArea takes
    // width * borderGestureWidth from every edge), 0.1 unless a machine sets it.
    property real borderGestureWidth: 0.1
}
