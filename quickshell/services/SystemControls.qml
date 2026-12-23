pragma Singleton

import QtQuick
import Quickshell
import qs.services

// Everything on the System tab, as rows: what to show, and what a click, Enter or
// an arrow does. `fraction` >= 0 draws a slider. While the menu of a tray icon is
// open, its choices take the place of the rows.
Singleton {
  id: root

  property var menus: [] // the open tray menu and its submenus
  readonly property var entries: [first, second, third, fourth][menus.length - 1]?.children?.values.filter((entry) => !entry.isSeparator) ?? []

  readonly property var ids: menus.length ? ["back"].concat(entries.map((entry, i) => `entry:${menus.length}:${i}`))
    : controls.concat(["load"], power, trayIds)
  readonly property var controls: ["volume", "microphone"].concat(Brightness.available ? ["brightness"] : [], Media.player ? ["media"] : [])
  readonly property var power: (Battery.present ? ["battery"] : []).concat(Power.available ? ["profile"] : [], Network.available ? ["network"] : [], ["awake"])
  readonly property var passive: ["load"] // nothing to do there: the keys pass over it
  // Those for the Now tab: what is not as it should be, then what is changed often. In
  // this order the last ones stay in their place.
  readonly property var nowIds: (Network.available && !Network.online ? ["network"] : [])
    .concat(Battery.low ? ["battery"] : [], Stats.cpuHigh ? ["cpu"] : [], Stats.memoryHigh ? ["memory"] : [], Stats.hot ? ["temperature"] : [])
    .concat(["volume"], Brightness.available ? ["brightness"] : [], Media.player ? ["media"] : [])
  // Some apps give all their icons the same name: "tray:x", then "tray:x#2".
  readonly property var trayIds: Tray.items.values.map((item, i, all) => {
    const twins = all.slice(0, i).filter((other) => other.id === item.id).length;
    return `tray:${item.id}${twins ? `#${twins + 1}` : ""}`;
  })
  property string menuOwner: "" // the tray icon whose menu was opened last

  // A submenu loses its choices when the menu above it is let go, so each level
  // keeps its own. Deeper than four does not open.
  QsMenuOpener { id: first; menu: root.menus[0] ?? null }
  QsMenuOpener { id: second; menu: root.menus[1] ?? null }
  QsMenuOpener { id: third; menu: root.menus[2] ?? null }
  QsMenuOpener { id: fourth; menu: root.menus[3] ?? null }

  function trayItem(id) {
    return Tray.items.values[trayIds.indexOf(id)] ?? null;
  }

  function entry(id) {
    return id.startsWith("entry:") ? entries[Number(id.split(":")[2])] ?? null : null;
  }

  // The name of the group that starts with this row.
  function heading(id) {
    if (menus.length) return "";
    return ({ [controls[0]]: "Controls", load: "Load", [power[0]]: "Power and network", [trayIds[0] ?? ""]: "Tray" })[id] ?? "";
  }

  // What components/SystemRow.qml draws. Everyone knows the signs for sound and light,
  // so those have no name beside them (`bare`).
  function row(id) {
    switch (id) {
    case "volume": return level("Volume", Audio.muted ? "\u{f075f}" : "\u{f057e}", Audio.available, Audio.volume, Audio.muted, { action: true, more: "mixer" });
    case "microphone": return level("Microphone", Audio.micMuted ? "\u{f036d}" : "\u{f036c}", Audio.micAvailable, Audio.micVolume, Audio.micMuted, { action: true, more: "mixer" });
    case "brightness": return level("Brightness", "\u{f00df}", true, Brightness.percent, false);
    case "media": return info(Media.playing ? "Playing" : "Paused", "\u{f075a}", Media.title, { action: true, steps: true, bare: true, note: Media.playing ? "" : "paused" });
    case "network": return info("Network", Network.online ? "\u{f05a9}" : "\u{f05aa}", Network.label, { action: true, alert: !Network.online });
    case "battery": return info("Battery", batteryIcon(), `${Battery.percent}%`, { alert: Battery.low, note: Battery.status });
    case "profile": return info("Power profile", "\u{f04c5}", Power.profileName, { action: true, steps: true });
    case "awake": return info("Keep screen on", "\u{f0208}", Idle.isActive ? "on" : "off", { action: true });
    case "cpu": return info("CPU", "\u{f061a}", `${Stats.cpu}%`, { alert: Stats.cpuHigh });
    case "memory": return info("Memory", "\uefc5", `${Stats.memory}%`, { alert: Stats.memoryHigh });
    case "temperature": return info("Temperature", "\u{f050f}", `${Stats.temperature}°C`, { alert: Stats.hot });
    case "load": return { numbers: [["CPU", `${Stats.cpu}%`, Stats.cpuHigh, Stats.cpu], ["RAM", `${Stats.memory}%`, Stats.memoryHigh, Stats.memory],
      ["Temperature", `${Stats.temperature}°`, Stats.hot, Stats.temperature]] };
    case "back": return info("‹ back", "", "", { action: true });
    }
    const choice = entry(id);
    // An underscore marks the letter to underline.
    if (choice) {
      return info(choice.text.replace(/_(.)/g, "$1"), "", choice.hasChildren ? "›" : choice.checkState === Qt.Checked ? "✓" : "",
        { icon: choice.icon, enabled: choice.enabled, action: true });
    }
    const item = trayItem(id);
    return info(item ? item.tooltipTitle || item.title || item.id : "", "", "", { icon: item?.icon ?? "", action: true, more: item?.hasMenu ? "menu" : "" });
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
    return Object.assign({ label: label, glyph: glyph, value: value, note: "", bare: false, fraction: -1, muted: false, alert: false, icon: "", enabled: true, action: false, more: "", steps: false }, more);
  }

  function set(id, percent) {
    if (id === "volume") Audio.setVolume(Audio.sink, percent);
    else if (id === "microphone") Audio.setVolume(Audio.source, percent);
    else if (id === "brightness") Brightness.set(percent);
  }

  function adjust(id, direction) {
    if (id === "volume") set(id, Audio.volume + direction * 2);
    else if (id === "microphone") set(id, Audio.micVolume + direction * 2);
    else if (id === "brightness") set(id, Brightness.percent + direction * 5);
    else if (id === "profile") Power.step(direction);
    else if (id === "media" && direction > 0) Media.next();
  }

  // True when it brings another program forward.
  function activate(id) {
    if (id === "network") return menu(id);
    if (trayItem(id)?.onlyMenu) return menu(id);
    if (trayItem(id)) {
      trayItem(id).activate();
      return true;
    }
    if (id === "volume") Audio.toggleMute(Audio.sink);
    else if (id === "microphone") Audio.toggleMute(Audio.source);
    else if (id === "media") Media.toggle();
    else if (id === "profile") Power.step(1);
    else if (id === "awake") Idle.toggle();
    else if (id === "back") back();
    else if (entry(id)) choose(entry(id));
    return false;
  }

  function choose(choice) {
    if (!choice.enabled) return;
    if (choice.hasChildren) {
      if (menus.length < 4) menus = menus.concat([choice]);
    } else {
      choice.triggered();
      closeMenu();
    }
  }

  // Right click, or `m`: the longer list of choices. True as for activate().
  function menu(id) {
    if (id === "volume") Commands.run("pavucontrol");
    else if (id === "microphone") Commands.run("pavucontrol --tab=4");
    else if (id === "network") Network.openSettings();
    else {
      if (!trayItem(id)?.hasMenu) return false;
      menuOwner = id;
      menus = [trayItem(id).menu];
      return false;
    }
    return true;
  }

  function back() {
    menus = menus.slice(0, -1);
  }

  function closeMenu() {
    if (menus.length) menus = [];
  }
}
