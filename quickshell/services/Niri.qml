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

  property var state: Utils.Niri.niriInitialState()

  // Where a shortcut opens something.
  readonly property var focusedScreen: {
    const output = root.state.workspaces.find((one) => one.is_focused)?.output;
    const screens = Array.from(Quickshell.screens);
    return screens.find((screen) => screen.name === output) ?? screens[0] ?? null;
  }

  function workspacesOnOutput(output) {
    return Utils.Niri.workspacesForOutput(root.state, output);
  }

  function windowsOnOutput(output) {
    return Utils.Niri.windowsForOutput(root.state, output);
  }

  function focusWindow(id) {
    Quickshell.execDetached(["niri", "msg", "action", "focus-window", "--id", String(id)]);
  }

  // One without arguments of its own, or with a number: "focus-workspace 2".
  function act(action) {
    Quickshell.execDetached(["niri", "msg", "action"].concat(action.split(" ")));
  }

  function closeWindow(id) {
    Quickshell.execDetached(["niri", "msg", "action", "close-window", "--id", String(id)]);
  }

  // To the workspace that has the focus, also from another output, and focus it.
  function bringWindow(id) {
    const here = root.state.workspaces.find((one) => one.is_focused);
    if (!here) return;
    Quickshell.execDetached(["sh", "-c",
      'niri msg action move-window-to-monitor --id "$1" "$2"; niri msg action move-window-to-workspace --window-id "$1" --focus false "$3" && niri msg action focus-window --id "$1"',
      "sh", String(id), here.output, String(here.idx)]);
  }

  // niri has no "focus workspace by id": go to its output first, then by number.
  function focusWorkspace(workspace) {
    Quickshell.execDetached(["sh", "-c", 'niri msg action focus-monitor "$1" && niri msg action focus-workspace "$2"', "sh",
      workspace.output, String(workspace.idx)]);
  }

  function focusedWindow() {
    return Utils.Niri.focusedWindow(root.state);
  }

  function applyEvent(event) {
    if (!event) return;
    root.state = Utils.Niri.applyNiriEvent(root.state, event);
  }

  property Process stream: Process {
    id: stream
    command: ["niri", "msg", "--json", "event-stream"]
    running: !restartTimer.running
    stdout: SplitParser {
      onRead: (line) => {
        var event = Utils.Niri.parseNiriLine(line);
        if (event) root.applyEvent(event);
      }
    }
    // Also when it could not be started at all, which `exited` does not tell.
    onRunningChanged: if (!running && !restartTimer.running) restartTimer.restart()
  }

  property Timer restartTimer: Timer {
    id: restartTimer
    interval: 1000
  }
}
