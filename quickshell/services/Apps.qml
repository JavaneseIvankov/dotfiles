pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils as Utils

// Installed applications: their icons, and the launcher's list and order.
Singleton {
  id: root

  // How often each was started, shared with fuzzel: "org.gnome.Calendar.desktop|12".
  readonly property string countsPath: `${Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache"}/fuzzel`
  readonly property var counts: {
    const out = {};
    for (const line of countsFile.text().split("\n")) {
      const at = line.lastIndexOf("|");
      if (at > 0) out[line.slice(0, at)] = Number(line.slice(at + 1)) || 0;
    }
    return out;
  }

  // Rows as utils/Match.js wants them, searched by name, file name and generic name.
  // Apart from the counts: looking up the icons takes long, and starting one app
  // changes no icon.
  property var installed: []
  readonly property var rows: installed.map((app) => Object.assign({ count: counts[app.id + ".desktop"] || 0 }, app))

  // Not a binding on the list: it is filled one by one, and starting over for each of
  // them kept the whole shell busy for seconds after it started.
  function readInstalled() {
    installed = DesktopEntries.applications.values
      .map((entry) => ({
        id: entry.id, label: entry.name,
        // Some name an icon the theme does not have; the app's own name may work.
        icon: entry.icon[0] === "/" || Quickshell.iconPath(entry.icon, true) ? entry.icon : entry.id, others: [entry.id.toLowerCase(), (entry.genericName || "").toLowerCase()]
      }))
      .sort((a, b) => a.label.toLowerCase() < b.label.toLowerCase() ? -1 : 1);
  }

  function iconFor(appId) {
    if (!appId || !installed.length) return ""; // asked again once they are known
    const entry = DesktopEntries.heuristicLookup(appId);
    return (entry && Quickshell.iconPath(entry.icon, true)) || Quickshell.iconPath(appId, true);
  }

  // An icon given as a name, an app id or a file.
  function iconSource(icon) {
    if (!icon) return "";
    return icon[0] === "/" ? Utils.Format.fileUrl(icon) : Quickshell.iconPath(icon, true) || iconFor(icon);
  }

  function launch(id) {
    const entry = DesktopEntries.byId(id);
    if (!entry) return;
    Commands.launch(entry.command, entry.workingDirectory, entry.runInTerminal);
    setCount(id, (counts[id + ".desktop"] || 0) + 1);
  }

  // Back to the end of the list.
  function forget(id) {
    setCount(id, 0);
  }

  function setCount(id, count) {
    const next = Object.assign({}, counts);
    next[id + ".desktop"] = count;
    countsFile.setText(Object.keys(next).filter((name) => next[name] > 0).map((name) => `${name}|${next[name]}\n`).join(""));
  }

  Component.onCompleted: readInstalled()

  Connections {
    target: DesktopEntries
    function onApplicationsChanged() { root.readInstalled(); }
  }

  FileView {
    id: countsFile
    path: root.countsPath
    blockLoading: true
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
  }
}
