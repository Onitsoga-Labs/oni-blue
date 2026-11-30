import QtQuick

// The Done screen's "take out the stick" picture (installer/shell.qml): a laptop seen
// from the side and a USB stick that slides out of its port, over and over, with an
// arrow showing the way. done: the stick is out; it stays out and a check mark shows.
// Plain shapes in the installer's colors, so it's sharp at any size.
Item {
    id: u
    property bool done: false
    property color night: "#0A1020"
    property color panel2: "#17213A"
    property color line: "#25314F"
    property color cream: "#F3ECE0"
    property color muted: "#A9B0C2"
    property color blue: "#4F8DF5"
    implicitWidth: 380; implicitHeight: 150

    readonly property real travel: 78     // how far the stick slides out
    property real out: 0                  // 0 plugged in … travel out
    property real stickOpacity: 1

    // The laptop, from the side: an open lid leaning back, and the base
    Rectangle {
        id: base
        x: 24; y: 104; width: 206; height: 24; radius: 8
        color: u.panel2; border.color: u.line; border.width: 2
        z: 2
        // The port on its right edge
        Rectangle {
            anchors { right: parent.right; rightMargin: -1; verticalCenter: parent.verticalCenter }
            width: 5; height: 12; radius: 1.5
            color: u.night
        }
    }
    Rectangle {
        // The lid: hinged at the base's back corner, leaning back a little
        x: base.x + 2; y: base.y - height + 6
        width: 10; height: 98; radius: 5
        transformOrigin: Item.Bottom; rotation: -12
        color: u.panel2; border.color: u.line; border.width: 2
        z: 1
    }

    // The stick: its plug goes into the port (hidden under the base while it's in)
    Item {
        id: stick
        x: base.x + base.width - 20 + u.out
        y: base.y + 1
        width: 20 + 70; height: 22
        opacity: u.stickOpacity
        z: 1
        Rectangle {   // the metal plug
            x: 0; y: 5; width: 22; height: 12; radius: 2
            color: u.muted
            Rectangle { x: 6; y: 3; width: 4; height: 3; color: u.panel2 }
            Rectangle { x: 13; y: 3; width: 4; height: 3; color: u.panel2 }
        }
        Rectangle {   // the body
            x: 20; y: 0; width: 70; height: 22; radius: 7
            color: u.blue
            // A light that blinks while it's in, like a real stick
            Rectangle {
                x: 9; anchors.verticalCenter: parent.verticalCenter
                width: 5; height: 5; radius: 2.5
                color: u.cream
                opacity: u.out < 1 && !u.done ? led.value : 0.35
                QtObject { id: led; property real value: 1 }
                SequentialAnimation {
                    running: !u.done; loops: Animation.Infinite
                    NumberAnimation { target: led; property: "value"; to: 0.25; duration: 420 }
                    NumberAnimation { target: led; property: "value"; to: 1; duration: 420 }
                }
            }
            // The key-ring hole at its end
            Rectangle {
                anchors { right: parent.right; rightMargin: 7; verticalCenter: parent.verticalCenter }
                width: 7; height: 7; radius: 3.5
                color: u.night
            }
        }
    }

    // The way out: an arrow that nudges right while the stick waits to be taken out
    Text {
        id: arrow
        visible: !u.done
        x: base.x + base.width + 18 + nudge; y: base.y - 38
        property real nudge: 0
        text: "→"
        color: u.cream; opacity: 0.85
        font.family: "Inter"; font.pixelSize: 30; font.weight: Font.DemiBold
        SequentialAnimation on nudge {
            running: !u.done; loops: Animation.Infinite
            NumberAnimation { to: 14; duration: 650; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0; duration: 650; easing.type: Easing.InOutSine }
        }
    }

    // Out it comes: slide, hold, fade, back in, again
    SequentialAnimation {
        id: loop
        running: !u.done; loops: Animation.Infinite
        PauseAnimation { duration: 700 }
        NumberAnimation { target: u; property: "out"; to: u.travel; duration: 900; easing.type: Easing.InOutCubic }
        PauseAnimation { duration: 900 }
        NumberAnimation { target: u; property: "stickOpacity"; to: 0; duration: 280 }
        PropertyAction { target: u; property: "out"; value: 0 }
        NumberAnimation { target: u; property: "stickOpacity"; to: 1; duration: 320 }
    }

    // Done: the stick is out for good, and a check mark says so
    onDoneChanged: if (done) { loop.stop(); outAnim.start() }
    ParallelAnimation {
        id: outAnim
        NumberAnimation { target: u; property: "out"; to: u.travel; duration: 500; easing.type: Easing.OutCubic }
        NumberAnimation { target: u; property: "stickOpacity"; to: 1; duration: 200 }
    }
    Rectangle {
        x: base.x + base.width + 14; y: base.y - 46
        width: 34; height: 34; radius: 17
        color: u.blue
        scale: u.done ? 1 : 0
        Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutBack } }
        Text { anchors.centerIn: parent; text: "✓"; color: u.night; font.pixelSize: 18; font.weight: Font.Bold }
    }
}
