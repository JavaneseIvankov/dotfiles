pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Default speaker and microphone.
Singleton {
  id: root

  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var source: Pipewire.defaultAudioSource
  readonly property bool available: !!sink?.audio
  readonly property bool micAvailable: !!source?.audio
  readonly property int volume: percent(sink)
  readonly property bool muted: !!sink?.audio?.muted
  readonly property int micVolume: percent(source)
  readonly property bool micMuted: !!source?.audio?.muted
  readonly property bool micUsed: listeners.linkGroups.length > 0 // a call, a recording or dictation

  PwObjectTracker {
    objects: [root.sink, root.source]
  }

  PwNodeLinkTracker {
    id: listeners
    node: root.source
  }

  function percent(node) {
    return Math.round((node?.audio?.volume ?? 0) * 100);
  }

  function setVolume(node, value) {
    if (!node?.audio) return;
    // Never louder than 100%, but do not turn down what is already boosted.
    node.audio.volume = Math.max(0, Math.min(Math.max(100, percent(node)), value)) / 100;
  }

  function toggleMute(node) {
    if (node?.audio) node.audio.muted = !node.audio.muted;
  }
}
