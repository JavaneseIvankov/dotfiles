pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils as Utils

// Workspace / window state driven by niri's IPC event stream (no polling).
// niri emits WorkspacesChanged + WindowsChanged immediately on connect, so the
// initial state arrives over the same stream.
Singleton {
  id: root

  property var state: Utils.Format.niriInitialState()
  property bool connected: false

  function workspacesOnOutput(output) {
    return Utils.Format.workspacesForOutput(root.state, output);
  }

  function windowsOnOutput(output) {
    return Utils.Format.windowsForOutput(root.state, output);
  }

  function focusWindow(id) {
    Quickshell.execDetached(["niri", "msg", "action", "focus-window", "--id", String(id)]);
  }

  // niri has no "focus workspace by id": go to its output first, then by number.
  function focusWorkspace(workspace) {
    Quickshell.execDetached(["sh", "-c", 'niri msg action focus-monitor "$1" && niri msg action focus-workspace "$2"', "sh",
      workspace.output, String(workspace.idx)]);
  }

  function focusedWindow() {
    return Utils.Format.focusedWindow(root.state);
  }

  function applyEvent(event) {
    if (!event) return;
    root.state = Utils.Format.applyNiriEvent(root.state, event);
  }

  property Process stream: Process {
    id: stream
    command: ["niri", "msg", "--json", "event-stream"]
    running: !restartTimer.running
    stdout: SplitParser {
      onRead: (line) => {
        var event = Utils.Format.parseNiriLine(line);
        if (event) root.applyEvent(event);
      }
    }
    onStarted: root.connected = true
    // Also when it could not be started at all, which `exited` does not tell.
    onRunningChanged: {
      if (running || restartTimer.running) return;
      root.connected = false;
      restartTimer.restart();
    }
  }

  property Timer restartTimer: Timer {
    id: restartTimer
    interval: 1000
  }
}
