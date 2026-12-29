pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.utils as Utils

// AI sessions and the short "needs you" message. Data comes from one helper.
Singleton {
  id: root

  // Tests replace the helper with a script.
  readonly property string helper: Quickshell.env("SHELL_AI_SESSIONS") || Quickshell.shellPath("bin/ai-sessions.py")

  property var sessions: []
  property bool loaded: false
  // "failed" from the moment the helper stops until it reports again.
  property string status: "starting"
  readonly property var counts: Utils.Sessions.counts(sessions)

  // The session the message is about; null when there is no message. None comes while
  // something is being done: then the count in the bar is enough.
  property var notice: null
  // Something else uses the centre, set by shell.qml. The message waits for it, and its time
  // begins when it can be read.
  property bool busy: false
  readonly property string shown: notice && !busy ? notice.id : ""
  property real since: 0
  onShownChanged: {
    since = Date.now();
    if (shown) noticeTimer.restart();
    else noticeTimer.stop();
  }

  // Who called just now, "" for nobody. Not when it came while the hand was on its way.
  function caller() {
    return Date.now() - since >= 400 ? shown : "";
  }

  Connections {
    target: Focus
    function onNowChanged() { if (Focus.now) root.dismiss(); }
  }

  // You went there yourself, perhaps while it waited for a panel to close.
  readonly property var front: Niri.focusedWindow()
  onFrontChanged: if (notice && Utils.Sessions.isWatched(notice, front)) dismiss()

  function apply(line) {
    const next = Utils.Sessions.parse(line);
    if (!next) return;
    const fresh = Utils.Sessions.newlyWaiting(loaded ? sessions : null, next, Niri.focusedWindow());
    sessions = next;
    loaded = true;
    status = "ok";
    if (fresh && !Focus.now) notice = fresh;
    else if (notice) {
      // Gone as soon as it is answered.
      const current = Utils.Sessions.find(next, notice.id);
      notice = current && current.state === "needs" ? current : null;
    }
    waybar.setText(Utils.Sessions.waybar(next) + "\n");
  }

  // Rather no list than an old one. What is waiting when it returns is not news.
  function lose() {
    sessions = [];
    loaded = false;
    status = "failed";
    notice = null;
    restartTimer.restart();
  }

  function dismiss() {
    notice = null;
  }

  function jump(id) {
    if (notice && notice.id === id) dismiss();
    Quickshell.execDetached([root.helper, "jump", id]);
  }

  // The one the message names, or else the longest wait: they are ordered like that.
  function jumpToWaiting() {
    if (counts.needs > 0) jump(caller() || sessions[0].id);
  }

  property Process stream: Process {
    id: stream
    command: [root.helper]
    running: !restartTimer.running
    stdout: SplitParser {
      onRead: (line) => root.apply(line)
    }
    // Also when it could not be started at all, which `exited` does not tell.
    onRunningChanged: if (!running && !restartTimer.running) root.lose()
  }

  property Timer restartTimer: Timer {
    id: restartTimer
    interval: 5000
  }

  property Timer noticeTimer: Timer {
    id: noticeTimer
    interval: 10000
    onTriggered: root.dismiss()
  }

  // Waybar follows this file until the new bar replaces it.
  property FileView waybar: FileView {
    id: waybar
    path: `${Quickshell.env("XDG_RUNTIME_DIR")}/ai-sessions.waybar`
    printErrors: false
  }
}
