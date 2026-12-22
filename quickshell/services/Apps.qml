pragma Singleton

import Quickshell

// Installed applications: for now only the icon that belongs to a window.
Singleton {
  id: root

  function iconFor(appId) {
    if (!appId || !DesktopEntries.applications.values.length) return "";
    const entry = DesktopEntries.heuristicLookup(appId);
    return (entry && Quickshell.iconPath(entry.icon, true)) || Quickshell.iconPath(appId, true);
  }
}
