pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Lists that something outside the shell wants a choice from, and the app launcher.
// scripts/menu-bin/fuzzel asks in place of fuzzel, one JSON line per request:
//   {"op":"list","name":"switch","items":[["label","icon"]],"prompt":"SWITCH:",...}
//   {"op":"apps"}                     open the app launcher, or close it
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

  // The shell's own ones: "apps", and "calendar", which is not a list but takes the
  // same place.
  function toggle(name) {
    const open = current && current.name === name;
    cancel();
    if (!open) current = { name: name, lines: name === "apps" ? 15 : 0 };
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
    if (request.op === "list") {
      cancel();
      asker = socket;
      current = request;
      send(socket, { ok: true }, false);
    } else if (request.op === "leader") {
      leaderAsked();
      send(socket, { leader: true }, true);
    } else if (request.op === "apps") {
      toggle("apps");
      send(socket, { ok: true }, true);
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
          if (connected || root.asker !== socket) return;
          root.asker = null;
          root.current = null;
        }
      }
    }
  }
}
