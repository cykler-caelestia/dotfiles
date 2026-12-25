pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// the run itself. runner.py owns the pty and outlives this window, so closing
// the installer mid-install does not kill it -- reopening picks the run back up
// from the same events file.
Singleton {
    id: root

    readonly property string dir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/cykler-install"
    readonly property string src: Qt.resolvedUrl("..").toString().replace("file://", "").replace(/\/$/, "")
    // the shell's checkout, which install.sh fetches before it opens this window: the font and the
    // screenshots are the shell's, so they are read from there rather than kept twice
    readonly property string shellDir: Quickshell.env("CAELESTIA_SHELL_DIR") || `${Quickshell.env("HOME")}/novae`

    // "" idle, else the phase the runner last reported
    property string phase: ""
    property string phaseText: ""
    property real progress: 0
    property bool authok: false
    property bool finished: false
    property int code: -1
    property string reason: ""
    property var warnings: []
    property bool cancelled: false
    // whether anything starts the shell at the next login
    property bool autostarts: false

    // the question on screen, or null
    property var ask: null
    // the last line the pty drew but has not ended
    property string live: ""

    readonly property bool running: root.phase !== "" && !root.finished
    readonly property bool ok: root.finished && root.code === 0 && !root.cancelled

    // a model rather than an array: appending to it adds one row, where a new array makes the
    // list rebuild itself on every line of a build that prints thousands
    readonly property ListModel log: ListModel {}
    readonly property int logMax: 2000

    signal lineLogged(string text)

    function start(args: var): void {
        root.log.clear();
        events.running = false;
        root.finished = false;
        root.cancelled = false;
        root.autostarts = false;
        root.code = -1;
        root.reason = "";
        root.progress = 0;
        root.phase = "auth";
        root.phaseText = "Asking for your password";
        wipe.command = ["sh", "-c", "rm -rf \"$1\" && mkdir -p \"$1\" && : > \"$1/events.jsonl\"", "sh", root.dir];
        wipe.argsAfter = args;
        wipe.running = true;
    }

    function answer(value: string): void {
        if (!root.ask)
            return;
        const msg = JSON.stringify({
            "n": root.ask.n,
            "value": value
        });
        Quickshell.execDetached(["sh", "-c", "printf '%s\\n' \"$1\" >> \"$2\"", "sh", msg, root.dir + "/answers"]);
        root.ask = null;
    }

    function cancel(): void {
        Quickshell.execDetached(["sh", "-c", "printf '%s\\n' '{\"cancel\":true}' >> \"$1\"", "sh", root.dir + "/answers"]);
    }

    // a fresh runtime dir first: a stale events file would replay last time's run
    Process {
        id: wipe

        property var argsAfter: []

        onExited: (code) => {
            if (code !== 0)
                return;
            events.command = ["tail", "-n", "+1", "-f", root.dir + "/events.jsonl"];
            events.running = true;
            // -- first: the flags past it are install.sh's, not the runner's
            // NOTE(fork): CYKLER_INSTALLER_DEMO=1 plays back a made-up install instead, for filming
            runner.command = ["python3", "-I", Qt.resolvedUrl(Quickshell.env("CYKLER_INSTALLER_DEMO") === "1" ? "demo-runner.py" : "runner.py").toString().replace("file://", ""), "--src", root.src, "--dir", root.dir, "--"].concat(wipe.argsAfter);
            runner.running = true;
        }
    }

    Process {
        id: runner

        stderr: StdioCollector {
            id: runnerErr
        }

        // the runner writes its own exit event, so landing here with nothing
        // said means it died before it could open the events file at all
        onExited: (code) => {
            if (root.finished || code === 0)
                return;
            const err = runnerErr.text.trim();
            root.code = code;
            root.live = "";
            root.ask = null;
            root.reason = err !== "" ? err.split("\n").pop() : "The install could not be started (exit " + code + ")";
            root.finished = true;
        }
    }

    // one json object a line, appended as the install talks. followed with tail, so each line is
    // read once: reading the whole file again for every line froze the window partway through
    Process {
        id: events

        stdout: SplitParser {
            onRead: (raw) => {
                if (raw.trim() === "")
                    return;
                try {
                    root.take(JSON.parse(raw));
                } catch (e) {
                }
            }
        }
    }

    function take(ev: var): void {
        switch (ev.e) {
        case "phase":
            root.phase = ev.phase;
            root.phaseText = ev.text;
            root.progress = ev.p;
            break;
        case "progress":
            root.progress = ev.p;
            break;
        case "authok":
            root.authok = true;
            break;
        case "line":
            root.log.append({
                "line": ev.text
            });
            // the whole log is in install.log; the window only keeps the end of it
            if (root.log.count > root.logMax)
                root.log.remove(0, root.log.count - root.logMax);
            root.lineLogged(ev.text);
            break;
        case "note":
            if (ev.text === "autostarts")
                root.autostarts = true;
            break;
        case "live":
            root.live = ev.text;
            break;
        case "ask":
            root.ask = ev;
            break;
        case "unask":
        case "answered":
            if (root.ask && root.ask.n === ev.n)
                root.ask = null;
            break;
        case "cancelled":
            root.cancelled = true;
            break;
        case "exit":
            root.finished = true;
            root.code = ev.code;
            root.reason = ev.reason || "";
            root.warnings = ev.warnings || [];
            root.live = "";
            root.ask = null;
            if (ev.code === 0 && !ev.cancelled)
                root.progress = 1;
            break;
        }
    }
}
