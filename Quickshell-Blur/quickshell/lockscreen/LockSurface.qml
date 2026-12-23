import ".."
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.UPower

Item {
    id: surface

    // the Lockscreen.qml root (shared by every monitor)
    required property var context

    property bool ready: false
    readonly property bool hasText: context.currentText.length > 0
    readonly property string userName: Quickshell.env("USER") || "user"

    // ── Battery (UPower) ────────────────────────────────────────────
    readonly property var bat: UPower.displayDevice
    readonly property bool hasBattery: bat ? bat.isLaptopBattery === true : false
    readonly property int batPercent: bat ? Math.round(bat.percentage * 100) : 0
    readonly property bool charging: bat ? bat.state === UPowerDeviceState.Charging : false
    readonly property string batGlyph: batPercent >= 88 ? "\uf240"
        : batPercent >= 63 ? "\uf241"
        : batPercent >= 38 ? "\uf242"
        : batPercent >= 13 ? "\uf243" : "\uf244"

    // fades in when the lock appears, fades out when you unlock
    opacity: (ready && !context.leaving) ? 1 : 0

    Behavior on opacity {
        NumberAnimation {
            duration: surface.context.leaving ? 300 : 500
            easing.type: Easing.OutCubic
        }
    }

    Component.onCompleted: {
        input.forceActiveFocus();
        Qt.callLater(function () { surface.ready = true; });
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // ════════════════════════════════════════════════════════════════
    //  Background: blurred wallpaper under a dark veil
    // ════════════════════════════════════════════════════════════════
    Rectangle {
        anchors.fill: parent

        gradient: Gradient {
            GradientStop { position: 0.0; color: "#151515" }
            GradientStop { position: 1.0; color: "#0b0b0b" }
        }
    }

    Image {
        id: bg
        anchors.fill: parent
        visible: false        // drawn through the blur below
        source: surface.context.wallpaper !== "" ? "file://" + encodeURI(surface.context.wallpaper) : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        sourceSize.width: 1280   // it gets blurred anyway, no need to decode it at full size
    }

    MultiEffect {
        anchors.fill: parent
        source: bg
        opacity: bg.status === Image.Ready ? 1 : 0
        blurEnabled: true
        blurMax: 32
        blur: 1.5
        brightness: -0.3
        saturation: -0.15

        Behavior on opacity { NumberAnimation { duration: 600 } }
    }

    Rectangle {
        anchors.fill: parent
        color: "#59000000"
    }

    // click anywhere to get the keyboard back on this monitor
    MouseArea {
        anchors.fill: parent
        onPressed: input.forceActiveFocus()
    }

    // ════════════════════════════════════════════════════════════════
    //  Keyboard input. The text is kept in the shared context, so typing on
    //  one monitor and continuing on another works.
    // ════════════════════════════════════════════════════════════════
    TextInput {
        id: input
        width: 1
        height: 1
        opacity: 0
        readOnly: surface.context.busy
        echoMode: TextInput.Password
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase

        onTextChanged: {
            if (surface.context.currentText !== text)
                surface.context.currentText = text;
        }
        onAccepted: surface.context.tryUnlock()
        Keys.onEscapePressed: text = ""
    }

    Connections {
        target: surface.context

        function onCurrentTextChanged() {
            if (input.text !== surface.context.currentText) {
                input.text = surface.context.currentText;
                input.cursorPosition = input.length;
            }
        }

        function onFailTickChanged() {
            shake.restart();
        }

        function onBusyChanged() {
            if (!surface.context.busy)
                input.forceActiveFocus();
        }
    }

    // ════════════════════════════════════════════════════════════════
    //  Centre: clock, date, avatar, name, password
    // ════════════════════════════════════════════════════════════════
    Column {
        id: content
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -24
        spacing: 0
        scale: (surface.ready && !surface.context.leaving) ? 1.0 : 0.96

        Behavior on scale {
            NumberAnimation {
                duration: 700
                easing.type: Easing.OutCubic
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "HH:mm")
            color: "#ffffff"
            font.family: "JetBrains Mono"
            font.pixelSize: 120
            font.weight: 1500
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "dddd, d MMMM")
            color: "#b4b4b4"
            font.family: "JetBrains Mono"
            font.pixelSize: 18
        }

        Item { width: 1; height: 44 }

        // ── password pill (shakes when the password is wrong) ───────
        Item {
            id: pillGroup
            anchors.horizontalCenter: parent.horizontalCenter
            width: 340
            height: 54

            property real shift: 0
            transform: Translate { x: pillGroup.shift }

            SequentialAnimation {
                id: shake
                NumberAnimation { target: pillGroup; property: "shift"; to: -16; duration: 55 }
                NumberAnimation { target: pillGroup; property: "shift"; to: 14; duration: 75 }
                NumberAnimation { target: pillGroup; property: "shift"; to: -10; duration: 70 }
                NumberAnimation { target: pillGroup; property: "shift"; to: 6; duration: 65 }
                NumberAnimation { target: pillGroup; property: "shift"; to: 0; duration: 60 }
            }

            Rectangle {
                anchors.fill: parent
                radius: 27
                color: "#cc0e0e0e"
                border.width: 1
                border.color: surface.context.failed ? "#ff6b6b"
                    : ((surface.hasText || surface.context.busy) ? Theme.accent60 : "#30ffffff")

                Behavior on border.color { ColorAnimation { duration: 200 } }

                // lock icon
                Text {
                    x: 20
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\uf023"
                    color: surface.context.failed ? "#ff6b6b" : (surface.hasText ? Theme.accent : "#777777")
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 16

                    Behavior on color { ColorAnimation { duration: 200 } }
                }

                // hint while nothing is typed
                Text {
                    anchors.centerIn: parent
                    text: "Password"
                    color: "#6a6a6a"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 14
                    opacity: (!surface.hasText && !surface.context.busy) ? 1 : 0

                    Behavior on opacity { NumberAnimation { duration: 160 } }
                }

                // one dot per typed character (the last 18 if it's longer)
                Row {
                    id: dots
                    anchors.centerIn: parent
                    spacing: 6

                    property real pulse: 1
                    opacity: pulse

                    SequentialAnimation on pulse {
                        running: surface.context.busy
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.35; duration: 450; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0; duration: 450; easing.type: Easing.InOutSine }
                    }

                    Repeater {
                        model: Math.min(surface.context.currentText.length, 18)

                        delegate: Rectangle {
                            width: 18
                            height: 18
                            radius: 9
                            color: "#ffffff"
                            scale: 0

                            Component.onCompleted: scale = 1

                            Behavior on scale {
                                NumberAnimation {
                                    duration: 220
                                    easing.type: Easing.OutBack
                                    easing.overshoot: 3
                                }
                            }
                        }
                    }
                }

                // submit arrow (appears once something is typed)
                Rectangle {
                    x: parent.width - width - 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 38
                    height: 38
                    radius: 19
                    color: submitMouse.containsMouse ? Theme.accentHover : Theme.accent
                    opacity: (surface.hasText && !surface.context.busy) ? 1 : 0
                    scale: (surface.hasText && !surface.context.busy) ? (submitMouse.pressed ? 0.92 : 1.0) : 0.6

                    Behavior on opacity { NumberAnimation { duration: 160 } }
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Behavior on scale {
                        NumberAnimation {
                            duration: 220
                            easing.type: Easing.OutBack
                            easing.overshoot: 2.5
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "\uf061"
                        color: "#0e0e0e"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 14
                    }

                    MouseArea {
                        id: submitMouse
                        anchors.fill: parent
                        enabled: surface.hasText && !surface.context.busy
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            surface.context.tryUnlock();
                            input.forceActiveFocus();
                        }
                    }
                }

                // spinner while PAM is checking
                Text {
                    x: parent.width - width - 18
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\uf110"
                    color: Theme.accent
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 18
                    opacity: surface.context.busy ? 1 : 0

                    Behavior on opacity { NumberAnimation { duration: 160 } }

                    RotationAnimator on rotation {
                        from: 0
                        to: 360
                        duration: 900
                        loops: Animation.Infinite
                        running: surface.context.busy
                    }
                }
            }
        }

        // ── message under the pill ──────────────────────────────────
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 340
            height: 40

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 12
                text: surface.context.failMessage
                color: "#ff6b6b"
                font.family: "JetBrains Mono"
                font.pixelSize: 13
                opacity: surface.context.failed ? 1 : 0

                Behavior on opacity { NumberAnimation { duration: 200 } }
            }
        }
    }

    // ════════════════════════════════════════════════════════════════
    //  Corners: test-mode countdown (left), battery (right)
    // ════════════════════════════════════════════════════════════════
    Rectangle {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 28
        visible: surface.context.testRemaining > 0
        height: 32
        width: testText.implicitWidth + 28
        radius: 16
        color: "#2e2412"
        border.width: 1
        border.color: "#80ffb86b"

        Text {
            id: testText
            anchors.centerIn: parent
            text: "Test mode  \u00b7  unlocks in " + surface.context.testRemaining + "s"
            color: "#ffb86b"
            font.family: "JetBrains Mono"
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
    }

    Rectangle {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 28
        visible: surface.hasBattery
        height: 32
        width: batRow.implicitWidth + 26
        radius: 16
        color: "#cc0e0e0e"
        border.width: 1
        border.color: "#30ffffff"

        Row {
            id: batRow
            anchors.centerIn: parent
            spacing: 7

            Text {
                visible: surface.charging
                anchors.verticalCenter: parent.verticalCenter
                text: "\uf0e7"
                color: Theme.accent
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 12
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: surface.batGlyph
                color: surface.charging ? Theme.accent : (surface.batPercent <= 15 ? "#ff6b6b" : "#ffffff")
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 14
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: surface.batPercent + "%"
                color: "#ffffff"
                font.family: "JetBrains Mono"
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }
        }
    }
}