pragma Singleton

import QtQuick
import Quickshell

// Which bar is in use. scripts/bar.sh writes the file: "quickshell dock",
// "quickshell float" or "waybar".
Singleton {
  id: root

  readonly property var words: file.text().trim().split(/\s+/)
  readonly property bool enabled: words[0] === "quickshell"
  readonly property bool floating: words[1] === "float"
  property bool hidden: false
  readonly property bool shown: enabled && !hidden

  function toggle() {
    hidden = !hidden;
  }

  // The first choice also creates the folder, which cannot be watched before that.
  function reload() {
    file.reload();
  }

  StateFile { id: file; name: "bar" }
}
