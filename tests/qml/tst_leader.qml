import QtQuick
import QtTest
import "../../quickshell/modules/leader"

// Offscreen tests for the leader menu logic seam: key -> action resolution,
// submenu traversal, Escape reset, model commands, and the
// rendered tree's top-level keys. Nothing spawns: the executor only records.
TestCase {
  name: "Leader"

  // Mirrors quickshell/generated/leader.json (all nine top-level keys plus the
  // nested Danger Layer and Display Scale submenus).
  readonly property string leaderJson: '{"trigger":"$MOD + e","root":{"kind":"submenu","key":null,"label":"Leader","children":['
    + '{"kind":"submenu","key":"e","label":"Launch (Aplikasi Khusus)","children":['
    + '{"kind":"action","key":"b","label":"Web Browser","action":{"kind":"launch","role":"$BROWSER"},"command":"vivaldi-stable --remote-debugging-port=9222"},'
    + '{"kind":"action","key":"a","label":"Ask AI","action":{"kind":"launch","role":"$AI_PROMPT"},"command":"vivaldi-stable --remote-debugging-port=9222 --new-window \\"https://chatgpt.com/?temporary-chat=true\\""},'
    + '{"kind":"action","key":"p","label":"Productivity","action":{"kind":"launch_or_focus","role":"$TASK_TRACKER"},"command":"~/scripts/launch-or-focus.sh superProductivity \\"/usr/bin/superproductivity\\""}]},'
    + '{"kind":"submenu","key":"s","label":"Screenshot","children":['
    + '{"kind":"action","key":"a","label":"Area","action":{"kind":"screenshot","arg":"area"},"command":"~/scripts/area-screenshot.sh"},'
    + '{"kind":"action","key":"s","label":"Screen","action":{"kind":"screenshot","arg":"screen"},"command":"sh -c \\"grim - | wl-copy && notify-send \\\\\\"Full screenshot copied to clipboard\\\\\\"\\""},'
    + '{"kind":"action","key":"w","label":"Window","action":{"kind":"screenshot","arg":"window"},"command":"niri msg action screenshot-window"}]},'
    + '{"kind":"submenu","key":"f","label":"Files & Search","children":['
    + '{"kind":"action","key":"m","label":"File Manager GUI","action":{"kind":"launch","role":"$FILE_MANAGER"},"command":"kitty -o confirm_os_window_close=0 --class yazi yazi"}]},'
    + '{"kind":"submenu","key":"r","label":"Rename","children":['
    + '{"kind":"action","key":"w","label":"Rename Window","action":{"kind":"launch","role":"$WINDOW_RENAMER"},"command":"fuzzel-utils rename-window"}]},'
    + '{"kind":"submenu","key":"t","label":"Toggle UI & Layout","children":['
    + '{"kind":"action","key":"b","label":"Toggle Status Bar","action":{"kind":"toggle","role":"$BAR_TOGGLER"},"command":"~/scripts/toggle-waybar.sh"},'
    + '{"kind":"action","key":"t","label":"Toggle Tabbed Column","action":{"kind":"layout","arg":"toggle_tabbed_display"},"command":"niri msg action toggle-column-tabbed-display"}]},'
    + '{"kind":"submenu","key":"d","label":"Dictation (STT)","children":['
    + '{"kind":"action","key":"e","label":"English (Fast)","action":{"kind":"toggle","role":"$DICTATION_EN"},"command":"hyprwhspr record toggle"}]},'
    + '{"kind":"action","key":"n","label":"Notification Center","action":{"kind":"toggle","role":"$NOTIFICATION_CENTER"},"command":"swaync-client -t"},'
    + '{"kind":"submenu","key":"p","label":"Power & Session","children":['
    + '{"kind":"action","key":"l","label":"Lock","action":{"kind":"system","arg":"lock"},"command":"swaylock --grace 1"},'
    + '{"kind":"action","key":"s","label":"Sleep / Suspend","action":{"kind":"system","arg":"suspend"},"command":"swaylock --grace 0; systemctl suspend"},'
    + '{"kind":"action","key":"m","label":"Monitors Off","action":{"kind":"system","arg":"power_off_monitors"},"command":"niri msg action power-off-monitors"},'
    + '{"kind":"submenu","key":"o","label":"Danger Layer (Aksi Kritis)","children":['
    + '{"kind":"action","key":"r","label":"Reboot","action":{"kind":"system","arg":"reboot"},"command":"reboot"},'
    + '{"kind":"action","key":"o","label":"Power Off","action":{"kind":"system","arg":"poweroff"},"command":"poweroff"}]}]},'
    + '{"kind":"submenu","key":"l","label":"Laptop Display Controls (Internal eDP-1)","children":['
    + '{"kind":"submenu","key":"s","label":"Display Scale","children":['
    + '{"kind":"action","key":"1","label":"Scale 1.0 (100%)","action":{"kind":"scale","arg":"1.0"},"command":"wlr-randr --output eDP-1 --scale 1"},'
    + '{"kind":"action","key":"2","label":"Scale 1.1 (110%)","action":{"kind":"scale","arg":"1.1"},"command":"wlr-randr --output eDP-1 --scale 1.1"},'
    + '{"kind":"action","key":"3","label":"Scale 1.2 (120%)","action":{"kind":"scale","arg":"1.2"},"command":"wlr-randr --output eDP-1 --scale 1.2"},'
    + '{"kind":"action","key":"4","label":"Scale 1.3 (130%)","action":{"kind":"scale","arg":"1.3"},"command":"wlr-randr --output eDP-1 --scale 1.3"}]}]}'
    + ']}}'

  LeaderModel {
    id: model
  }

  LeaderExecutor {
    id: executor
  }

  SignalSpy {
    id: spy
    target: executor
    signalName: "executed"
  }

  function init() {
    model.setModel(JSON.parse(leaderJson));
    executor.lastAction = null;
    executor.lastCommand = "";
    spy.clear();
  }

  function test_renderedTreeMatchesLeaderModel() {
    compare(model.childKeys(), ["e", "s", "f", "r", "t", "d", "n", "p", "l"]);
    compare(model.childLabels()[0], "Launch (Aplikasi Khusus)");
    compare(model.childLabels()[7], "Power & Session");
    compare(model.childLabels()[8], "Laptop Display Controls (Internal eDP-1)");
    compare(model.children.length, 9);
  }

  function test_submenuTraversal() {
    verify(model.atRoot);
    compare(model.pressKey("p"), null);
    compare(model.path, ["p"]);
    compare(model.childKeys(), ["l", "s", "m", "o"]);
    compare(model.pressKey("o"), null);
    compare(model.path, ["p", "o"]);
    compare(model.childKeys(), ["r", "o"]);
    compare(model.current.label, "Danger Layer (Aksi Kritis)");
    // Unknown keys never move the cursor.
    compare(model.pressKey("z"), null);
    compare(model.path, ["p", "o"]);
  }

  function test_keyResolvesToRoleAction() {
    model.pressKey("e");
    var hit = model.pressKey("b");
    compare(hit.action.kind, "launch");
    compare(hit.action.role, "$BROWSER");
    compare(hit.command, "vivaldi-stable --remote-debugging-port=9222");
  }

  function test_leavesReturnTheirModelCommand() {
    model.pressKey("t");
    compare(model.pressKey("t").command, "niri msg action toggle-column-tabbed-display");
    model.reset();
    model.pressKey("s");
    compare(model.pressKey("a").command, "~/scripts/area-screenshot.sh");
    compare(model.pressKey("w").command, "niri msg action screenshot-window");
    model.reset();
    model.pressKey("p");
    model.pressKey("o");
    compare(model.pressKey("r").command, "reboot");
  }

  function test_nestedScaleSubmenu() {
    model.pressKey("l");
    compare(model.childKeys(), ["s"]);
    model.pressKey("s");
    compare(model.childKeys(), ["1", "2", "3", "4"]);
    compare(model.pressKey("3").command, "wlr-randr --output eDP-1 --scale 1.2");
  }

  function test_escapeResetsFromAnyDepth() {
    model.pressKey("p");
    model.pressKey("o");
    compare(model.path, ["p", "o"]);
    model.reset();
    compare(model.path, []);
    verify(model.atRoot);
    compare(model.childKeys().length, 9);
  }

  function test_executorSeamRecordsWithoutSpawning() {
    model.pressKey("t");
    var hit = model.pressKey("b");
    executor.execute(hit.action, hit.command);
    compare(spy.count, 1);
    compare(executor.lastCommand, "~/scripts/toggle-waybar.sh");
    compare(executor.lastAction.role, "$BAR_TOGGLER");
    compare(spy.signalArguments[0][1], executor.lastCommand);
  }

  function test_leafActionClosesAndResets() {
    model.pressKey("d");
    var hit = model.pressKey("e");
    compare(hit.command, "hyprwhspr record toggle");
    model.reset();
    compare(model.path, []);
  }

  function test_menuIgnoresKeysWhileClosed() {
    verify(!model.opened);
    compare(model.handleKey("p"), null);
    compare(model.path, []);
    compare(model.handleKey("Escape"), null);
    verify(!model.opened);
  }

  function test_menuOpensTraversesThenLeafCloses() {
    model.open();
    verify(model.opened);
    compare(model.handleKey("p"), null);
    compare(model.path, ["p"]);
    var hit = model.handleKey("l");
    compare(hit.command, "swaylock --grace 1");
    verify(!model.opened);
    compare(model.path, []);
  }

  function test_escapeAtAnyDepthClosesAndResets() {
    model.open();
    model.handleKey("l");
    model.handleKey("s");
    compare(model.path, ["l", "s"]);
    compare(model.handleKey("Escape"), null);
    verify(!model.opened);
    compare(model.path, []);
    // Reopening starts at the top level again.
    model.open();
    compare(model.childKeys().length, 9);
  }

  function test_backspaceGoesUpOneLevel() {
    model.open();
    model.handleKey("p");
    model.handleKey("o");
    compare(model.titles, ["Leader", "Power & Session", "Danger Layer"]);
    compare(model.handleKey("Backspace"), null);
    compare(model.path, ["p"]);
    model.handleKey("Backspace");
    model.handleKey("Backspace");
    compare(model.path, []);
    verify(model.opened);
  }

  // "proposal" was typed for something else, and p, o, o is Power Off.
  function test_aWordChoosesNothing() {
    model.open();
    const hits = "proposal".split("").map((letter) => model.handleKey(letter)).filter(Boolean);
    compare(hits, []);
    compare([model.path, model.wrong, model.opened], [["p"], "r", true], "it stops at the first letter that is not there");
    model.handleKey("Backspace");
    compare([model.path, model.wrong], [["p"], ""], "and goes on where it was");
    compare(model.handleKey("l").command, "swaylock --grace 1");
    model.open();
    compare(model.wrong, "");
    model.handleKey("z");
    model.handleKey("Up");
    compare(JSON.parse(model.stateJson()).wrong, "z");
    model.handleKey("Escape");
    model.open();
    compare(model.wrong, "", "opened again it is new");
    model.handleKey("Down");
    compare(model.wrong, "", "only letters are words");
  }

  function test_toggleAndStateJson() {
    model.toggle();
    verify(model.opened);
    var s0 = JSON.parse(model.stateJson());
    compare(s0.open, true);
    compare(s0.path, []);
    compare(s0.keys, ["e", "s", "f", "r", "t", "d", "n", "p", "l"]);
    compare(s0.labels.length, 9);
    model.handleKey("p");
    var s1 = JSON.parse(model.stateJson());
    compare(s1.path, ["p"]);
    compare(s1.keys, ["l", "s", "m", "o"]);
    compare(s1.labels[3], "Danger Layer (Aksi Kritis)");
    model.toggle();
    verify(!model.opened);
    compare(model.path, []);
  }
}
