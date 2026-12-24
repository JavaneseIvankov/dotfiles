pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Lists that something outside the shell wants a choice from, and the app launcher.
// scripts/menu-bin/fuzzel asks in place of fuzzel, one JSON line per request:
//   {"op":"list","name":"switch","items":[["label","icon"]],"prompt":"SWITCH:",...}
//   {"op":"apps"}                     open the app launcher, or close it
//   {"op":"focus"}                    the same for the "Now" panel; the answer has "focus"
//   {"op":"leader"}                   Super+E was pressed; the answer is {"leader":true}
//   {"op":"press","name":"switch"}    close that menu if it is the one that is open
// The shell confirms with "ok"; a list is answered later with its exit code, row
// number and typed text. Hanging up closes the list.
Singleton {
  id: root

  // What is on screen: { name, items, prompt, placeholder, search, lines, keepOrder, index }
  property var current: null
  property var asker: null
  signal leaderAsked()

  // A list of fuzzel-utils shown inside the launcher, as one of its modes. Its name on
  // the socket is "cliphist@3": one that comes after the mode was left is refused, and
  // a question asked after the choice is a menu of its own.
  property var borrowed: null
  property string borrowState: "" // while there are no rows
  property var lender: null
  property string awaited: ""
  property string answered: ""
  property int turn: 0

  function borrow(name) {
    giveBack();
    answered = "";
    turn++;
    awaited = `${name}@${turn}`;
    borrowState = "Looking…";
    patience.restart();
    Quickshell.execDetached([Modes.menus, "mode", name, awaited]);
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

  function lend(socket, request) {
    if (request.name !== awaited || lender) {
      send(socket, { ok: true }, false);
      send(socket, { code: 2, index: -1, text: "" }, true);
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
    if (!open) current = { name: name, lines: ({ apps: 15, focus: 8 })[name] ?? 0, search: search || "" };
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
    if (request.op === "list" && (request.name || "").includes("@")) {
      const follows = request.name === answered;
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
    } else if (request.op === "apps") {
      toggle("apps", request.search);
      send(socket, { ok: true }, true);
    } else if (request.op === "focus") {
      toggle("focus");
      send(socket, { ok: true, focus: true }, true);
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
          if (connected || root.asker !== socket) return;
          root.asker = null;
          root.current = null;
        }
      }
    }
  }
}
