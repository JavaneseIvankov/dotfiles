import QtQuick
import QtTest
import qs.components
import qs.modules.picker

// Pictures of ideas that are NOT built, drawn with the shell's own parts and made-up
// rows. Nothing here does anything. How to run it is in mockups.sh.
TestCase {
  id: test
  name: "Mockups"
  width: 1016
  height: 640
  visible: true
  when: windowShown

  property var rows: []
  property var mode: null
  property string aside: "" // which extra part to draw

  Rectangle { anchors.fill: parent; color: Tokens.ui }

  PickerModel {
    id: model
    modes: test.mode ? [test.mode] : []
    items: test.rows
  }

  PickerView {
    id: view
    x: -264
    width: 1280
    height: parent.height
    model: model
  }

  // The actions of one result.
  Rectangle {
    visible: test.aside === "actions"
    x: 308; y: 96
    width: 290
    height: actions.height + Tokens.gap * 2
    color: Tokens.bg2
    border.width: Tokens.border
    border.color: Tokens.ui3
    Column {
      id: actions
      y: Tokens.gap
      width: parent.width
      Repeater {
        model: [["Go there", "enter"], ["Bring here", "alt+1"], ["Close it", "alt+2"], ["Rename", "alt+3"], ["Copy title", "alt+4"]]
        Ground {
          id: action
          required property var modelData
          required property int index
          width: parent.width
          height: Tokens.controlHeight
          selected: index === 1
          ShellText { x: Tokens.margin; anchors.verticalCenter: parent.verticalCenter; text: action.modelData[0]; color: action.selected ? Tokens.tx : Tokens.body }
          ShellText { anchors.right: parent.right; anchors.rightMargin: Tokens.gap * 2; anchors.verticalCenter: parent.verticalCenter; text: action.modelData[1]; small: true }
        }
      }
    }
  }

  // A second label beside the first.
  Rectangle {
    visible: test.aside === "chain"
    x: 106; y: 15
    width: second.width + Tokens.gap * 2
    height: Tokens.buttonHeight
    color: Tokens.ui2
    ShellText { id: second; anchors.centerIn: parent; text: "Tabs"; small: true; color: Tokens.tx }
  }

  function make(name, text, options, list, height, width) {
    test.aside = options.aside || "";
    test.mode = options.mode === null ? null : Object.assign({ key: options.key || ".z", name: "", hint: "", empty: "", filters: {}, keepOrder: true, asks: false, most: 0,
      rows: () => list, search: () => "", actions: () => (options.actions || []).map(([key, label]) => ({ key: key, label: label })) }, options.mode);
    test.rows = list.map((row, i) => Object.assign({ id: String(i), icon: "" }, row));
    model.request = { name: options.name || "apps", lines: 15, search: text };
    findChild(view, "input").forceActiveFocus();
    if (options.locked) model.locked = options.locked;
    model.selected = 0;
    waitForRendering(view);
    wait(150);
    const image = grabImage(test);
    image.save(`${Qt.resolvedUrl(".").toString().replace("file://", "")}${name}.png`);
  }

  function test_pictures() {
    make("mock-actions", ".w rel", { key: ".w", aside: "actions", mode: { name: "Windows" }, actions: [["ctrl+o", "more"], ["enter", "go there"]] },
      ["Release notes (browser)", "Relay settings (settings)", "Build log (terminal)", "Shopping list (planner)", "Inbox (mail)", "Ideas (notes)"].map((label, i) => ({ label: label, note: "workspace " + (i < 3 ? 1 : 2) })));
    make("mock-chain", "       rel", { key: ".w", locked: ".w", aside: "chain", mode: { name: "Windows" }, actions: [["enter", "go there"]] },
      [{ label: "Release notes (browser)", note: "workspace 1" }, { label: "Release checklist (wiki.example)", note: "tab" }, { label: "Relay settings (settings)", note: "workspace 2" }, { label: "Releases (git.example)", note: "tab" }]);
    make("mock-send", ".a docs > also check the links", { key: ".a", mode: { name: "Agents" }, actions: [["ctrl+enter", "send to docs-cleanup"]] },
      [{ label: "docs-cleanup", note: "working 11m", mark: "working", preview: "Will be sent to docs-cleanup:\n\nalso check the links" }]);
    make("mock-elsewhere", "invoice", { mode: { name: "Apps" }, key: "i", actions: [["shift+enter", "run as command"], ["enter", "go there"]] },
      [{ label: "Invoice draft (planner)", note: "no app · found in Windows" }, { label: "Send the invoice", note: "Todo" }, { label: "~/documents/invoices", note: "Folders" }]);
    make("mock-notifications", ".n", { key: ".n", mode: { name: "Notifications", hint: "app or text" }, actions: [["enter", "open"], ["alt+1", "close"], ["alt+0", "close all"]] },
      [{ label: "Build finished", note: "ci 2m", preview: "Build finished\n\nAll 214 checks passed on main." }, { label: "Lunch at 12:30?", note: "chat 9m" }, { label: "Battery is charged", note: "system 1h" }]);
    make("mock-projects", ".p", { key: ".p", mode: { name: "Projects", hint: "project or branch" }, actions: [["enter", "open in Orca"], ["alt+1", "terminal"], ["alt+2", "new session"]] },
      [{ label: "web-shop", note: "main" }, { label: "web-shop / checkout-form", note: "1 session waiting", mark: "needs" }, { label: "web-shop / faster-search", note: "1 session working", mark: "working" }, { label: "api", note: "main" }]);
    make("mock-emoji", ".m arrow", { key: ".m", mode: { name: "Symbols" }, actions: [["enter", "copy"], ["alt+1", "type it"]] },
      [{ label: "→  rightwards arrow" }, { label: "←  leftwards arrow" }, { label: "⇒  rightwards double arrow" }, { label: "↻  clockwise open circle arrow" }]);
    make("mock-nudge", ".e", { key: ".e", mode: { name: "Commands", hint: "what to do" }, actions: [["enter", "run"]] },
      [{ label: "Screenshot › Area", note: "searched 6 times · try  super+e s a" }, { label: "Toggle UI & Layout › Toggle Status Bar", note: "super+e t b" }, { label: "Notifications", note: "super+e n" }]);
  }
}
