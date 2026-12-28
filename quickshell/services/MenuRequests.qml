pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Lists that something outside the shell wants a choice from, and the app launcher.
// scripts/menu-bin/fuzzel asks in place of fuzzel, one JSON line per request:
//   {"op":"list","name":"switch","items":[["label","icon"]],"prompt":"SWITCH:",...}
//   {"op":"apps"}                     open the app launcher, or close it
//   {"op":"focus"}                    the same for the "Now" panel; the answer has "focus"
//   {"op":"park"}                     the same for what is parked; the answer has "park"
//   {"op":"leader"}                   Super+E was pressed; the answer is {"leader":true}
//   {"op":"sidebar"}, {"op":"system"}  the same for Super+A and Super+Shift+A
//   {"op":"press","name":"switch"}    close that menu if it is the one that is open
//   {"op":"expect","name":"switch"}   the same, and open it if not: its list follows under
//                                     the name in the answer, or nothing does and it hangs up
// Shortcuts come from scripts/shell-key, with "at": when, in ms.
// The shell confirms with "ok"; a list is answered later with its exit code, row
// number and typed text. Hanging up closes the list.
Singleton {
  id: root

  // What is on screen: { name, items, prompt, placeholder, search, lines, keepOrder, index }
  property var current: null
  property var asker: null
  signal leaderAsked()
  signal sidebarAsked(string tab)

  // What Super+D opens. Always the same one, so that nothing has to be drawn again.
  readonly property var launcher: ({ name: "apps", lines: 15, search: "" })

  // A list of fuzzel-utils opens on the key itself, as large as it was last time; its
  // rows come a moment later. Its name until then is "switch@4", as below.
  property string due: ""
  property string arrived: "" // may ask on, such as for a new name
  property var waiter: null
  property var shapes: ({}) // name -> what it looked like, without what was in it
  property bool late: false

  function expect(socket, name) {
    const open = current !== null && current.name === name;
    cancel();
    if (open) {
      send(socket, { ok: true, closed: true }, true);
      return;
    }
    turn++;
    waiter = socket;
    due = `${name}@${turn}`;
    late = false;
    current = Object.assign({ lines: 15, rows: 1 }, shapes[name], { name: name, items: [], due: true });
    send(socket, { ok: true, name: due }, false);
  }

  function arrive(socket, request) {
    const name = current.name;
    arrived = due;
    due = "";
    waiter = null;
    shapes[name] = { prompt: request.prompt, placeholder: request.placeholder, lines: request.lines ?? 15, index: request.index, rows: request.items.length };
    asker = socket;
    current = Object.assign(request, { name: name });
    send(socket, { ok: true }, false);
  }

  Timer {
    interval: 400
    running: root.due !== ""
    onTriggered: root.late = true
  }

  // A list of fuzzel-utils shown inside the launcher, as one of its modes. Its name on
  // the socket is "cliphist@3": one that comes after the mode was left is refused, and
  // a question asked after the choice is a menu of its own.
  property var borrowed: null
  property string borrowState: "" // while there are no rows
  property var lender: null
  property string awaited: ""
  property string answered: ""
  property int turn: 0
  readonly property string menus: Quickshell.env("SHELL_MENUS") || `${Quickshell.env("HOME")}/scripts/menus.sh`

  function borrow(name) {
    giveBack();
    answered = "";
    turn++;
    awaited = `${name}@${turn}`;
    borrowState = "Looking…";
    patience.restart();
    Quickshell.execDetached([menus, "mode", name, awaited]);
  }

  function giveBack() {
    answerBorrowed(2, -1, "");
    awaited = "";
    patience.stop();
  }

  function answerBorrowed(code, index, text) {
    const socket = lender;
    lender = null;
    borrowed = null;
    if (!socket) return;
    answered = code === 2 ? "" : awaited;
    awaited = "";
    send(socket, { code: code, index: index, text: text }, true);
  }

  // As if it was closed at once.
  function refuse(socket) {
    send(socket, { ok: true }, false);
    send(socket, { code: 2, index: -1, text: "" }, true);
  }

  function lend(socket, request) {
    if (request.name !== awaited || lender) {
      refuse(socket);
      return;
    }
    patience.stop();
    borrowState = "Nothing here";
    lender = socket;
    borrowed = request;
    send(socket, { ok: true }, false);
  }

  Timer {
    id: patience
    interval: 3000
    onTriggered: root.borrowState = "No answer from fuzzel-utils"
  }

  function answer(code, index, text) {
    const socket = asker;
    asker = null;
    waiter = null;
    due = "";
    current = null;
    if (socket) root.send(socket, { code: code, index: index, text: text }, true);
  }

  // 2 is what fuzzel leaves with when nothing was chosen.
  function cancel() {
    if (current) answer(2, -1, "");
  }

  // The shell's own ones: "apps", "focus", and "calendar", which is not a list but takes the
  // same place.
  // `search` is what is typed already, such as ".a " for one mode.
  function toggle(name, search) {
    const open = current && current.name === name;
    cancel();
    if (open) return;
    if (name === "apps" && !search) current = launcher;
    else current = { name: name, lines: ({ apps: 15, focus: 8, park: 15 })[name] ?? 0, search: search || "" };
  }

  // A shortcut that opens something, pressed where niri does not get it: as if it had. The
  // sidebar does not take the place of a panel, so that one closes first.
  readonly property string shellKey: Quickshell.env("SHELL_KEY") || `${Quickshell.env("HOME")}/scripts/shell-key`

  function shortcut(name) {
    if (name === "sidebar" || name === "system") {
      cancel();
      sidebarAsked(name === "system" ? name : "waiting");
    } else Quickshell.execDetached([shellKey, name]);
  }

  function send(socket, reply, last) {
    socket.write(JSON.stringify(reply) + "\n");
    socket.flush();
    if (last) socket.connected = false;
  }

  function receive(socket, line) {
    let request;
    try {
      request = JSON.parse(line);
    } catch (error) {
      console.warn("menus: not a request: " + error);
      socket.connected = false;
      return;
    }
    // Whoever pressed this has long been given something else.
    if (request.at && Date.now() - request.at > 1000) {
      socket.connected = false;
      return;
    }
    if (request.op === "list" && (request.name || "").includes("@")) {
      if (request.name === due) {
        arrive(socket, request);
        return;
      }
      const follows = request.name === answered || request.name === arrived;
      request.name = follows ? request.name.split("@")[0] : request.name;
      if (!follows) {
        lend(socket, request);
        return;
      }
    }
    if (request.op === "list") {
      cancel();
      asker = socket;
      current = request;
      send(socket, { ok: true }, false);
    } else if (request.op === "leader") {
      leaderAsked();
      send(socket, { leader: true }, true);
    } else if (request.op === "sidebar") {
      sidebarAsked("waiting");
      send(socket, { sidebar: true }, true);
    } else if (request.op === "system") {
      sidebarAsked("system");
      send(socket, { system: true }, true);
    } else if (request.op === "expect") {
      expect(socket, request.name);
    } else if (request.op === "apps") {
      toggle("apps", request.search);
      send(socket, { ok: true }, true);
    } else if (request.op === "focus") {
      toggle("focus");
      send(socket, { ok: true, focus: true }, true);
    } else if (request.op === "park") {
      toggle("park");
      send(socket, { ok: true, park: true }, true);
    } else {
      const open = current !== null && current.name === request.name;
      if (open) cancel();
      send(socket, { ok: true, closed: open }, true);
    }
  }

  SocketServer {
    active: true
    path: `${Quickshell.env("XDG_RUNTIME_DIR")}/dotfiles-menus.sock`
    handler: Component {
      Socket {
        id: socket
        parser: SplitParser { onRead: (line) => root.receive(socket, line) }
        onConnectedChanged: {
          if (!connected && root.lender === socket) {
            root.lender = null;
            root.borrowed = null;
          }
          if (connected) return;
          if (root.waiter === socket) root.cancel();
          if (root.asker !== socket) return;
          root.asker = null;
          root.current = null;
        }
      }
    }
  }
}
