pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// ActivityWatch beside the "Now" panel, through scripts/activity.sh: when somebody was at the
// laptop comes from there, and what was tracked goes there. Without it, or switched off
// ("activitywatch off"), nothing is missing. Only FocusMode reads it.
Singleton {
  id: root

  // Tests replace the program behind it.
  readonly property string control: Quickshell.env("SHELL_ACTIVITY") || `${Quickshell.env("HOME")}/scripts/activity.sh`
  readonly property bool on: Focus.settings.watch

  // Of the last twelve hours: [{ since, until, here }], or null when nobody knows.
  property var known: null
  property bool owed: true // it has not heard everything yet

  // The panel opens.
  function refresh() {
    if (!on || asking.running) return;
    const at = Date.now();
    asking.command = [control, "presence", String(at - 43200000), String(at)];
    asking.running = true;
    if (owed) soon.restart();
  }

  onOnChanged: {
    known = null;
    if (on) soon.restart();
  }

  Process {
    id: asking
    stdout: StdioCollector { id: answer }
    onExited: (code) => {
      let found = null;
      try { if (code === 0) found = JSON.parse(answer.text); } catch (error) { }
      root.known = root.on && Array.isArray(found) ? found : null;
    }
  }

  // Today and yesterday, a moment after something changed there: more may follow, and the
  // files have to be written.
  Connections {
    target: Focus
    function onLogChanged() { root.owed = true; soon.restart(); }
    function onBeforeChanged() { root.owed = true; soon.restart(); }
  }

  Timer {
    id: soon
    interval: 3000
    onTriggered: {
      if (!root.on || !Focus.day || !root.owed) return;
      if (telling.running) return void restart();
      root.owed = false;
      telling.command = [root.control, "publish", Focus.yesterday, Focus.day];
      telling.running = true;
    }
  }

  Process {
    id: telling
    property bool heard: false
    onExited: (code) => heard = code === 0
    onRunningChanged: {
      if (!running && !heard) root.owed = true; // told again with the next one, or when the panel opens
      heard = false;
    }
  }
}
