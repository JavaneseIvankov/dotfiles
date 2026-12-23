import QtQuick
import qs.components
import qs.services

pragma ComponentBehavior: Bound

// Status: what is only there when it matters, then CPU, memory,
// dictation, volume and battery.
Row {
  id: root

  required property var sidebar
  required property real room
  // The title of a song gets what the others leave.
  readonly property real least: [...children].reduce((sum, item) => sum + (item !== song && item.visible ? item.width : 0), 0)
  readonly property real songIcon: Tokens.gap * 2 + Tokens.gapSmall + Tokens.iconMedium
  readonly property real needed: least + (song.visible ? songIcon + song.textWidth : 0)
  readonly property bool systemOpen: sidebar.opened && sidebar.tab === "system"
  signal tipChanged(var button)

  function openSystem() {
    sidebar.toggleByClick("system");
  }

  component TipButton: BarButton {
    onTipShownChanged: root.tipChanged(this)
  }

  TipButton {
    id: song
    visible: Media.playing
    maximumTextWidth: Math.max(0, root.room - root.least - root.songIcon)
    icon: "\uf001"
    text: Media.title.length > 30 ? Media.title.slice(0, 29) + "…" : Media.title
    tip: `${Media.title}\nClick: pause, right click: next`
    onClicked: (button) => button === Qt.RightButton ? Media.next() : Media.toggle()
  }

  TipButton {
    visible: Notifications.unread > 0 || Notifications.doNotDisturb
    icon: Notifications.doNotDisturb ? "\uf1f6" : "\uf0f3"
    text: Notifications.unread > 0 ? String(Notifications.unread) : ""
    tip: `Notifications${Notifications.doNotDisturb ? " (do not disturb)" : ""}. ${Notifications.unread > 0 ? "Click: see the new one. " : ""}Right click: do not disturb`
    active: root.sidebar.opened && root.sidebar.tab === "notif"
    onClicked: (button) => button === Qt.RightButton ? Notifications.toggleDoNotDisturb() : root.sidebar.toggleByClick("notif", Notifications.unread > 0)
  }

  TipButton {
    visible: Network.available && !Network.online
    alert: true
    icon: "\uf1eb"
    text: "offline"
    tip: "No network connection"
    onClicked: root.openSystem()
  }

  TipButton {
    visible: Stats.hot
    alert: true
    icon: "\uf2c9"
    text: `${Stats.temperature}°`
    tip: "Temperature"
    onClicked: root.openSystem()
  }

  TipButton {
    visible: Idle.isActive
    icon: "\uf06e"
    tone: Tokens.accent
    tip: "Screen stays on. Click to turn off"
    onClicked: Idle.toggle()
  }

  // As wide with one digit as with two, so nothing beside them moves.
  TipButton {
    alert: Stats.cpuHigh
    icon: "\uf2db"
    text: `${Stats.cpu}%`.padStart(3)
    tip: "CPU"
    onClicked: root.openSystem()
  }

  TipButton {
    alert: Stats.memoryHigh
    icon: "\uefc5"
    text: `${Stats.memory}%`.padStart(3)
    tip: "Memory"
    onClicked: root.openSystem()
  }

  TipButton {
    icon: "\u{f05cb}"
    tone: Dictation.recording ? Tokens.recording : Tokens.tx2
    tip: "Dictation. Click: multilingual, right click: English, middle click: cancel"
    onClicked: (button) => button === Qt.MiddleButton ? Dictation.cancel() : Dictation.toggle(button === Qt.RightButton ? "en" : "id")
  }

  TipButton {
    icon: Audio.muted ? "\u{f075f}" : "\uf028"
    text: !Audio.available ? "–" : Audio.muted ? "muted" : `${Audio.volume}%`
    tip: Audio.available ? "Volume. Scroll to change, right click: mixer" : "No sound device"
    active: root.systemOpen
    scrollable: true
    onClicked: (button) => button === Qt.RightButton ? SystemControls.menu("volume") : root.openSystem()
    onScrolled: (direction) => SystemControls.adjust("volume", direction)
  }

  TipButton {
    visible: Battery.present
    icon: Battery.charging ? "\u{f0084}" : Battery.plugged ? "\uf1e6" : ["\uf244", "\uf243", "\uf242", "\uf241", "\uf240"][Math.min(4, Math.floor(Battery.percent / 20))]
    text: `${Battery.percent}%`
    tone: Battery.critical ? Tokens.red : Battery.low ? Tokens.attention : Tokens.tx
    tip: ["Battery", Battery.status].filter(Boolean).join(", ")
    onClicked: root.openSystem()
  }
}
