pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.utils as Utils

// ActivityWatch beside the "Now" panel, through scripts/activity.sh: when somebody was at the
// laptop comes from there, and what was tracked goes there. Without it, or switched off
// ("activitywatch off"), nothing is missing. Only FocusMode reads it.
Singleton {
  id: root

  // Tests replace the program behind it.
  readonly property string control: Quickshell.env("SHELL_ACTIVITY") || `${Quickshell.env("HOME")}/scripts/activity.sh`
  readonly property bool on: Focus.settings.watch

  // Of the last half day: [{ since, until, here }], or null when nobody knows.
  property var known: null
  property var owed: [] // days it has not heard everything of yet

  // The panel opens.
  function refresh() {
    if (!on || asking.running) return;
    const at = Date.now();
    asking.command = [control, "presence", String(at - 13 * 3600000), String(at)];
    asking.running = true;
    if (owed.length) soon.restart();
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

  // A moment after something changed there: more may follow, and the files have to be written.
  function owe(days) {
    owed = owed.concat(days.filter((day) => day && !owed.includes(day))).sort();
    soon.restart();
  }

  Connections {
    target: Focus
    function onLogChanged() { root.owe([Focus.day]); }
    function onBeforeChanged() { root.owe([Focus.yesterday]); }
  }

  // It may have been off for some days.
  Component.onCompleted: {
    const week = [Utils.Focus.dayOf(Date.now())];
    while (week.length < 7) week.push(Utils.Focus.dayBefore(week[week.length - 1]));
    owe(week);
  }

  Timer {
    id: soon
    interval: 3000
    onTriggered: {
      if (!root.on || !root.owed.length) return;
      if (telling.running) return void restart();
      telling.days = root.owed;
      root.owed = [];
      telling.command = [root.control, "publish"].concat(telling.days);
      telling.running = true;
    }
  }

  Process {
    id: telling
    property var days: []
    property bool heard: false
    onExited: (code) => heard = code === 0
    onRunningChanged: {
      if (running) return;
      if (!heard) root.owed = root.owed.concat(days.filter((day) => !root.owed.includes(day))).sort(); // with the next one, or when the panel opens
      heard = false;
    }
  }
}
