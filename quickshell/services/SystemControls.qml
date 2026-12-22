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

  readonly property var ids: menus.length ? ["back"].concat(entries.map((entry, i) => `entry:${i}`))
    : ["volume", "microphone"]
    .concat(Brightness.available ? ["brightness"] : [])
    .concat(Media.player ? ["media"] : [])
    .concat(Network.available ? ["network"] : [])
    .concat(Battery.present ? ["battery"] : [])
    .concat(Power.available ? ["profile"] : [])
    // The bar's window is what keeps the screen on.
    .concat(BarState.shown ? ["awake"] : [])
    .concat(["cpu", "memory", "temperature"])
    .concat(Tray.items.values.map((item) => `tray:${item.id}`))

  // A submenu loses its choices when the menu above it is let go, so each level
  // keeps its own. Deeper than four does not open.
  QsMenuOpener { id: first; menu: root.menus[0] ?? null }
  QsMenuOpener { id: second; menu: root.menus[1] ?? null }
  QsMenuOpener { id: third; menu: root.menus[2] ?? null }
  QsMenuOpener { id: fourth; menu: root.menus[3] ?? null }

  function trayItem(id) {
    return Tray.items.values.find((item) => `tray:${item.id}` === id) ?? null;
  }

  function entry(id) {
    return id.startsWith("entry:") ? entries[Number(id.slice(6))] ?? null : null;
  }

  function row(id) {
    switch (id) {
    case "volume": return level("Volume", Audio.volume, Audio.muted);
    case "microphone": return level("Microphone", Audio.micVolume, Audio.micMuted);
    case "brightness": return level("Brightness", Brightness.percent, false);
    case "media": return info(Media.playing ? "Playing" : "Paused", Media.title);
    case "network": return info("Network", Network.label, !Network.online);
    case "battery": return info("Battery", [`${Battery.percent}%`, Battery.status].filter(Boolean).join(", "), Battery.low);
    case "profile": return info("Power profile", Power.profileName);
    case "awake": return info("Keep screen on", Idle.isActive ? "on" : "off");
    case "cpu": return info("CPU", `${Stats.cpu}%`, Stats.cpuHigh);
    case "memory": return info("Memory", `${Stats.memory}%`, Stats.memoryHigh);
    case "temperature": return info("Temperature", `${Stats.temperature}°C`, Stats.hot);
    case "back": return info("‹ back", "");
    }
    const choice = entry(id);
    // An underscore marks the letter to underline.
    if (choice) return Object.assign(info(choice.text.replace(/_(.)/g, "$1"), choice.hasChildren ? "›" : choice.checkState === Qt.Checked ? "✓" : ""),
      { icon: choice.icon, enabled: choice.enabled });
    const item = trayItem(id);
    return Object.assign(info(item ? item.tooltipTitle || item.title || item.id : "", item?.hasMenu ? "›" : ""), { icon: item?.icon ?? "" });
  }

  function level(label, percent, muted) {
    return { label: label, value: muted ? "muted" : `${percent}%`, fraction: Math.min(1, percent / 100), alert: false, icon: "", enabled: true };
  }

  function info(label, value, alert) {
    return { label: label, value: value, fraction: -1, alert: !!alert, icon: "", enabled: true };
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

  function activate(id) {
    if (id === "volume") Audio.toggleMute(Audio.sink);
    else if (id === "microphone") Audio.toggleMute(Audio.source);
    else if (id === "media") Media.toggle();
    else if (id === "network") Network.openSettings();
    else if (id === "profile") Power.step(1);
    else if (id === "awake") Idle.toggle();
    else if (id === "back") back();
    else if (entry(id)) choose(entry(id));
    else if (trayItem(id)?.onlyMenu) menu(id);
    else trayItem(id)?.activate();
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

  // Right click, or `m`: the longer list of choices.
  function menu(id) {
    if (id === "volume") Commands.run("pavucontrol");
    else if (id === "microphone") Commands.run("pavucontrol --tab=4");
    else if (id === "network") Network.openSettings();
    else if (trayItem(id)?.hasMenu) menus = [trayItem(id).menu];
  }

  function back() {
    menus = menus.slice(0, -1);
  }

  function closeMenu() {
    menus = [];
  }
}
