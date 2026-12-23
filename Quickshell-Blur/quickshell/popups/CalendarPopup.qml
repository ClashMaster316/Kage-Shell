import ".."
import QtQuick
import Quickshell

Item {
    id: calendarRoot
    anchors.fill: parent

    // shell.qml sizes the popup from these. Change them to resize everything.
    implicitWidth: 640
    implicitHeight: 340

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    readonly property var today: clock.date

    // Month currently being viewed
    property int viewYear: today.getFullYear()
    property int viewMonth: today.getMonth()
    readonly property int firstWeekday: new Date(viewYear, viewMonth, 1).getDay()

    // 12-hour clock for the left panel
    readonly property int hour12: today.getHours() % 12 === 0 ? 12 : today.getHours() % 12
    readonly property string ampm: today.getHours() >= 12 ? "PM" : "AM"

    function shiftMonth(delta) {
        const d = new Date(viewYear, viewMonth + delta, 1);
        viewYear = d.getFullYear();
        viewMonth = d.getMonth();
    }

    function goToday() {
        viewYear = today.getFullYear();
        viewMonth = today.getMonth();
    }

    // Prev / next arrow button
    component NavArrow: Item {
        id: arrow
        property string glyph: ""
        signal clicked()

        width: 34
        height: 34

        Text {
            anchors.centerIn: parent
            text: arrow.glyph
            color: arrowMouse.containsMouse ? Theme.accent : "#ffffff"
            font.family: "JetBrains Mono"
            font.pixelSize: 22
        }

        MouseArea {
            id: arrowMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: arrow.clicked()
        }
    }

    // ── Left: time panel ────────────────────────────────────────────
    Rectangle {
        id: clockPanel
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        width: 130
        radius: 16
        color: Theme.glassDark
        border.color: "#1affffff"
        border.width: 1

        Column {
            anchors.centerIn: parent
            spacing: 8

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: ("0" + calendarRoot.hour12).slice(-2)
                color: "#ffffff"
                font.family: "JetBrains Mono"
                font.pixelSize: 38
                font.weight: Font.Bold
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 5

                Repeater {
                    model: 3

                    delegate: Rectangle {
                        width: 5
                        height: 5
                        radius: 2.5
                        color: Theme.accent
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(calendarRoot.today, "mm")
                color: "#ffffff"
                font.family: "JetBrains Mono"
                font.pixelSize: 38
                font.weight: Font.Bold
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: calendarRoot.ampm
                color: "#888888"
                font.family: "JetBrains Mono"
                font.pixelSize: 16
                font.weight: Font.Bold
            }
        }
    }

    // ── Right: calendar panel ───────────────────────────────────────
    Rectangle {
        id: calPanel
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: clockPanel.right
        anchors.leftMargin: 12
        anchors.right: parent.right
        radius: 16
        color: Theme.glassDark
        border.color: "#1affffff"
        border.width: 1

        // cells stretch to fill the panel
        readonly property real cellW: (width - 32) / 7
        readonly property real cellH: (height - 32 - 34 - 24 - 20) / 6

        Column {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10

            // Header: ‹  Month Year  ›
            Item {
                width: parent.width
                height: 34

                NavArrow {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: "\u2039"
                    onClicked: calendarRoot.shiftMonth(-1)
                }

                Text {
                    anchors.centerIn: parent
                    text: Qt.formatDateTime(new Date(calendarRoot.viewYear, calendarRoot.viewMonth, 1), "MMMM yyyy")
                    color: "#ffffff"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 16
                    font.weight: Font.DemiBold

                    // click the title to jump back to the current month
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: calendarRoot.goToday()
                    }
                }

                NavArrow {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: "\u203a"
                    onClicked: calendarRoot.shiftMonth(1)
                }
            }

            // Weekday labels
            Row {
                Repeater {
                    model: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

                    delegate: Text {
                        width: calPanel.cellW
                        height: 24
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: modelData
                        color: "#888888"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }
                }
            }

            // Day grid: always 6 rows, adjacent-month days dimmed
            Grid {
                columns: 7
                spacing: 0

                Repeater {
                    model: 42

                    delegate: Item {
                        id: cell

                        readonly property var cellDate: new Date(
                            calendarRoot.viewYear,
                            calendarRoot.viewMonth,
                            1 - calendarRoot.firstWeekday + index
                        )
                        readonly property bool inMonth: cellDate.getMonth() === calendarRoot.viewMonth
                        readonly property bool isToday:
                            cellDate.getFullYear() === calendarRoot.today.getFullYear()
                            && cellDate.getMonth() === calendarRoot.today.getMonth()
                            && cellDate.getDate() === calendarRoot.today.getDate()

                        width: calPanel.cellW
                        height: calPanel.cellH

                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.min(cell.width, cell.height) - 4
                            height: width
                            radius: width / 2
                            color: cell.isToday ? Theme.accent : "transparent"
                        }

                        Text {
                            anchors.centerIn: parent
                            text: cell.cellDate.getDate()
                            color: cell.isToday ? "#0e0e0e" : (cell.inMonth ? "#ffffff" : "#444444")
                            font.family: "JetBrains Mono"
                            font.pixelSize: 15
                            font.weight: cell.isToday ? Font.Bold : (cell.inMonth ? Font.DemiBold : Font.Normal)
                        }
                    }
                }
            }
        }
    }
}
