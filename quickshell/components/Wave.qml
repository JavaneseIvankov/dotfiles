pragma Singleton

import QtQuick
import qs.components

// One beat for everything that moves while it works, so that all of them together cost
// one drawing. Stands still when nobody looks.
QtObject {
  id: root

  property int watchers: 0
  property int phase: 0 // 0 to 3

  property Timer timer: Timer {
    interval: Tokens.waveStep
    running: root.watchers > 0 && Tokens.waveStep > 0
    repeat: true
    onTriggered: root.phase = (root.phase + 1) % 4
  }
}
