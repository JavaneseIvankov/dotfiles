pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils 1.0 as Utils

Singleton {
  id: root

  property var status: ({ connected: false })

  Process {
    id: sampler
    command: ["sh", "-c",
      "host=${MPD_HOST:-127.0.0.1}; port=${MPD_PORT:-6600}; " +
      "printf 'status\\ncurrentsong\\nclose\\n' | nc -w 2 \"$host\" \"$port\" 2>/dev/null"]
    stdout: StdioCollector {
      onStreamFinished: {
        var map = Utils.Format.parseMpdLines(text);
        root.status = Utils.Format.mpdState(map);
      }
    }
  }

  Timer {
    interval: 5000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: sampler.running = true
  }
}
