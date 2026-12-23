import ".."
import QtQuick
import QtQuick.Effects
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io

Item {
    id: panel
    anchors.fill: parent

    // shell.qml sizes the card from these (card = this + 20px of margin)
    implicitWidth: 560
    implicitHeight: 456

    // ── Settings ────────────────────────────────────────────────────
    // Folder with your wallpapers (top level only, not recursive)
    readonly property string wallpaperDir: Quickshell.env("HOME") + "/Pictures/Wallpapers"

    // Script that applies a wallpaper (see set-wallpaper.sh)
    readonly property string applyScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/set-wallpaper.sh"

    readonly property int columns: 3        // thumbnails per row
    readonly property int visibleRows: 3    // rows visible before scrolling
    readonly property int gap: 12

    property string currentPath: ""
    property string hoverTheme: ""      // theme circle under the pointer (shows its name)

    readonly property string dirLabel: {
        const parts = wallpaperDir.split("/").filter(p => p !== "");
        return parts.length > 0 ? parts[parts.length - 1] : wallpaperDir;
    }

    // ── Logic ───────────────────────────────────────────────────────
    function apply(path) {
        if (!path)
            return;
        currentPath = path;
        Quickshell.execDetached(["sh", applyScript, path]);
    }

    function applyRandom() {
        const n = folderModel.count;
        if (n === 0)
            return;

        let path = currentPath;
        for (let tries = 0; tries < 8 && path === currentPath; tries++) {
            path = folderModel.get(Math.floor(Math.random() * n), "filePath");
            if (n === 1)
                break;
        }
        apply(path);
    }

    FolderListModel {
        id: folderModel
        folder: "file://" + encodeURI(panel.wallpaperDir)
        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.bmp", "*.gif"]
        caseSensitive: false
        showDirs: false
        sortField: FolderListModel.Name
    }

    // remembered / current wallpaper (for the highlight)
    Process {
        id: currentRead
        command: ["sh", panel.applyScript, "--current"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: panel.currentPath = this.text.trim()
        }
    }

    // ════════════════════════════════════════════════════════════════
    //  Layout
    // ════════════════════════════════════════════════════════════════
    Column {
        anchors.fill: parent
        spacing: panel.gap

        // ── Themes: one circle per accent color, click to switch ────
        Item {
            id: themeRow
            width: parent.width
            height: 34

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: panel.hoverTheme !== "" ? Theme.labelOf(panel.hoverTheme) : "Themes"
                color: panel.hoverTheme !== "" ? Theme.accent : "#ffffff"
                font.family: "JetBrains Mono"
                font.pixelSize: panel.hoverTheme !== "" ? 13 : 15
                font.weight: Font.DemiBold

                Behavior on color { ColorAnimation { duration: 140 } }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                Repeater {
                    model: Theme.themes

                    delegate: Item {
                        id: dot

                        required property var modelData

                        readonly property bool selected: Theme.current === modelData.name
                        readonly property bool hot: dotMouse.containsMouse

                        width: 30
                        height: 30

                        // selection ring
                        Rectangle {
                            anchors.centerIn: parent
                            width: 30
                            height: 30
                            radius: 15
                            color: "transparent"
                            border.width: 2
                            border.color: dot.modelData.color
                            opacity: dot.selected ? 1 : 0
                            scale: dot.selected ? 1 : 0.7

                            Behavior on opacity { NumberAnimation { duration: 160 } }
                            Behavior on scale {
                                NumberAnimation {
                                    duration: 240
                                    easing.type: Easing.OutBack
                                    easing.overshoot: 2.5
                                }
                            }
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: 22
                            height: 22
                            radius: 11
                            color: dot.modelData.color
                            border.width: 1
                            border.color: "#40ffffff"
                            scale: dotMouse.pressed ? 0.92 : (dot.hot ? 1.15 : 1.0)

                            Behavior on scale {
                                NumberAnimation {
                                    duration: 160
                                    easing.type: Easing.OutBack
                                    easing.overshoot: 2.5
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "\uf00c"
                                color: "#0e0e0e"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                opacity: dot.selected ? 1 : 0

                                Behavior on opacity { NumberAnimation { duration: 160 } }
                            }
                        }

                        MouseArea {
                            id: dotMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Theme.set(dot.modelData.name)
                            onContainsMouseChanged: panel.hoverTheme = containsMouse ? dot.modelData.name : (panel.hoverTheme === dot.modelData.name ? "" : panel.hoverTheme)
                        }
                    }
                }
            }
        }

        // ── Header ──────────────────────────────────────────────────
        Item {
            id: header
            width: parent.width
            height: 36

            Column {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                Text {
                    text: "Wallpapers"
                    color: "#ffffff"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }

                Text {
                    text: folderModel.count + (folderModel.count === 1 ? " image" : " images")
                        + "  \u00b7  " + panel.dirLabel
                    color: "#888888"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 11
                }
            }

            // random wallpaper
            Rectangle {
                id: randomBtn
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 30
                width: randomRow.implicitWidth + 26
                radius: 15
                color: randomMouse.containsMouse ? Theme.glassHover : Theme.glassDark
                border.width: 1
                border.color: randomMouse.containsMouse ? Theme.accent60 : "#1affffff"
                opacity: folderModel.count > 0 ? 1 : 0.4
                scale: randomMouse.pressed ? 0.95 : 1.0

                Behavior on color { ColorAnimation { duration: 160 } }
                Behavior on border.color { ColorAnimation { duration: 160 } }
                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                Row {
                    id: randomRow
                    anchors.centerIn: parent
                    spacing: 7

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\uf074"
                        color: randomMouse.containsMouse ? Theme.accent : "#ffffff"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 12
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Random"
                        color: randomMouse.containsMouse ? Theme.accent : "#ffffff"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                }

                MouseArea {
                    id: randomMouse
                    anchors.fill: parent
                    enabled: folderModel.count > 0
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: panel.applyRandom()
                }
            }
        }

        // ── Thumbnail grid ──────────────────────────────────────────
        Item {
            id: gridWrap
            width: parent.width
            height: parent.height - themeRow.height - header.height - 2 * panel.gap

            Item {
                id: gridClip
                anchors.fill: parent
                clip: true

                GridView {
                    id: grid

                    // a little wider than the clip area so the last column has no trailing gap
                    width: gridClip.width + panel.gap
                    height: gridClip.height
                    cellWidth: (gridClip.width + panel.gap) / panel.columns
                    cellHeight: (gridClip.height + panel.gap) / panel.visibleRows
                    boundsBehavior: Flickable.StopAtBounds
                    cacheBuffer: 400
                    model: folderModel

                    delegate: Item {
                        id: cell

                        required property int index
                        required property string fileBaseName
                        required property string filePath
                        required property url fileUrl

                        readonly property bool isCurrent: panel.currentPath !== "" && panel.currentPath === filePath
                        readonly property bool hot: cellMouse.containsMouse

                        width: grid.cellWidth
                        height: grid.cellHeight

                        Item {
                            id: card
                            width: parent.width - panel.gap
                            height: parent.height - panel.gap
                            scale: cellMouse.pressed ? 0.96 : 1.0

                            Behavior on scale {
                                NumberAnimation {
                                    duration: 160
                                    easing.type: Easing.OutBack
                                    easing.overshoot: 2.5
                                }
                            }

                            // placeholder while the image loads
                            Rectangle {
                                anchors.fill: parent
                                radius: 16
                                color: Theme.glassDark
                            }

                            // image + name strip, clipped to rounded corners by the mask
                            Item {
                                id: frame
                                anchors.fill: parent
                                layer.enabled: true
                                layer.effect: MultiEffect {
                                    maskEnabled: true
                                    maskSource: maskItem
                                    maskThresholdMin: 0.5
                                    maskSpreadAtMin: 1.0
                                }

                                Image {
                                    id: img
                                    anchors.fill: parent
                                    source: cell.fileUrl
                                    asynchronous: true
                                    cache: true
                                    smooth: true
                                    fillMode: Image.PreserveAspectCrop
                                    sourceSize.width: 400
                                    opacity: status === Image.Ready ? 1 : 0
                                    scale: cell.hot ? 1.07 : 1.0

                                    Behavior on opacity { NumberAnimation { duration: 240 } }
                                    Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                                }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: 40
                                    opacity: (cell.hot || cell.isCurrent) ? 1 : 0

                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: "#00000000" }
                                        GradientStop { position: 1.0; color: "#d9000000" }
                                    }

                                    Behavior on opacity { NumberAnimation { duration: 180 } }

                                    Text {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 8
                                        text: cell.fileBaseName
                                        color: "#ffffff"
                                        elide: Text.ElideRight
                                        font.family: "JetBrains Mono"
                                        font.pixelSize: 11
                                    }
                                }
                            }

                            Item {
                                id: maskItem
                                anchors.fill: frame
                                layer.enabled: true
                                visible: false

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 16
                                    color: "black"
                                }
                            }

                            // border: accent when current, soft accent on hover
                            Rectangle {
                                anchors.fill: parent
                                radius: 16
                                color: "transparent"
                                border.width: cell.isCurrent ? 2 : 1
                                border.color: cell.isCurrent ? Theme.accent : (cell.hot ? Theme.accent60 : "#1affffff")

                                Behavior on border.color { ColorAnimation { duration: 160 } }
                            }

                            // check badge on the current wallpaper
                            Rectangle {
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 8
                                width: 20
                                height: 20
                                radius: 10
                                color: Theme.accent
                                opacity: cell.isCurrent ? 1 : 0
                                scale: cell.isCurrent ? 1 : 0.3

                                Behavior on opacity { NumberAnimation { duration: 180 } }
                                Behavior on scale {
                                    NumberAnimation {
                                        duration: 280
                                        easing.type: Easing.OutBack
                                        easing.overshoot: 2.5
                                    }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf00c"
                                    color: "#0e0e0e"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                }
                            }
                        }

                        MouseArea {
                            id: cellMouse
                            anchors.fill: card
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panel.apply(cell.filePath)
                        }
                    }
                }
            }

            // scrollbar (sits in the card's margin, right of the grid)
            Rectangle {
                id: scrollThumb

                readonly property real thumbHeight: Math.max(28, grid.visibleArea.heightRatio * gridWrap.height)

                visible: grid.contentHeight > grid.height + 1
                x: gridWrap.width + 3
                y: Math.min(grid.visibleArea.yPosition * gridWrap.height, gridWrap.height - thumbHeight)
                width: 4
                height: thumbHeight
                radius: 2
                color: Theme.accent
                opacity: grid.moving ? 0.8 : 0.3

                Behavior on opacity { NumberAnimation { duration: 240 } }
            }

            // empty / missing folder
            Text {
                anchors.centerIn: parent
                visible: folderModel.status !== FolderListModel.Loading && folderModel.count === 0
                horizontalAlignment: Text.AlignHCenter
                text: "No images found in\n" + panel.wallpaperDir
                color: "#888888"
                font.family: "JetBrains Mono"
                font.pixelSize: 12
            }
        }
    }
}
