pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import qs.utils as Utils

pragma ComponentBehavior: Bound

// The notification server: what arrived, which ones pop up, and what is done to them.
// Only when chosen with scripts/notifications.sh; otherwise swaync has the job.
Singleton {
  id: root

  readonly property bool enabled: file.text().trim() === "quickshell"
  readonly property bool doNotDisturb: enabled && quiet.text().trim() === "on"
  // Also by itself, as long as something is being done.
  readonly property bool held: doNotDisturb || Focus.now !== null
  // The list is open and shows the place where a new one appears, which then needs no
  // popup and is not unread: the top for an app with a critical one, else below those.
  property bool topSeen: false
  property bool restSeen: false
  // Rows that are on screen on the Updates tab. Read by that, but a new one still pops up.
  property var glimpsed: []
  property var items: []
  property var openedApps: []
  // An app that floods should not fill the memory; swaync keeps everything.
  readonly property int mostKept: 500
  readonly property int unread: items.filter((item) => item.unread).length
  readonly property var popups: items.filter((item) => item.popup)
  readonly property var rows: Utils.Notices.rows(items.filter((item) => !item.passing), openedApps)
  readonly property var ids: rows.map((row) => row.id)
  readonly property var latest: Utils.Notices.rows(items.filter((item) => !item.passing), []) // each app one row
  readonly property string folder: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/dotfiles-shell`

  // Not at once: while the list moves its rows they are in the wrong places for a moment.
  onTopSeenChanged: Qt.callLater(root.markRead)
  onRestSeenChanged: Qt.callLater(root.markRead)
  onGlimpsedChanged: Qt.callLater(root.markRead)

  // Apps with a critical one in the list: all of theirs are at the top.
  readonly property var loud: new Set(items.filter((item) => item.urgency === Utils.Notices.CRITICAL && !item.passing).map((item) => item.app))

  // A passing one is never in the list.
  function seen(item) {
    return !item.passing && (loud.has(item.app) ? topSeen : restSeen);
  }

  function markRead() {
    items.filter((item) => (item.unread || item.popup) && seen(item)).forEach((item) => {
      item.unread = false;
      if (item.popup) item.hide();
    });
    items.filter((item) => item.unread && (glimpsed.includes(item.key) || glimpsed.includes(`app:${item.app}`))).forEach((item) => item.unread = false);
  }

  function reload() {
    file.reload();
  }

  FileView { id: file; path: `${root.folder}/notifications`; blockLoading: true; watchChanges: true; printErrors: false; onFileChanged: reload() }
  FileView { id: quiet; path: `${root.folder}/do-not-disturb`; blockLoading: true; watchChanges: true; printErrors: false; onFileChanged: reload() }

  LazyLoader {
    active: root.enabled

    NotificationServer {
      actionsSupported: true
      bodyMarkupSupported: true
      bodyImagesSupported: true
      imageSupported: true
      persistenceSupported: true
      extraHints: ["synchronous", "private-synchronous", "x-canonical-private-synchronous"]
      onNotification: (notification) => root.add(notification)
    }
  }

  // One notification, with what the server does not keep: when it came and whether
  // it is on screen.
  component Entry: QtObject {
    id: item

    required property var notification
    readonly property string key: `n:${notification.id}`
    readonly property string app: notification.appName || notification.desktopEntry
    readonly property string summary: notification.summary
    readonly property string body: Utils.Notices.bodyMarkup(notification.body)
    readonly property string picture: Utils.Notices.bodyPicture(notification.body, Quickshell.env("HOME"))
    readonly property string code: Utils.Notices.code(notification.body)
    readonly property int urgency: notification.urgency
    // The app does not want it kept. A critical one stays on screen until it is closed,
    // and is in the list so that the keyboard can do that too.
    readonly property bool passing: notification["transient"] && urgency !== Utils.Notices.CRITICAL
    readonly property int progress: notification.hints["value"] ?? -1
    readonly property string icon: root.iconOf(notification)
    readonly property var buttons: notification.actions.filter((action) => action.identifier !== "default")
    readonly property bool opens: notification.actions.some((action) => action.identifier === "default")
    readonly property bool stays: notification.resident
    property real time: Date.now()
    property bool popup: false
    property bool hovered: false // the pointer is on it: it stays
    property bool unread: false

    // It is news: a new one, or one the app has written anew.
    function arrive() {
      unread = !passing && !root.seen(item);
      show();
      Qt.callLater(root.markRead); // a critical one takes the others of its app to the top
    }

    function show() {
      time = Date.now();
      popup = Utils.Notices.popsUp(urgency, root.held, root.seen(item), notification.hints["swaync-bypass-dnd"]);
      if (popup && !hovered) timer.restart();
      // Not from inside the server's own signal.
      if (!popup && passing) Qt.callLater(item.leave);
    }

    // Off the screen; it stays in the list unless the app said not to keep it.
    function hide() {
      popup = false;
      hovered = false;
      leave();
    }

    function leave() {
      if (passing && !popup) notification.expire();
    }

    onHoveredChanged: {
      if (hovered) timer.stop();
      else if (popup) timer.restart();
    }

    property Timer timer: Timer {
      interval: Math.max(1, Utils.Notices.popupTime(item.urgency, item.notification.expireTimeout))
      onTriggered: if (Utils.Notices.popupTime(item.urgency, item.notification.expireTimeout) > 0) item.hide()
    }

    // The app changed it, or it is gone: closed by the user, the app or its own time.
    property Connections changes: Connections {
      target: item.notification
      function onSummaryChanged() { Qt.callLater(item.arrive); }
      function onBodyChanged() { Qt.callLater(item.arrive); }
      function onHintsChanged() { Qt.callLater(item.show); }
      function onClosed() { root.forget(item); }
    }
  }

  Component { id: itemComponent; Entry {} }

  function iconOf(notification) {
    const name = notification.image || notification.appIcon || DesktopEntries.heuristicLookup(notification.desktopEntry || notification.appName)?.icon || "";
    if (/^(image|file|qrc):/.test(name)) return name;
    return name.startsWith("/") ? Utils.Format.fileUrl(name) : name ? Quickshell.iconPath(name, true) : "";
  }

  function add(notification) {
    notification.tracked = true;
    const slot = Utils.Notices.sameSlot(notification.hints);
    if (slot) items.filter((item) => Utils.Notices.sameSlot(item.notification.hints) === slot).forEach((item) => item.notification.expire());
    const item = itemComponent.createObject(root, { notification: notification });
    items = [item].concat(items);
    item.arrive();
    Qt.callLater(root.trim); // not from inside the server's own signal
  }

  function trim() {
    Utils.Notices.surplus(items, mostKept).forEach((old) => old.notification.expire());
  }

  // The row that shows it now, when its own is gone but it is not.
  function follow(id) {
    return Utils.Notices.follow(items, id);
  }

  function forget(item) {
    if (items.indexOf(item) < 0) return;
    items = items.filter((other) => other !== item);
    item.destroy();
  }

  function find(id) {
    return items.find((item) => item.key === id) ?? null;
  }

  function ofApp(id) {
    return items.filter((item) => `app:${item.app}` === id);
  }

  // Click or Enter: what the app offers, or else it just goes. True when an app acted.
  function activate(id) {
    if (id.startsWith("app:")) {
      const app = id.slice(4);
      openedApps = openedApps.includes(app) ? openedApps.filter((name) => name !== app) : openedApps.concat([app]);
      return false;
    }
    const item = find(id);
    const action = item?.notification.actions.find((one) => one.identifier === "default");
    if (action) action.invoke();
    else if (item && !item.notification.resident) item.notification.dismiss();
    return !!action;
  }

  // All of one app, each in its own row.
  function open(id) {
    if (!openedApps.includes(id.slice(4))) activate(id);
  }

  // Button number `index`; the copy button, when there is one, is the first.
  function press(id, index) {
    const item = find(id);
    if (!item) return false; // a group: its buttons are not on screen
    if (item.code && index === 0) {
      Quickshell.execDetached(["wl-copy", item.code]);
      item.notification.dismiss();
      return false;
    }
    const action = item.buttons[index - (item.code ? 1 : 0)];
    action?.invoke();
    return !!action;
  }

  function dismiss(id) {
    drop(id.startsWith("app:") ? ofApp(id) : items.filter((item) => item.key === id));
  }

  function clear() {
    drop(items);
  }

  // Out of the list first and all at once: one by one, hundreds take a while.
  function drop(gone) {
    const those = new Set(gone);
    items = items.filter((item) => !those.has(item));
    those.forEach((item) => {
      item.notification.dismiss();
      item.destroy();
    });
  }

  function toggleDoNotDisturb() {
    if (enabled) quiet.setText(doNotDisturb ? "off\n" : "on\n");
  }
}
