pragma Singleton

import QtQuick
import Quickshell
import qs.services
import qs.utils as Utils

// Everything on the System tab, as rows: what to show, and what a click, Enter or an
// arrow does. One rule for all: Enter does what the row is for, and its `verb` says what
// that is. A row that holds more rows (a tray icon, a submenu, the network) opens them
// right below itself, and nothing else changes its place.
Singleton {
  id: root

  property bool watched: false // the tab is on screen
  property string opened: "" // the row whose menu is shown
  property var path: [] // the opened submenus in it
  property bool entering: false // the first choice is to be selected as soon as it is known

  // Which row to go to, and the first and last of those that should be seen with it.
  signal went(string id, string from, string to)

  // A submenu loses its choices when the menu above it is let go, so each level
  // keeps its own. Deeper than four does not open.
  QsMenuOpener { id: first; menu: root.holder(root.opened)?.menu ?? null }
  QsMenuOpener { id: second; menu: root.path[0] ?? null }
  QsMenuOpener { id: third; menu: root.path[1] ?? null }
  QsMenuOpener { id: fourth; menu: root.path[2] ?? null }

  readonly property var levels: [first, second, third, fourth].map((level) => level.children?.values ?? [])
  readonly property var inside: opened ? Utils.Tray.rows(levels, path, headings[holder(opened)?.id] ?? "") : []
  onInsideChanged: {
    remember();
    if (entering) Qt.callLater(root.enter);
  }

  // What is a switch. Quickshell 0.3 forgets it when an app tells only that it is on now.
  property var switches: ({})

  function remember() {
    const found = inside.filter((row) => row.entry.buttonType !== QsMenuButtonType.None);
    if (found.length) switches = found.reduce((all, row) => Object.assign(all, { [`${opened} ${row.id}`]: row.entry.buttonType }), Object.assign({}, switches));
  }

  function kind(row) {
    return row.entry.buttonType || (switches[`${opened} ${row.id}`] ?? QsMenuButtonType.None);
  }

  readonly property var ids: controls.concat(["load"], power, trayIds)
    .reduce((all, id) => all.concat([id], id === opened ? inside.map((row) => row.id) : []), [])
  readonly property var controls: ["volume", "microphone"].concat(Brightness.available ? ["brightness"] : [], Media.player ? ["media"] : [])
  readonly property var power: (Battery.present ? ["battery"] : []).concat(Power.available ? ["profile"] : [], Network.available ? ["network"] : [], ["awake"])
  // Nothing to do there: the keys pass over them.
  readonly property var passive: ["load"].concat(inside.filter((row) => !row.entry.enabled).map((row) => row.id))
  // Those for the Updates tab: what is not as it should be, then what is changed often. In
  // this order the last ones stay in their place.
  readonly property var updateIds: (Network.available && !Network.online ? ["network"] : [])
    .concat(Battery.low ? ["battery"] : [], Stats.cpuHigh ? ["cpu"] : [], Stats.memoryHigh ? ["memory"] : [], Stats.hot ? ["temperature"] : [])
    .concat(["volume"], Brightness.available ? ["brightness"] : [], Media.player ? ["media"] : [])
  // NetworkManager's own icon has the networks in it: that is what the network row opens.
  readonly property var networkIcon: Network.available ? Tray.items.values.find((item) => item.id === "nm-applet") ?? null : null
  readonly property var trayItems: Tray.items.values.filter((item) => item !== networkIcon)
  // Some apps give all their icons the same name: "tray:x", then "tray:x#2".
  readonly property var trayIds: trayItems.map((item, i, all) => {
    const twins = all.slice(0, i).filter((other) => other.id === item.id).length;
    return `tray:${item.id}${twins ? `#${twins + 1}` : ""}`;
  })

  // The first line of each menu, for icons whose own name says nothing.
  property var headings: ({})
  Instantiator {
    active: root.watched
    model: Tray.items
    delegate: QsMenuOpener {
      required property var modelData
      readonly property string heading: Utils.Tray.heading(children?.values)
      menu: modelData.menu
      onHeadingChanged: if (heading) root.headings = Object.assign({}, root.headings, { [modelData.id]: heading })
    }
  }

  function trayItem(id) {
    return trayItems[trayIds.indexOf(id)] ?? null;
  }

  // The icon whose menu this row opens.
  function holder(id) {
    const item = id === "network" ? networkIcon : trayItem(id);
    return item?.hasMenu ? item : null;
  }

  function choice(id) {
    return inside.find((row) => row.id === id) ?? null;
  }

  function holds(id) {
    return !!holder(id) || !!choice(id)?.entry.hasChildren;
  }

  function isOpen(id) {
    const row = choice(id);
    return row ? path[row.level] === row.entry : id !== "" && id === opened;
  }

  // The name of the group that starts with this row.
  function heading(id) {
    return ({ [controls[0]]: "Controls", load: "Load", [power[0]]: "Power and network", [trayIds[0] ?? ""]: "Tray" })[id] ?? "";
  }

  // What components/SystemRow.qml draws. Everyone knows the signs for sound and light,
  // so those have no name beside them (`bare`).
  function row(id) {
    switch (id) {
    case "volume": return level("Volume", Audio.muted ? "\u{f075f}" : "\u{f057e}", Audio.available, Audio.volume, Audio.muted, { verb: Audio.muted ? "unmute" : "mute", more: "mixer" });
    case "microphone": return level("Microphone", Audio.micMuted ? "\u{f036d}" : "\u{f036c}", Audio.micAvailable, Audio.micVolume, Audio.micMuted, { verb: Audio.micMuted ? "unmute" : "mute", more: "mixer" });
    case "brightness": return level("Brightness", "\u{f00df}", true, Brightness.percent, false);
    case "media": return info(Media.playing ? "Playing" : "Paused", "\u{f075a}", Media.title, { verb: Media.playing ? "pause" : "play", steps: true, bare: true, note: Media.playing ? "" : "paused" });
    case "network": return info("Network", Network.online ? "\u{f05a9}" : "\u{f05aa}", Network.label, { verb: "settings", alert: !Network.online, holds: holds(id), open: isOpen(id) });
    case "battery": return info("Battery", batteryIcon(), `${Battery.percent}%`, { alert: Battery.low, note: Battery.status });
    case "profile": return info("Power profile", "\u{f04c5}", Power.profileName, { verb: "next one", steps: true });
    case "awake": return info("Keep screen on", "\u{f0208}", Idle.isActive ? "on" : "off", { verb: Idle.isActive ? "turn off" : "turn on" });
    case "cpu": return info("CPU", "\u{f061a}", `${Stats.cpu}%`, { alert: Stats.cpuHigh });
    case "memory": return info("Memory", "\uefc5", `${Stats.memory}%`, { alert: Stats.memoryHigh });
    case "temperature": return info("Temperature", "\u{f050f}", `${Stats.temperature}°C`, { alert: Stats.hot });
    case "load": return { numbers: [["CPU", `${Stats.cpu}%`, Stats.cpuHigh, Stats.cpu], ["RAM", `${Stats.memory}%`, Stats.memoryHigh, Stats.memory],
      ["Temperature", `${Stats.temperature}°`, Stats.hot, Stats.temperature]] };
    }
    const found = choice(id);
    if (found) {
      const entry = found.entry, checked = entry.checkState === Qt.Checked;
      const value = kind(found) === QsMenuButtonType.CheckBox ? (checked ? "on" : "off") : kind(found) === QsMenuButtonType.RadioButton && checked ? "✓" : "";
      return info(Utils.Tray.plain(entry.text), "", value, { icon: entry.icon, enabled: entry.enabled, level: found.level + 1, apart: found.apart,
        verb: value === "on" ? "turn off" : value === "off" ? "turn on" : "choose", holds: entry.hasChildren, open: isOpen(id) });
    }
    const item = trayItem(id);
    if (!item) return info("", "", "");
    const first = headings[item.id] ?? "";
    return info(Utils.Tray.name(item.tooltipTitle, item.title, item.id, first), "", Utils.Tray.status(first), { icon: item.icon, verb: "open", holds: holds(id), open: isOpen(id) });
  }

  function batteryIcon() {
    if (Battery.charging) return "\u{f0084}";
    const tens = Math.floor(Battery.percent / 10);
    return tens >= 10 ? "\u{f0079}" : tens < 1 ? "\u{f008e}" : String.fromCodePoint(0xf007a + tens - 1);
  }

  function level(label, glyph, available, percent, muted, more) {
    if (!available) return info(label, glyph, "no device", { enabled: false, bare: true });
    return info(label, glyph, muted ? "muted" : `${percent}%`, Object.assign({ fraction: Math.min(1, percent / 100), muted: muted, steps: true, bare: true }, more));
  }

  function info(label, glyph, value, more) {
    const row = Object.assign({ label: label, glyph: glyph, value: value, note: "", bare: false, fraction: -1, muted: false, alert: false, icon: "", enabled: true,
      verb: "", more: "", steps: false, holds: false, open: false, level: 0, apart: false }, more);
    if (row.holds) row.verb = row.open ? "close" : "open";
    row.action = row.enabled && row.verb !== "";
    return row;
  }

  function set(id, percent) {
    if (id === "volume") Audio.setVolume(Audio.sink, percent);
    else if (id === "microphone") Audio.setVolume(Audio.source, percent);
    else if (id === "brightness") Brightness.set(percent);
  }

  // Right goes in and left goes out where there is something to go into.
  function adjust(id, direction) {
    if (choice(id) || holds(id)) return direction > 0 ? open(id) : close(id);
    if (id === "volume") set(id, Audio.volume + direction * 2);
    else if (id === "microphone") set(id, Audio.micVolume + direction * 2);
    else if (id === "brightness") set(id, Brightness.percent + direction * 5);
    else if (id === "profile") Power.step(direction);
    else if (id === "media" && direction > 0) Media.next();
  }

  // True when it brings another program forward.
  function activate(id) {
    if (holds(id)) {
      if (isOpen(id)) close(id);
      else open(id);
    } else if (choice(id)) choose(choice(id));
    else if (id === "network") return menu(id);
    else if (trayItem(id)) {
      trayItem(id).activate(); // nothing to show: all it can do is this
      return true;
    } else if (id === "volume") Audio.toggleMute(Audio.sink);
    else if (id === "microphone") Audio.toggleMute(Audio.source);
    else if (id === "media") Media.toggle();
    else if (id === "profile") Power.step(1);
    else if (id === "awake") Idle.toggle();
    return false;
  }

  function open(id) {
    if (!holds(id) || isOpen(id)) return;
    const row = choice(id);
    if (row && (row.level > 2 || !row.entry.enabled)) return;
    entering = true;
    if (row) path = path.slice(0, row.level).concat([row.entry]);
    else {
      path = [];
      opened = id;
    }
    Qt.callLater(root.enter);
  }

  // To the first choice of what was opened last. Its choices may come a moment later.
  function enter() {
    if (!entering) return;
    const here = inside.filter((row) => row.level === path.length);
    const usable = here.find((row) => row.entry.enabled);
    if (!usable) return;
    entering = false;
    const above = path.length ? inside.find((row) => row.entry === path[path.length - 1])?.id : opened;
    went(usable.id, above ?? usable.id, here[here.length - 1].id);
  }

  // What is open here, or else what this belongs to.
  function close(id) {
    const row = choice(id);
    if (row && isOpen(id)) path = path.slice(0, row.level);
    else if (row && row.level > 0) {
      const above = path[row.level - 1];
      path = path.slice(0, row.level - 1);
      id = inside.find((one) => one.entry === above)?.id ?? opened;
    } else if (opened) {
      id = opened;
      closeMenu();
    } else return;
    entering = false;
    went(id, id, id);
  }

  function choose(row) {
    if (!row.entry.enabled) return;
    row.entry.triggered();
    // A switch stays, to show what it is now.
    if (kind(row) !== QsMenuButtonType.None) return;
    const owner = opened;
    closeMenu();
    went(owner, owner, owner);
  }

  // Right click, or `m`: the mixer; elsewhere the same as Enter. True as for activate().
  function menu(id) {
    if (id === "volume") Commands.run("pavucontrol");
    else if (id === "microphone") Commands.run("pavucontrol --tab=4");
    else if (id === "network" && !holds(id)) Network.openSettings();
    else return holds(id) ? activate(id) : false;
    return true;
  }

  function closeMenu() {
    entering = false;
    path = [];
    opened = "";
  }
}
