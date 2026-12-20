import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam

Scope {
    id: root

    // ── Settings ────────────────────────────────────────────────────
    // FIRST TIME? Set this to something like 20. The lock then unlocks itself after that
    // many seconds, so a mistake can't lock you out. Put it back to 0 once unlocking with
    // your password works.
    readonly property int testUnlockSeconds: 0

    // false: use the password-only PAM config in lockscreen/pam (simple and predictable)
    // true:  use your system's "login" PAM stack (faillock, fingerprint prompts, ...)
    readonly property bool useSystemPam: false

    // ── State shared by the lock surfaces (there is one per monitor) ─
    readonly property bool locked: sessionLock.locked
    property string currentText: ""   // what has been typed so far
    property bool busy: false         // PAM is checking the password
    property bool failed: false       // the last attempt failed
    property string failMessage: ""
    property int failTick: 0          // goes up on every failure (triggers the shake)
    property bool leaving: false      // playing the unlock fade-out
    property string wallpaper: ""     // current wallpaper path, for the background
    property bool hasFace: false      // does ~/.face exist (avatar photo)
    property int testRemaining: 0     // seconds left in test mode (0 = test mode off)

    onCurrentTextChanged: {
        if (currentText !== "")
            failed = false;
    }

    // ── Locking / unlocking ─────────────────────────────────────────
    function lock() {
        if (sessionLock.locked)
            return;
        currentText = "";
        busy = false;
        failed = false;
        leaving = false;
        wallpaperProc.running = true;
        faceProc.running = true;
        sessionLock.locked = true;
        if (testUnlockSeconds > 0) {
            testRemaining = testUnlockSeconds;
            testTimer.restart();
        }
    }

    // fade out first, then release the lock
    function unlock() {
        if (!sessionLock.locked || leaving)
            return;
        testTimer.stop();
        testRemaining = 0;
        currentText = "";
        leaving = true;
        outroTimer.restart();
    }

    function tryUnlock() {
        if (!sessionLock.locked || busy || leaving || currentText === "")
            return;
        busy = true;
        failed = false;
        pam.start();
    }

    // ── Password check ──────────────────────────────────────────────
    PamContext {
        id: pam

        // the folder is resolved relative to this file: lockscreen/pam/password.conf
        configDirectory: root.useSystemPam ? "/etc/pam.d" : "pam"
        config: root.useSystemPam ? "login" : "password.conf"

        onPamMessage: {
            if (responseRequired)
                respond(root.currentText);
        }

        onCompleted: result => {
            root.busy = false;
            root.currentText = "";

            if (result === PamResult.Success) {
                root.failed = false;
                root.unlock();
                return;
            }

            if (result === PamResult.MaxTries)
                root.failMessage = "Too many attempts";
            else if (result === PamResult.Error)
                root.failMessage = "Authentication error";
            else
                root.failMessage = "Wrong password";

            root.failed = true;
            root.failTick++;
        }
    }

            Timer {
        id: outroTimer
        interval: 320
        onTriggered: {
            sessionLock.locked = false;
            root.leaving = false;
            reloadTimer.restart();
        }
    }

    // restart the shell once the lock has been released
    Timer {
        id: reloadTimer
        interval: 150   // let the compositor process the unlock first
        onTriggered: Quickshell.reload(true)
    }
 
    // test mode: unlock by itself after testUnlockSeconds
    Timer {
        id: testTimer
        interval: 1000
        repeat: true
        onTriggered: {
            root.testRemaining -= 1;
            if (root.testRemaining <= 0) {
                stop();
                root.unlock();
            }
        }
    }
    

    // current wallpaper, for the blurred background
    Process {
        id: wallpaperProc
        command: ["sh", Quickshell.env("HOME") + "/.config/quickshell/scripts/set-wallpaper.sh", "--current"]
        stdout: StdioCollector {
            onStreamFinished: root.wallpaper = this.text.trim()
        }
    }

    Process {
        id: faceProc
        command: ["sh", "-c", "[ -f \"$HOME/.face\" ] && echo yes"]
        stdout: StdioCollector {
            onStreamFinished: root.hasFace = this.text.trim() === "yes"
        }
    }

    // qs ipc call lock lock      -> lock the screen (keybinds, hypridle)
    // qs ipc call lock unlock    -> RECOVERY HATCH: run it from a TTY if you're ever stuck.
    //                               Delete this function once you trust the lock; anyone who
    //                               can log in as you on a TTY has your files anyway.
    IpcHandler {
        target: "lock"

        function lock(): void {
            root.lock();
        }

        function unlock(): void {
            root.unlock();
        }

        function isLocked(): bool {
            return sessionLock.locked;
        }
    }

    WlSessionLock {
        id: sessionLock

        WlSessionLockSurface {
            color: "#0e0e0e"

            LockSurface {
                anchors.fill: parent
                context: root
            }
        }
    }
}