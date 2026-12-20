import QtQuick
import Quickshell.Io
import qs.utils 1.0 as Utils

// waybar memory: format "{}% ".
BarModule {
  id: root

  property int percent: 0

  text: Utils.Format.memoryText(root.percent)

  property Process sampler: Process {
    id: sampler
    command: ["sh", "-c", "cat /proc/meminfo"]
    stdout: StdioCollector {
      onStreamFinished: {
        var info = Utils.Format.parseMeminfo(text);
        if (!info) return;
        root.percent = Utils.Format.memoryPercent(info);
      }
    }
  }

  property Timer poll: Timer {
    interval: 3000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: sampler.running = true
  }
}
