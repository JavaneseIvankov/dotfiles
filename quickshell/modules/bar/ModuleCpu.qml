import QtQuick
import Quickshell.Io
import qs.utils 1.0 as Utils

// waybar cpu: format "{usage}% ", tooltip false.
BarModule {
  id: root

  property var prevSample: null
  property int usage: 0

  text: Utils.Format.cpuText(root.usage)

  property Process sampler: Process {
    id: sampler
    command: ["sh", "-c", "head -1 /proc/stat"]
    stdout: StdioCollector {
      onStreamFinished: {
        var cur = Utils.Format.parseProcStat(text);
        if (!cur) return;
        if (root.prevSample) root.usage = Utils.Format.cpuUsage(root.prevSample, cur);
        root.prevSample = cur;
      }
    }
  }

  property Timer poll: Timer {
    interval: 2000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: sampler.running = true
  }
}
