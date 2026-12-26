pragma Singleton

import Quickshell
import Quickshell.Services.Mpris

// The player that is playing, or else the one that played last: after a pause, play
// goes to the same one.
Singleton {
  id: root

  readonly property var players: Mpris.players.values
  readonly property var sounding: players.find((p) => p.isPlaying) ?? null
  property var latest: null
  readonly property var player: sounding ?? (players.includes(latest) ? latest : players[0] ?? null)
  readonly property bool playing: !!player?.isPlaying
  readonly property string title: player ? [player.trackArtist, player.trackTitle].filter(Boolean).join(" – ") || player.identity : ""

  onSoundingChanged: if (sounding) latest = sounding

  function toggle() {
    if (player?.canTogglePlaying) player.togglePlaying();
  }

  function next() {
    if (player?.canGoNext) player.next();
  }

  function previous() {
    if (player?.canGoPrevious) player.previous();
  }
}
