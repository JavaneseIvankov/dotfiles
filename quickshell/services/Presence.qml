pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Wayland

// Whether someone is at the keyboard or the pointer, and since when without a real break.
// A film is nobody, although it keeps the screen on.
Singleton {
  id: root

  readonly property bool away: monitor.isIdle
  // Tests cannot sit here for half an hour, or be away for five minutes.
  property real since: Date.now() - Number(Quickshell.env("SHELL_PRESENT_MINUTES") || 0) * 60000

  function reset() {
    since = Date.now();
  }

  onAwayChanged: if (!away) reset()

  IdleMonitor {
    id: monitor
    timeout: Number(Quickshell.env("SHELL_AWAY_SECONDS") || 300)
    respectInhibitors: false
  }
}
