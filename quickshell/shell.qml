import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Wayland
import "applauncher"
import "lockscreen"
import "osd"

ShellRoot {
    // is the popup window mapped

    id: root

    // ── Popup state ─────────────────────────────────────────────────
    property string activePopup: ""
    // popup the user wants open ("" = none)
    property string shownPopup: ""
    // popup whose content is on screen (kept alive while closing)
    property bool popupVisible: false
    // Horizontal page transition between popups
    property string previousPopup: ""
    // content size of the page that is sliding out (kept so it doesn't get re-laid-out while the card resizes)
    property int prevPageW: 300
    property int prevPageH: 260
    // the page that is sliding out
    property int switchDirection: 1
    // 1 = new page enters from the right, -1 = from the left
    property real pageProgress: 1
    // 0 -> 1 while the pages slide
    property bool switchingPopup: false
    // ── State that must outlive the popups ──────────────────────────
    // Control panel
    property bool caffeine: false
    property bool nightLight: false
    // Screenshot options
    property bool shotCopy: true
    property bool shotSave: true
    property bool shotEdit: false
    property bool shotCursor: false
    property int shotDelay: 0
    // Color picker: what a pick copies to the clipboard (hex | rgb | hsl)
    property string colorFormat: "hex"
    // ── Popup look (one place for every popup) ──────────────────────
    // Space between the card edge and the popup content
    readonly property int popupPadding: 16
    // Corner radius of the blocks sitting in the corners of the content
    readonly property int popupInnerRadius: 16
    // Concentric corners: outer radius = inner radius + padding
    readonly property int popupRadius: popupInnerRadius + popupPadding
    // ── Settings ────────────────────────────────────────────────────
    // Night light command. Needs a program that keeps running while it's active.
    // hyprsunset alternative: ["hyprsunset", "-t", "4000"]
    readonly property var nightLightCmd: ["gammastep", "-O", "4000"]
    // Re-apply the last wallpaper picked in the wallpaper popup when the shell starts.
    // Set to false if something else already sets your wallpaper at login.
    readonly property bool restoreWallpaper: true
    // Remember everything you copy (needs cliphist + wl-clipboard).
    // Set to false if you already run "wl-paste --watch cliphist store" yourself.
    readonly property bool watchClipboard: true
    // Close the open popup when you click anywhere outside it (Hyprland).
    // Also gives the popup a chance at keyboard input. Set to false to turn it off.
    readonly property bool closeOnOutsideClick: true
    // How many notifications to keep in the list (oldest are dropped first)
    readonly property int maxNotifications: 50
    // Popups that read shared state or close themselves get a reference to root
    readonly property var shellPopups: ["control-panel", "notifications", "screenshot", "clipboard", "color-picker"]
    // Notification list (the server below fills it)
    property alias notifFeed: feedModel
    readonly property int notifCount: feedModel.count

    function lockScreen() {
        activePopup = "";
        lockscreen.lock();
    }

    // ── Popups ──────────────────────────────────────────────────────
    function togglePopup(actionId) {
        activePopup = (activePopup === actionId) ? "" : actionId;
    }

    // position in the pill; decides which way pages slide
    function popupIndex(id) {
        const ids = ["calendar", "control-panel", "wallpaper", "notifications", "screenshot", "clipboard", "color-picker"];
        return ids.indexOf(id);
    }

    function popupSource(id) {
        switch (id) {
        case "calendar":
            return Qt.resolvedUrl("popups/CalendarPopup.qml");
        case "control-panel":
            return Qt.resolvedUrl("popups/ControlPanelPopup.qml");
        case "wallpaper":
            return Qt.resolvedUrl("popups/WallpaperPopup.qml");
        case "notifications":
            return Qt.resolvedUrl("popups/NotificationsPopup.qml");
        case "screenshot":
            return Qt.resolvedUrl("popups/ScreenshotPopup.qml");
        case "clipboard":
            return Qt.resolvedUrl("popups/ClipboardPopup.qml");
        case "color-picker":
            return Qt.resolvedUrl("popups/ColorPickerPopup.qml");
        default:
            return "";
        }
    }

    // ── Notifications ───────────────────────────────────────────────
    // The server lives here so it keeps receiving notifications while the popup is closed.
    // notifFeed holds one snapshot row per notification, newest first.
    // The live Notification object is looked up by id when you dismiss it or press an action.
    function notifById(nid) {
        const list = notifServer.trackedNotifications.values;
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === nid)
                return list[i];
        }
        return null;
    }

    function feedRemove(nid) {
        for (let i = 0; i < feedModel.count; i++) {
            if (feedModel.get(i).nid === nid) {
                feedModel.remove(i);
                return;
            }
        }
    }

    function dismissNotif(nid) {
        const n = notifById(nid);
        if (n)
            n.dismiss();

        feedRemove(nid);
    }

    function invokeNotif(nid, actionId) {
        const n = notifById(nid);
        if (!n)
            return;

        for (let i = 0; i < n.actions.length; i++) {
            if (n.actions[i].identifier === actionId) {
                n.actions[i].invoke();
                return;
            }
        }
    }

    function clearNotifications() {
        const list = notifServer.trackedNotifications.values.slice();
        for (let i = 0; i < list.length; i++)
            list[i].dismiss();
        feedModel.clear();
    }

    onActivePopupChanged: {
        if (activePopup !== "") {
            const switching = popupVisible && shownPopup !== "" && shownPopup !== activePopup;
            if (switching) {
                // popup -> another popup: the two pages slide past each other
                previousPopup = shownPopup;
                prevPageW = actionPopup.pageW;
                prevPageH = actionPopup.pageH;
                switchDirection = popupIndex(activePopup) >= popupIndex(shownPopup) ? 1 : -1;
                pageProgress = 0;
                switchingPopup = true;
                pageSlideAnim.stop();
                openAnim.stop();
                closeAnim.stop();
                settleAnim.stop();
                shownPopup = activePopup;
                popupVisible = true;
                pageSlideAnim.start();
                // switched while the card was still opening or closing: bring it back to fully open
                if (Math.abs(popupCard.progress - 1) > 0.001)
                    settleAnim.start();
            } else {
                // nothing open (or re-opening the same one): grow out of the pill
                previousPopup = "";
                switchingPopup = false;
                pageProgress = 1;
                shownPopup = activePopup;
                popupVisible = true;
                pageSlideAnim.stop();
                closeAnim.stop();
                settleAnim.stop();
                openAnim.stop();
                openAnim.start();
            }
        } else {
            pageSlideAnim.stop();
            settleAnim.stop();
            switchingPopup = false;
            previousPopup = "";
            openAnim.stop();
            closeAnim.start();
        }
    }

    // ── App launcher (SUPER + Space) ────────────────────────────────
    AppLauncher {
        id: launcher

        onOpening: root.activePopup = "" // close any open popup first
    }

    // ── Lock screen ─────────────────────────────────────────────────
    Lockscreen {
        id: lockscreen
    }

    // ── Volume / brightness OSD ─────────────────────────────────────
    Osd {}

    ListModel {
        id: feedModel
    }

    NotificationServer {
        id: notifServer

        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true
        onNotification: n => {
            n.tracked = true;
            const nid = n.id;
            const acts = [];
            for (let i = 0; i < n.actions.length; i++)
                acts.push({
                    "id": n.actions[i].identifier,
                    "text": n.actions[i].text
                });
            // a notification that replaces an older one moves back to the top
            root.feedRemove(nid);
            feedModel.insert(0, {
                "nid": nid,
                "time": Math.floor(Date.now() / 1000),
                "appName": n.appName || "",
                "appIcon": n.appIcon || "",
                "desktopEntry": n.desktopEntry || "",
                "summary": n.summary || "",
                "body": n.body || "",
                "image": n.image || "",
                "urgency": Number(n.urgency),
                "actions": JSON.stringify(acts)
            });
            // the app closed it, or it was dismissed elsewhere
            n.closed.connect(() => {
                return root.feedRemove(nid);
            });
            while (feedModel.count > root.maxNotifications)
                root.dismissNotif(feedModel.get(feedModel.count - 1).nid);
        }
    }

    // ── Caffeine: stops the compositor from idling while on ─────────
    IdleInhibitor {
        window: mainBar
        enabled: root.caffeine
    }

    // ── Night light: runs the command while on ──────────────────────
    Process {
        id: nightLightProc

        command: root.nightLightCmd
        running: root.nightLight
        // command missing or crashed: flip the toggle back off
        onRunningChanged: {
            if (!running && root.nightLight)
                root.nightLight = false;
        }
    }

    // ── Wallpaper: restore the last chosen one on start ─────────────
    Process {
        id: wallpaperRestore

        command: ["sh", Quickshell.env("HOME") + "/.config/quickshell/scripts/set-wallpaper.sh", "--restore"]
        running: root.restoreWallpaper
    }

    // ── Clipboard history: store everything you copy ────────────────
    Process {
        command: ["wl-paste", "--type", "text", "--watch", "cliphist", "store"]
        running: root.watchClipboard
    }

    Process {
        command: ["wl-paste", "--type", "image", "--watch", "cliphist", "store"]
        running: root.watchClipboard
    }

    // ── Click outside to close; also lets a popup take keyboard input ──
    // ── Click outside to close; also lets a popup take keyboard input ──
    HyprlandFocusGrab {
        windows: [actionPopup, mainBar]
        active: root.popupVisible && root.closeOnOutsideClick && !lockscreen.locked
        onCleared: root.activePopup = ""
    }

    // ── The bar ─────────────────────────────────────────────────────
    PanelWindow {
        id: mainBar

        implicitHeight: 46
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "clock-action-pill"

        anchors {
            top: true
            left: true
            right: true
        }

        // ── Clock / actions pill ────────────────────────────────────
        Rectangle {
            id: clockActionPill

            property bool hovered: hoverHandler.hovered
            property bool expanded: hovered || root.activePopup !== ""
            readonly property int horizontalPadding: 36
            readonly property int collapsedWidth: Math.max(140, primaryGroup.implicitWidth + horizontalPadding)
            readonly property int expandedWidth: Math.max(collapsedWidth, actionRow.implicitWidth + horizontalPadding)
            // Font Awesome codepoints (Nerd Font). Swap for your own if you like.
            // The order here is also the order popups slide in (see popupIndex above).
            readonly property var actions: [
                {
                    "name": "Calendar",
                    "icon": "\uf073",
                    "actionId": "calendar"
                },
                {
                    "name": "Control Panel",
                    "icon": "\uf1de",
                    "actionId": "control-panel"
                },
                {
                    "name": "Wallpaper Switcher",
                    "icon": "\uf03e",
                    "actionId": "wallpaper"
                },
                {
                    "name": "Notification Center",
                    "icon": "\uf0f3",
                    "actionId": "notifications"
                },
                {
                    "name": "Screenshot",
                    "icon": "\uf030",
                    "actionId": "screenshot"
                },
                {
                    "name": "Clipboard",
                    "icon": "\uf0ea",
                    "actionId": "clipboard"
                },
                {
                    "name": "Color Picker",
                    "icon": "\uf1fb",
                    "actionId": "color-picker"
                }
            ]

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 10
            width: expanded ? expandedWidth : collapsedWidth
            height: 36
            radius: height / 2
            color: expanded ? "#e20e0e0e" : "#0e0e0e"
            border.color: root.activePopup !== "" ? Theme.accent60 : "#30ffffff"
            border.width: 1

            HoverHandler {
                id: hoverHandler
            }

            SystemClock {
                id: sysClock

                precision: SystemClock.Minutes
            }

            Row {
                id: mainRow

                anchors.centerIn: parent
                spacing: 0

                // collapsed: clock
                Row {
                    id: primaryGroup

                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10
                    width: clockActionPill.expanded ? 0 : implicitWidth
                    opacity: clockActionPill.expanded ? 0 : 1
                    clip: true

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\uf017"
                        color: Theme.accent
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 16
                    }

                    Text {
                        id: clockText

                        anchors.verticalCenter: parent.verticalCenter
                        text: Qt.formatDateTime(sysClock.date, "HH:mm")
                        color: "#ffffff"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 240
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on width {
                        NumberAnimation {
                            duration: 380
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                // expanded: action icons
                Row {
                    id: actionRow

                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 25
                    width: clockActionPill.expanded ? implicitWidth : 0
                    opacity: clockActionPill.expanded ? 1 : 0
                    clip: true

                    Repeater {
                        model: clockActionPill.actions

                        delegate: Item {
                            id: actionItem

                            property bool isActive: root.activePopup === modelData.actionId

                            width: glyph.implicitWidth
                            height: clockActionPill.height // full-height click target

                            Text {
                                id: glyph

                                anchors.centerIn: parent
                                text: modelData.icon
                                color: (actionItem.isActive || iconMouse.containsMouse) ? Theme.accent : "#ffffff"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 15
                                scale: actionItem.isActive ? 1.15 : 1

                                Behavior on scale {
                                    NumberAnimation {
                                        duration: 220
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }

                            // dot on the bell while there are notifications
                            Rectangle {
                                readonly property bool on: modelData.actionId === "notifications" && root.notifCount > 0

                                anchors.right: glyph.right
                                anchors.top: glyph.top
                                anchors.rightMargin: -3
                                anchors.topMargin: -1
                                width: 7
                                height: 7
                                radius: 3.5
                                color: Theme.accent
                                border.width: 1
                                border.color: "#0e0e0e"
                                opacity: on ? 1 : 0
                                scale: on ? 1 : 0.2

                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: 180
                                    }
                                }

                                Behavior on scale {
                                    NumberAnimation {
                                        duration: 300
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }

                            MouseArea {
                                id: iconMouse

                                anchors.fill: parent
                                anchors.leftMargin: -8
                                anchors.rightMargin: -8
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.togglePopup(modelData.actionId)
                            }
                        }
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 280
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on width {
                        NumberAnimation {
                            duration: 400
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }

            Behavior on width {
                NumberAnimation {
                    duration: 420
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on color {
                ColorAnimation {
                    duration: 350
                    easing.type: Easing.OutCubic
                }
            }
        }

        // ── Workspace pill (left of the clock pill) ─────────────────
        Rectangle {
            id: workspacePill

            readonly property int total: 10 // workspaces 1..total
            readonly property int alwaysShown: 5 // 1..alwaysShown are always visible; the rest only while they have windows
            // One shape per workspace. The list repeats, so 6 = triangle, 7 = square, 8 = star, ...
            // Available: triangle, square, star, circle, diamond, hexagon
            readonly property var shapeNames: ["triangle", "square", "star", "circle", "diamond"]
            readonly property int shapeSize: 12 // base size of each shape
            readonly property int slotWidth: 26 // shape + gap; also the click area
            readonly property int dividerSlot: 10 // room the divider takes between the two groups
            readonly property int edgePadding: 13
            readonly property real strokeW: 1.6
            property bool expanded: wsHover.hovered
            readonly property int focusedId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1
            readonly property int collapsedWidth: 32
            readonly property int visibleCount: countShown()
            readonly property bool showDivider: anyExtraShown() // any of 6..10 visible?
            readonly property int expandedWidth: visibleCount * slotWidth + (showDivider ? dividerSlot : 0) + edgePadding * 2

            // does Hyprland currently have this workspace (it has windows, or you're on it)?
            // Hyprland drops empty workspaces, so this doubles as "has windows".
            function hasWorkspace(wsId) {
                const list = Hyprland.workspaces.values;
                for (let i = 0; i < list.length; i++) {
                    if (list[i].id === wsId)
                        return true;
                }
                return false;
            }

            // is this workspace's shape visible right now?
            function isShown(wsId) {
                return wsId <= alwaysShown || wsId === focusedId || hasWorkspace(wsId);
            }

            function countShown() {
                let n = 0;
                for (let id = 1; id <= total; id++) {
                    if (isShown(id))
                        n++;
                }
                return n;
            }

            function anyExtraShown() {
                for (let id = alwaysShown + 1; id <= total; id++) {
                    if (isShown(id))
                        return true;
                }
                return false;
            }

            function shownIds() {
                const out = [];
                for (let id = 1; id <= total; id++) {
                    if (isShown(id))
                        out.push(id);
                }
                return out;
            }

            // SVG path for a shape that fits inside an (s x s) box, with room for the stroke
            function shapePath(kind, s, sw) {
                const c = s / 2;
                const w = s - sw;
                const poly = pts => {
                    return "M " + pts.map(p => {
                        return p[0].toFixed(2) + " " + p[1].toFixed(2);
                    }).join(" L ") + " Z";
                };
                if (kind === "triangle") {
                    const top = sw / 2 + w * 0.06;
                    const bot = top + w * 0.88;
                    return poly([[c, top], [s - sw / 2, bot], [sw / 2, bot]]);
                }
                if (kind === "square") {
                    const h = w * 0.41;
                    return poly([[c - h, c - h], [c + h, c - h], [c + h, c + h], [c - h, c + h]]);
                }
                if (kind === "diamond") {
                    const h = w * 0.54;
                    return poly([[c, c - h], [c + h, c], [c, c + h], [c - h, c]]);
                }
                if (kind === "hexagon") {
                    const pts = [];
                    for (let k = 0; k < 6; k++) {
                        const a = -Math.PI / 2 + k * Math.PI / 3;
                        pts.push([c + w * 0.52 * Math.cos(a), c + w * 0.52 * Math.sin(a)]);
                    }
                    return poly(pts);
                }
                if (kind === "star") {
                    const outer = w * 0.56;
                    const inner = outer * 0.48;
                    const pts = [];
                    for (let k = 0; k < 10; k++) {
                        const a = -Math.PI / 2 + k * Math.PI / 5;
                        const rad = (k % 2 === 0) ? outer : inner;
                        // small downward shift so the star looks vertically centered
                        pts.push([c + rad * Math.cos(a), c + outer * 0.09 + rad * Math.sin(a)]);
                    }
                    return poly(pts);
                }
                // circle (also the fallback)
                const rc = w / 2;
                return "M " + (c - rc) + " " + c + " A " + rc + " " + rc + " 0 1 0 " + (c + rc) + " " + c + " A " + rc + " " + rc + " 0 1 0 " + (c - rc) + " " + c + " Z";
            }

            // sits to the left of the clock pill and follows it when it expands
            anchors.right: clockActionPill.left
            anchors.rightMargin: 10
            anchors.verticalCenter: clockActionPill.verticalCenter
            width: expanded ? expandedWidth : collapsedWidth
            height: 32
            radius: height / 2
            color: expanded ? '#e20e0e0e' : "#0e0e0e"
            border.color: "#30ffffff"
            border.width: 1
            clip: true

            HoverHandler {
                id: wsHover
            }

            // scroll over the pill to step through the visible workspaces
            // (scroll up = previous, scroll down = next; works collapsed or expanded)
            WheelHandler {
                id: wsWheel

                property real acc: 0 // collects wheel movement (one mouse notch = 120)
                property int pending: -1 // workspace we last asked for, until Hyprland catches up

                onWheel: event => {
                    acc += event.angleDelta.y;
                    const steps = Math.trunc(acc / 120);
                    if (steps === 0)
                        return;

                    acc -= steps * 120;
                    const ids = workspacePill.shownIds();
                    if (ids.length === 0)
                        return;

                    const cur = pending > 0 ? pending : workspacePill.focusedId;
                    const pos = Math.max(0, ids.indexOf(cur));
                    const next = ids[Math.max(0, Math.min(ids.length - 1, pos - steps))];
                    pendingReset.restart();
                    if (next === cur)
                        return;

                    pending = next;
                    Hyprland.dispatch('hl.dsp.focus({ workspace = "' + next + '" })');
                }
            }

            Timer {
                id: pendingReset

                interval: 300
                onTriggered: wsWheel.pending = -1
            }

            // collapsed: a single dot
            Rectangle {
                anchors.centerIn: parent
                width: 8
                height: 8
                radius: 4
                color: Theme.accent
                opacity: workspacePill.expanded ? 0 : 1
                scale: workspacePill.expanded ? 0.4 : 1

                Behavior on opacity {
                    NumberAnimation {
                        duration: 240
                        easing.type: Easing.OutCubic
                    }
                }

                Behavior on scale {
                    NumberAnimation {
                        duration: 280
                        easing.type: Easing.OutCubic
                    }
                }
            }

            // expanded: one item per visible workspace
            Row {
                id: shapeRow

                anchors.centerIn: parent
                spacing: 0
                opacity: workspacePill.expanded ? 1 : 0

                Repeater {
                    model: workspacePill.total

                    delegate: Item {
                        id: wsItem

                        readonly property int wsId: index + 1
                        readonly property string kind: workspacePill.shapeNames[index % workspacePill.shapeNames.length]
                        readonly property bool shown: workspacePill.isShown(wsId)
                        readonly property bool isActive: workspacePill.focusedId === wsId
                        readonly property bool isOccupied: workspacePill.hasWorkspace(wsId)
                        readonly property bool hot: wsMouse.containsMouse && !isActive
                        // active or has windows -> real shape; empty -> small grey dot
                        readonly property bool showShape: isActive || isOccupied
                        // the divider lives on the right edge of the last "always shown" workspace,
                        // and only appears while any of the extra workspaces are visible
                        readonly property bool hasDivider: wsId === workspacePill.alwaysShown && workspacePill.showDivider
                        // accent for the current workspace, white for ones with windows
                        readonly property color tint: isActive ? Theme.accent : "#ffffff"

                        // hidden workspaces take no room; they slide open when they appear
                        width: shown ? workspacePill.slotWidth + (hasDivider ? workspacePill.dividerSlot : 0) : 0
                        height: workspacePill.height // full-height click target
                        opacity: shown ? 1 : 0

                        // divider between the first group and the extra workspaces
                        Rectangle {
                            x: wsItem.width - workspacePill.dividerSlot / 2 - width / 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: 2
                            height: 14
                            radius: 1
                            color: "#40ffffff"
                            opacity: wsItem.hasDivider ? 1 : 0

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 240
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }

                        // empty workspace: small grey dot (turns accent + grows on hover)
                        Rectangle {
                            // stays centered in the shape's own slot, even when the item grows to fit the divider
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.horizontalCenterOffset: -Math.max(0, wsItem.width - workspacePill.slotWidth) / 2
                            width: 5
                            height: 5
                            radius: 2.5
                            color: wsItem.hot ? Theme.accent : "#666666"
                            opacity: wsItem.showShape ? 0 : 1
                            scale: (!wsItem.shown || wsItem.showShape) ? 0.4 : (wsItem.hot ? 1.5 : 1)

                            Behavior on color {
                                ColorAnimation {
                                    duration: 220
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 240
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Behavior on scale {
                                NumberAnimation {
                                    duration: 300
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }

                        // workspace with windows / current workspace: the shape
                        Shape {
                            id: wsGlyph

                            anchors.verticalCenter: parent.verticalCenter
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.horizontalCenterOffset: -Math.max(0, wsItem.width - workspacePill.slotWidth) / 2
                            width: workspacePill.shapeSize
                            height: workspacePill.shapeSize
                            preferredRendererType: Shape.CurveRenderer
                            opacity: wsItem.showShape ? 1 : 0
                            scale: (!wsItem.shown || !wsItem.showShape) ? 0.4 : (wsItem.isActive ? 1.35 : (wsItem.hot ? 1.2 : 1))

                            ShapePath {
                                fillColor: wsItem.tint
                                strokeColor: wsItem.tint
                                strokeWidth: workspacePill.strokeW
                                joinStyle: ShapePath.RoundJoin // softly rounded corners

                                PathSvg {
                                    path: workspacePill.shapePath(wsItem.kind, wsGlyph.width, workspacePill.strokeW)
                                }

                                Behavior on fillColor {
                                    ColorAnimation {
                                        duration: 220
                                        easing.type: Easing.OutCubic
                                    }
                                }

                                Behavior on strokeColor {
                                    ColorAnimation {
                                        duration: 220
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 240
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Behavior on scale {
                                NumberAnimation {
                                    duration: 320
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }

                        // click area covers the shape's slot only (not the divider)
                        MouseArea {
                            id: wsMouse

                            x: 0
                            width: Math.min(wsItem.width, workspacePill.slotWidth)
                            height: parent.height
                            enabled: workspacePill.expanded && wsItem.shown
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Hyprland.dispatch('hl.dsp.focus({ workspace = "' + wsItem.wsId + '" })')
                        }

                        Behavior on width {
                            NumberAnimation {
                                duration: 380
                                easing.type: Easing.OutCubic
                            }
                        }

                        Behavior on opacity {
                            NumberAnimation {
                                duration: 240
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: 280
                        easing.type: Easing.OutCubic
                    }
                }
            }

            Behavior on width {
                NumberAnimation {
                    duration: 420
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on color {
                ColorAnimation {
                    duration: 350
                    easing.type: Easing.OutCubic
                }
            }
        }
    }

    // ── The popup: grows out of the pill; popups slide past each other when you switch ──
    // How it stays smooth:
    //  - the window never resizes (it is as big as the biggest popup), only the card inside it does
    //  - the pages keep their size and are never scaled, so text stays sharp; a clipping viewport
    //    that follows the growing card reveals them
    //  - switching popups animates the card to its new size while the pages cross-fade and slide
    PopupWindow {
        id: actionPopup

        readonly property bool isCalendar: root.shownPopup === "calendar"
        readonly property bool isControl: root.shownPopup === "control-panel"
        readonly property bool isWallpaper: root.shownPopup === "wallpaper"
        readonly property bool isNotifications: root.shownPopup === "notifications"
        readonly property bool isScreenshot: root.shownPopup === "screenshot"
        readonly property bool isClipboard: root.shownPopup === "clipboard"
        readonly property bool isColorPicker: root.shownPopup === "color-picker"

        // content size per popup (what the page itself gets); the card adds the padding around it
        readonly property int controlMaxContent: 640
        readonly property int controlContentH: (isControl && contentLoader.item) ? Math.min(controlMaxContent, Math.round(contentLoader.item.implicitHeight)) : 338
        readonly property int pageW: isCalendar ? 640 : isControl ? 600 : isWallpaper ? 560 : isNotifications ? 380 : isScreenshot ? 400 : isClipboard ? 380 : isColorPicker ? 560 : 300
        readonly property int pageH: isCalendar ? 340 : isControl ? controlContentH : isWallpaper ? 456 : isNotifications ? 440 : isScreenshot ? 228 : isClipboard ? 460 : isColorPicker ? 256 : 260
        readonly property int cardWidth: pageW + 2 * root.popupPadding
        readonly property int cardHeight: pageH + 2 * root.popupPadding

        // The window starts at the top of the screen (over the pill), so the card
        // has room to slide down out of it. Padding keeps the overshoot from clipping.
        readonly property int padX: 32
        readonly property int topPad: mainBar.implicitHeight
        readonly property int bottomPad: 56
        // the window is sized for the biggest popup and stays that size
        readonly property int maxCardWidth: 640 + 2 * root.popupPadding
        readonly property int maxCardHeight: controlMaxContent + 2 * root.popupPadding

        visible: root.popupVisible && mainBar.width > 0
        color: "transparent"
        implicitWidth: maxCardWidth + padX * 2
        implicitHeight: topPad + maxCardHeight + bottomPad
        anchor.window: mainBar
        anchor.rect.x: Math.round((mainBar.width - implicitWidth) / 2)
        anchor.rect.y: 0
        anchor.rect.width: implicitWidth
        anchor.rect.height: implicitHeight

        Item {
            id: popupCard

            // 0 = tucked into the pill, 1 = fully open (a touch past 1 while it settles)
            property real progress: 0
            // how far above its resting place the card starts (px). Keep <= topPad.
            readonly property real slideDistance: 44
            // how much of its final size the background has right now (grows out of the top-center)
            readonly property real sx: 0.25 + 0.75 * Math.max(0, progress)
            readonly property real sy: 0.12 + 0.88 * Math.max(0, progress)

            anchors.top: parent.top
            anchors.topMargin: actionPopup.topPad - slideDistance * (1 - progress) // SLIDE
            anchors.horizontalCenter: parent.horizontalCenter
            width: actionPopup.cardWidth
            height: actionPopup.cardHeight
            opacity: Math.min(1, Math.max(0, progress) * 2.5)

            // switching popups: the card glides to the new size instead of snapping
            Behavior on width {
                enabled: root.switchingPopup

                NumberAnimation {
                    duration: 420
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on height {
                enabled: root.switchingPopup

                NumberAnimation {
                    duration: 420
                    easing.type: Easing.OutCubic
                }
            }

            // open: one smooth ease out with a soft overshoot (no stop-and-go between two animations)
            NumberAnimation {
                id: openAnim

                target: popupCard
                property: "progress"
                to: 1
                duration: 520
                easing.type: Easing.OutBack
                easing.overshoot: 0.7
            }

            // close: slides back up and shrinks into the pill
            NumberAnimation {
                id: closeAnim

                target: popupCard
                property: "progress"
                to: 0
                duration: 340
                easing.type: Easing.InOutCubic
                onFinished: {
                    root.popupVisible = false;
                    root.shownPopup = "";
                }
            }

            // switched popups while the card was still opening/closing: finish opening
            NumberAnimation {
                id: settleAnim

                target: popupCard
                property: "progress"
                to: 1
                duration: 300
                easing.type: Easing.OutCubic
            }

            // one progress value drives both pages
            NumberAnimation {
                id: pageSlideAnim

                target: root
                property: "pageProgress"
                from: 0
                to: 1
                duration: 420
                easing.type: Easing.OutCubic
                onFinished: {
                    root.switchingPopup = false;
                    root.previousPopup = "";
                    root.pageProgress = 1;
                }
            }

            // ── Background: resized (not scaled), so the corners stay round while it grows ──
            Rectangle {
                id: bg

                anchors.horizontalCenter: parent.horizontalCenter
                y: 0
                width: popupCard.width * popupCard.sx
                height: popupCard.height * popupCard.sy
                radius: root.popupRadius
                color: "#0e0e0e"
                border.color: "#30ffffff"
                border.width: 1
            }

            // ── Viewport: the padded part of the background; it clips the pages ──
            Item {
                id: pageViewport

                // content fades in once the card has grown, and out first on close
                readonly property real contentOpacity: Math.max(0, Math.min(1, (popupCard.progress - 0.3) / 0.5))

                x: (popupCard.width - bg.width) / 2 + root.popupPadding
                y: root.popupPadding
                width: Math.max(0, bg.width - 2 * root.popupPadding)
                height: Math.max(0, bg.height - 2 * root.popupPadding)
                clip: true

                // The holder keeps the pages at their final spot on the card, whatever the viewport does
                Item {
                    id: pageHolder

                    // how far the pages travel sideways when you switch
                    readonly property real travel: width * 0.3

                    x: -(popupCard.width - bg.width) / 2
                    y: 0
                    width: popupCard.width - 2 * root.popupPadding
                    height: popupCard.height - 2 * root.popupPadding

                    // previous popup slides out and fades away
                    Loader {
                        id: previousPage

                        width: root.prevPageW
                        height: root.prevPageH
                        active: root.switchingPopup && root.previousPopup !== ""
                        source: root.popupSource(root.previousPopup)
                        x: (pageHolder.width - width) / 2 - (root.switchingPopup ? root.switchDirection * root.pageProgress * pageHolder.travel : 0)
                        opacity: pageViewport.contentOpacity * (root.switchingPopup ? Math.max(0, 1 - root.pageProgress * 1.8) : 0)
                        onLoaded: {
                            if (root.shellPopups.indexOf(root.previousPopup) >= 0)
                                item.shell = root;
                        }
                        onStatusChanged: {
                            if (status === Loader.Error)
                                console.error("Failed to load previous popup:", source);
                        }
                    }

                    // new popup slides in and fades up
                    Loader {
                        id: contentLoader

                        width: actionPopup.pageW
                        height: actionPopup.pageH
                        active: root.shownPopup !== ""
                        source: root.popupSource(root.shownPopup)
                        x: (pageHolder.width - width) / 2 + (root.switchingPopup ? root.switchDirection * (1 - root.pageProgress) * pageHolder.travel : 0)
                        opacity: pageViewport.contentOpacity * (root.switchingPopup ? Math.min(1, root.pageProgress * 1.8) : 1)
                        onLoaded: {
                            if (root.shellPopups.indexOf(root.shownPopup) >= 0)
                                item.shell = root;
                        }
                        onStatusChanged: {
                            if (status === Loader.Error)
                                console.error("Failed to load popup:", source);
                        }
                    }
                }
            }
        }

        // Only the resting card takes mouse input, so the empty area over the pill
        // (and the unused part of the window) stays clickable.
        mask: Region {
            x: Math.round((actionPopup.implicitWidth - popupCard.width) / 2)
            y: actionPopup.topPad
            width: popupCard.width
            height: popupCard.height
        }
    }
}
