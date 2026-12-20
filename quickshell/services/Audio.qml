pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils 1.0 as Utils

Singleton {
  id: root

  property int volume: 0
  property bool muted: false
  property int sourceVolume: 0
  property bool sourceMuted: false

  function openMixer() {
    Quickshell.execDetached(["pavucontrol"]);
  }

  Process {
    id: sampler
    command: ["sh", "-c",
      "wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null; echo ---; "
      + "wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null"]
    stdout: StdioCollector {
      onStreamFinished: {
        var parts = String(text).split("---");
        var sink = Utils.Format.parseWpctlVolume(parts[0]);
        if (sink) { root.volume = sink.volume; root.muted = sink.muted; }
        var src = Utils.Format.parseWpctlVolume(parts.length > 1 ? parts[1] : "");
        if (src) { root.sourceVolume = src.volume; root.sourceMuted = src.muted; }
      }
    }
  }

  Timer {
    interval: 2000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: sampler.running = true
  }
}
