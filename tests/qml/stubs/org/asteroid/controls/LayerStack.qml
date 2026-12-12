import QtQuick 2.12

// Host test stand-in for qml-asteroid's LayerStack with the same contract as
// the real one (push injects width, height, depth, x, y, clip and pop; pop
// destroys the given layer). By default there is no slide animation and the
// pages are stacked.
//
// Setting `animated` mimics the real stack's mechanics: the pages sit side by
// side in a Row, a push starts a 200 ms slide of `contentX` to the new last
// page (a second start while one runs is ignored, and `to` is read when it
// starts), and pop moves `contentX` at once without stopping a slide that is
// still running. That is what strands the view past the last page when a page
// is popped while the previous push is still sliding.
//
// Like the real stack it tells `win` when a slide has finished
// (win.animIndicators(), after the animation) and on every pop. Without an
// animation the slide is over inside push() itself.
//
// As in the real stack the pages sit in a Row inside a Flickable named
// contentArea, whose contentX the push animation drives, and the animation is
// a direct, unnamed member. The left-edge back swipe has two ends here:
// `swipeBack()` finishes it in pop(currentLayer) and `cancelSwipe()` finishes
// a cancelled one, neither stopping a running slide.
Item {
    id: stack

    objectName: "LayerStack"
    anchors.fill: parent

    property var firstPage
    property var layers: []
    property var currentLayer: layers.length > 0 ? layers[layers.length - 1] : null
    property var firstPageItem
    property QtObject win: null
    property bool animated: false
    property alias contentX: contentArea.contentX
    readonly property Item pageHost: animated ? strip : flat
    readonly property bool sliding: pushAnim.running

    Item {
        id: flat

        width: stack.width
        height: stack.height
    }

    Flickable {
        id: contentArea

        anchors.fill: parent
        interactive: false

        Row { id: strip }
    }

    SequentialAnimation {
        id: pushAnim

        NumberAnimation {
            id: pushAnimX

            target: contentArea
            property: "contentX"
            duration: 200
            easing.type: Easing.OutQuint
        }

        ScriptAction {
            script: stack.slideEnded()
        }
    }

    onAnimatedChanged: {
        if (animated && firstPageItem)
            firstPageItem.parent = strip
    }

    onFirstPageChanged: {
        if (typeof firstPage === "undefined" || firstPage.status !== Component.Ready)
            return
        if (firstPageItem)
            firstPageItem.destroy()
        firstPageItem = firstPage.createObject(pageHost, {
            width: Qt.binding(function () { return stack.width }),
            height: Qt.binding(function () { return stack.height }),
            x: 0,
            y: 0,
            clip: true
        })
    }

    function slideEnded() {
        if (win !== null)
            win.animIndicators()
    }

    function push(component, params) {
        if (component.status !== Component.Ready)
            return null
        if (typeof params === "undefined")
            params = {}
        params["width"] = Qt.binding(function () { return stack.width })
        params["height"] = Qt.binding(function () { return stack.height })
        params["depth"] = layers.length + 1
        params["x"] = animated ? params["depth"] * stack.width : 0
        params["y"] = 0
        params["clip"] = true
        params["pop"] = function () { stack.pop(stack.currentLayer) }
        var layer = component.createObject(pageHost, params)
        layers.push(layer)
        if (win !== null)
            win.setOverridesSystemGestures(layers.length > 0)
        if (animated) {
            pushAnimX.to = layers.length * stack.width
            pushAnim.start()
        }
        layersChanged()
        if (!animated)
            slideEnded()
        return layer
    }

    function pop(layer) {
        if (!animated)
            layer.visible = false
        layer.destroy()
        layers.pop()
        if (animated)
            contentX = layers.length * stack.width
        if (win !== null)
            win.setOverridesSystemGestures(layers.length > 0)
        layersChanged()
        if (win !== null)
            win.animIndicators()
    }

    function swipeBack() {
        if (layers.length > 0)
            pop(currentLayer)
    }

    // A cancelled swipe: the swipe state's revert puts contentX back to the
    // value it had when the swipe began, which is a stale one when the swipe
    // began inside a slide, and then the cancel animation tells the window.
    function cancelSwipe(contentXBefore) {
        contentX = contentXBefore
        if (win !== null)
            win.animIndicators()
    }
}
