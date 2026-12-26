pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Whether someone is at the keyboard or the pointer, and since when without a real break.
// A film is nobody, although it keeps the screen on.
Singleton {
  id: root

  readonly property bool away: monitor.isIdle || lost
  // Tests cannot sit here for half an hour, or be away for five minutes.
  property real since: Date.now() - Number(Quickshell.env("SHELL_PRESENT_MINUTES") || 0) * 60000
  readonly property int wait: Number(Quickshell.env("SHELL_AWAY_SECONDS") || 300)

  // Somebody is here again, who left then. When they left is kept in a file: the shell may
  // start again meanwhile, and only learns after a moment whether anybody is there.
  signal returned(real left)
  property real left: 0
  property bool lost: false

  function reset() {
    since = Date.now();
  }

  onAwayChanged: {
    if (away) {
      if (!lost) left = Date.now() - wait * 1000;
      kept.setText(`${left}\n`);
      return;
    }
    const then = left;
    left = 0;
    kept.setText("");
    reset();
    if (then) returned(then);
  }

  IdleMonitor {
    id: monitor
    timeout: root.wait
    respectInhibitors: false
  }

  IdleMonitor {
    id: touch
    enabled: root.lost
    timeout: 1
    respectInhibitors: false
    onIsIdleChanged: if (!isIdle) root.lost = false
  }
  Timer {
    running: root.lost
    interval: 3000
    onTriggered: if (!touch.isIdle) root.lost = false
  }

  FileView {
    id: kept
    path: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/dotfiles-shell/away.since`
    blockLoading: true
    printErrors: false
  }

  Component.onCompleted: {
    const then = Number(kept.text().trim());
    if (!(then > 0) || then > Date.now() || Date.now() - then > 86400000) return;
    left = then;
    lost = true;
  }
}
