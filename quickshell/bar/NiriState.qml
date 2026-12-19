import QtQuick
import Quickshell
import Quickshell.Io
import "Format.js" as F

// Workspace / window state driven by niri's IPC event stream (no polling).
// niri emits WorkspacesChanged + WindowsChanged immediately on connect, so the
// initial state arrives over the same stream.
QtObject {
  id: root

  property var state: F.niriInitialState()
  property bool connected: false

  readonly property var workspaces: state.workspaces || []
  readonly property var windows: state.windows || []

  function workspacesOnOutput(output) {
    return F.workspacesForOutput(root.state, output);
  }

  function focusedWindow() {
    return F.focusedWindow(root.state);
  }

  function applyEvent(event) {
    if (!event) return;
    root.state = F.applyNiriEvent(root.state, event);
  }

  property Process stream: Process {
    id: stream
    command: ["niri", "msg", "--json", "event-stream"]
    running: true
    stdout: SplitParser {
      onRead: (line) => {
        var event = F.parseNiriLine(line);
        if (event) root.applyEvent(event);
      }
    }
    onStarted: root.connected = true
    onExited: {
      root.connected = false;
      restartTimer.restart();
    }
  }

  property Timer restartTimer: Timer {
    id: restartTimer
    interval: 1000
    repeat: false
    onTriggered: stream.running = true
  }
}
