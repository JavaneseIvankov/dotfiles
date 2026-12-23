import QtQuick
import QtTest
import qs.components
import "../../quickshell/utils/Tray.js" as T

TestCase {
  id: test
  name: "Tray"
  width: 400
  height: 200
  visible: true
  when: windowShown

  function entry(text, more) {
    return Object.assign({ text: text, enabled: true, isSeparator: false, hasChildren: false }, more || {});
  }

  readonly property var line: ({ isSeparator: true })

  function test_names() {
    compare(T.name("", "tray_linux_release", "systray", "9Router (Port 20128)"), "9Router (Port 20128)");
    compare(T.name("Orca", "", "Orca_status_icon_1", ""), "Orca");
    compare(T.name("", "Popyachsa AirPlay", "tray-icon tray app 3441-1", "● ready"), "Popyachsa AirPlay");
    compare(T.name("", "tray-icon", "systray", ""), "tray-icon", "better than nothing");
    compare(T.name("", "blueman", "blueman", ""), "blueman");
    compare([T.status("● ready"), T.status("Wi-Fi Networks"), T.status("")], ["ready", "", ""]);
    compare(T.heading([entry("Wi-Fi _Networks", { enabled: false })]), "Wi-Fi Networks");
    compare([T.heading([entry("Quit")]), T.heading([]), T.heading(undefined)], ["", "", ""]);
  }

  function test_rowsStandBelowWhatTheyBelongTo() {
    const more = entry("_More", { hasChildren: true }), top = [entry("Sync"), line, line, more, entry("Quit")];
    compare(T.rows([top, []], []).map((row) => [row.id, row.level, row.apart].join(" ")), ["entry:0:Sync 0 false", "entry:0:More 0 true", "entry:0:Quit 0 false"]);
    compare(T.rows([top, [entry("Deep"), entry("Deep")]], [more]).map((row) => row.id),
      ["entry:0:Sync", "entry:0:More", "entry:1:Deep", "entry:1:Deep#2", "entry:0:Quit"]);
    compare(T.rows([[line, entry("A")]], [])[0].apart, false, "nothing above it to be apart from");
    compare(T.rows([[entry("9Router", { enabled: false }), entry("9Router")]], [], "9Router").map((row) => row.id), ["entry:0:9Router"], "its name is said once");
  }

  // A network that comes up while the menu is open must not take the place of the chosen one.
  function test_aRowKeepsItsNameWhenOthersCome() {
    const before = T.rows([[entry("Home"), entry("Disconnect")]], []), after = T.rows([[entry("Cafe"), entry("Home"), entry("Disconnect")]], []);
    verify(before.every((row) => after.find((other) => other.id === row.id).entry.text === row.entry.text));
  }

  SystemRow {
    id: row
    width: 380
    property int level: 0
    property bool open: false
    row: ({ label: "Orca", glyph: "", value: "", fraction: -1, icon: "", enabled: true, action: true, holds: true, open: open, level: level, more: "" })
  }

  SignalSpy { id: activated; target: row; signalName: "activated" }

  function test_whatHoldsMoreSaysSo() {
    const sign = findChild(row, "holds");
    verify(sign.visible, "also without the pointer on it");
    const closed = sign.text;
    row.open = true;
    verify(sign.text !== closed);
    mouseClick(row, 370, 10);
    mouseClick(row, 100, 10);
    compare(activated.count, 2, "the sign does what the row does");
    const flat = row.step;
    row.level = 1;
    verify(row.step > flat);
    compare(row.height, Tokens.controlHeight);
  }
}
