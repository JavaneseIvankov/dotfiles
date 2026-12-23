pragma Singleton

import Quickshell
import Quickshell.Services.Mpris

// The player that is playing, or else the first one.
Singleton {
  id: root

  readonly property var player: Mpris.players.values.find((p) => p.isPlaying) ?? Mpris.players.values[0] ?? null
  readonly property bool playing: !!player?.isPlaying
  readonly property string title: player ? [player.trackArtist, player.trackTitle].filter(Boolean).join(" – ") || player.identity : ""

  function toggle() {
    if (player?.canTogglePlaying) player.togglePlaying();
  }

  function next() {
    if (player?.canGoNext) player.next();
  }
}
