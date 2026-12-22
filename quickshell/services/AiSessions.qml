pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.utils 1.0 as Utils

// AI sessions and the short "needs you" message. Data comes from one helper.
Singleton {
  id: root

  // Tests replace the helper with a script.
  readonly property string helper: Quickshell.env("SHELL_AI_SESSIONS") || Quickshell.shellPath("bin/ai-sessions.py")

  property var sessions: []
  property bool loaded: false
  readonly property var counts: Utils.Sessions.counts(sessions)

  // The session the message is about; null when there is no message.
  property var notice: null

  function apply(line) {
    const next = Utils.Sessions.parse(line);
    if (!next) return;
    const fresh = Utils.Sessions.newlyWaiting(loaded ? sessions : null, next, Niri.focusedWindow());
    sessions = next;
    loaded = true;
    if (fresh) {
      notice = fresh;
      noticeTimer.restart();
    } else if (notice) {
      // Gone as soon as it is answered.
      const current = Utils.Sessions.find(next, notice.id);
      notice = current && current.state === "needs" ? current : null;
    }
    waybar.setText(Utils.Sessions.waybar(next) + "\n");
  }

  function dismiss() {
    notice = null;
  }

  function jump(id) {
    if (notice && notice.id === id) dismiss();
    Quickshell.execDetached([root.helper, "jump", id]);
  }

  // Sessions are ordered with the longest wait first.
  function jumpToWaiting() {
    if (counts.needs > 0) jump(sessions[0].id);
  }

  property Process stream: Process {
    id: stream
    command: [root.helper]
    running: true
    stdout: SplitParser {
      onRead: (line) => root.apply(line)
    }
    onExited: restartTimer.restart()
  }

  property Timer restartTimer: Timer {
    id: restartTimer
    interval: 5000
    onTriggered: stream.running = true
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
