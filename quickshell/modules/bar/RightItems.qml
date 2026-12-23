import QtQuick
import qs.components
import qs.services

pragma ComponentBehavior: Bound

// Status: what is only there when it matters, then dictation, CPU, memory, volume and
// battery. Those keep room for their longest value, so nothing beside them moves.
Row {
  id: root

  required property var sidebar
  readonly property bool systemOpen: sidebar.opened && sidebar.tab === "system"
  signal tipChanged(var button)

  function openSystem() {
    sidebar.toggleByClick("system");
  }

  component TipButton: BarButton {
    onTipShownChanged: root.tipChanged(this)
  }

  // Only a sign: a title that changes with every song draws the eye.
  TipButton {
    visible: Media.player !== null // also when paused, or nothing here could start it again
    icon: Media.playing ? "\u{f075a}" : "\u{f040a}"
    tip: `${Media.title}${Media.playing ? "" : " (paused)"}\nClick: ${Media.playing ? "pause" : "play"}, right click: next, middle click: previous`
    onClicked: (button) => button === Qt.RightButton ? Media.next() : button === Qt.MiddleButton ? Media.previous() : Media.toggle()
  }

  TipButton {
    visible: Notifications.unread > 0 || Notifications.doNotDisturb
    icon: Notifications.doNotDisturb ? "\u{f009b}" : "\u{f009a}"
    text: Notifications.unread > 0 ? String(Notifications.unread) : ""
    tip: `Notifications${Notifications.doNotDisturb ? " (do not disturb)" : ""}. ${Notifications.unread > 0 ? "Click: see the new one. " : ""}Right click: do not disturb`
    active: root.sidebar.opened && root.sidebar.tab === "notif"
    onClicked: (button) => button === Qt.RightButton ? Notifications.toggleDoNotDisturb() : root.sidebar.toggleByClick("notif", Notifications.unread > 0)
  }

  TipButton {
    visible: Network.available && !Network.online
    alert: true
    icon: "\u{f05aa}"
    text: "offline"
    tip: "No network connection"
    onClicked: root.openSystem()
  }

  TipButton {
    visible: Stats.hot
    alert: true
    icon: "\u{f050f}"
    text: `${Stats.temperature}°`
    tip: "Temperature"
    onClicked: root.openSystem()
  }

  TipButton {
    visible: Idle.isActive
    icon: "\u{f0208}"
    tone: Tokens.accent
    tip: "Screen stays on. Click to turn off"
    onClicked: Idle.toggle()
  }

  TipButton {
    icon: "\u{f05cb}"
    tone: Dictation.recording ? Tokens.recording : Tokens.tx
    tip: `Dictation. ${Dictation.single ? "Click: start or stop" : "Click: multilingual, right click: English"}, middle click: cancel`
    onClicked: (button) => button === Qt.MiddleButton ? Dictation.cancel() : Dictation.toggle(button === Qt.RightButton ? "en" : "id")
  }

  TipButton {
    alert: Stats.cpuHigh
    label: "CPU"
    text: Stats.cpu
    reserve: 3
    tip: `CPU ${Stats.cpu}%`
    onClicked: root.openSystem()
  }

  TipButton {
    alert: Stats.memoryHigh
    label: "RAM"
    text: Stats.memory
    reserve: 3
    tip: `Memory ${Stats.memory}%`
    onClicked: root.openSystem()
  }

  TipButton {
    icon: Audio.muted ? "\u{f075f}" : "\u{f057e}"
    text: !Audio.available ? "–" : Audio.muted ? "off" : Audio.volume
    reserve: 3
    tip: Audio.available ? `Volume${Audio.muted ? ", muted" : ""} ${Audio.volume}%. Scroll to change, right click: mixer` : "No sound device"
    active: root.systemOpen
    scrollable: true
    onClicked: (button) => button === Qt.RightButton ? SystemControls.menu("volume") : root.openSystem()
    onScrolled: (direction) => SystemControls.adjust("volume", direction)
  }

  TipButton {
    visible: Battery.present
    alert: Battery.low
    icon: SystemControls.batteryIcon()
    text: Battery.percent + (Battery.critical ? "!" : "")
    reserve: 3
    tone: Battery.critical ? Tokens.red : Battery.low ? Tokens.attention : Tokens.tx
    tip: [`Battery ${Battery.percent}%`, Battery.status].filter(Boolean).join(", ")
    onClicked: root.openSystem()
  }
}
