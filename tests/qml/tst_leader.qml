import QtQuick
import QtTest
import "../../quickshell/modules/leader"

// Offscreen tests for the leader menu logic seam: key -> action resolution,
// submenu traversal, Escape reset, role token -> provider resolution, and the
// rendered tree's top-level keys. Nothing spawns: the executor only records.
TestCase {
  name: "Leader"

  // Mirrors quickshell/generated/leader.json (all nine top-level keys plus the
  // nested Danger Layer and Display Scale submenus).
  readonly property string leaderJson: '{"trigger":"$MOD + e","root":{"kind":"submenu","key":null,"label":"Leader","children":['
    + '{"kind":"submenu","key":"e","label":"Launch (Aplikasi Khusus)","children":['
    + '{"kind":"action","key":"b","label":"Web Browser","action":{"kind":"launch","role":"$BROWSER"}},'
    + '{"kind":"action","key":"a","label":"Ask AI","action":{"kind":"launch","role":"$AI_PROMPT"}},'
    + '{"kind":"action","key":"p","label":"Productivity","action":{"kind":"launch_or_focus","role":"$TASK_TRACKER"}}]},'
    + '{"kind":"submenu","key":"s","label":"Screenshot","children":['
    + '{"kind":"action","key":"a","label":"Area","action":{"kind":"screenshot","arg":"area"}},'
    + '{"kind":"action","key":"s","label":"Screen","action":{"kind":"screenshot","arg":"screen"}},'
    + '{"kind":"action","key":"w","label":"Window","action":{"kind":"screenshot","arg":"window"}}]},'
    + '{"kind":"submenu","key":"f","label":"Files & Search","children":['
    + '{"kind":"action","key":"m","label":"File Manager GUI","action":{"kind":"launch","role":"$FILE_MANAGER"}}]},'
    + '{"kind":"submenu","key":"r","label":"Rename","children":['
    + '{"kind":"action","key":"w","label":"Rename Window","action":{"kind":"launch","role":"$WINDOW_RENAMER"}}]},'
    + '{"kind":"submenu","key":"t","label":"Toggle UI & Layout","children":['
    + '{"kind":"action","key":"b","label":"Toggle Status Bar","action":{"kind":"toggle","role":"$BAR_TOGGLER"}},'
    + '{"kind":"action","key":"t","label":"Toggle Tabbed Column","action":{"kind":"layout","arg":"toggle_tabbed_display"}}]},'
    + '{"kind":"submenu","key":"d","label":"Dictation (STT)","children":['
    + '{"kind":"action","key":"e","label":"English (Fast)","action":{"kind":"toggle","role":"$DICTATION_EN"}}]},'
    + '{"kind":"action","key":"n","label":"Notification Center","action":{"kind":"toggle","role":"$NOTIFICATION_CENTER"}},'
    + '{"kind":"submenu","key":"p","label":"Power & Session","children":['
    + '{"kind":"action","key":"l","label":"Lock","action":{"kind":"system","arg":"lock"}},'
    + '{"kind":"action","key":"s","label":"Sleep / Suspend","action":{"kind":"system","arg":"suspend"}},'
    + '{"kind":"action","key":"m","label":"Monitors Off","action":{"kind":"system","arg":"power_off_monitors"}},'
    + '{"kind":"submenu","key":"o","label":"Danger Layer (Aksi Kritis)","children":['
    + '{"kind":"action","key":"r","label":"Reboot","action":{"kind":"system","arg":"reboot"}},'
    + '{"kind":"action","key":"o","label":"Power Off","action":{"kind":"system","arg":"poweroff"}}]}]},'
    + '{"kind":"submenu","key":"l","label":"Laptop Display Controls (Internal eDP-1)","children":['
    + '{"kind":"submenu","key":"s","label":"Display Scale","children":['
    + '{"kind":"action","key":"1","label":"Scale 1.0 (100%)","action":{"kind":"scale","arg":"1.0"}},'
    + '{"kind":"action","key":"2","label":"Scale 1.1 (110%)","action":{"kind":"scale","arg":"1.1"}},'
    + '{"kind":"action","key":"3","label":"Scale 1.2 (120%)","action":{"kind":"scale","arg":"1.2"}},'
    + '{"kind":"action","key":"4","label":"Scale 1.3 (130%)","action":{"kind":"scale","arg":"1.3"}}]}]}'
    + ']}}'

  readonly property string rolesJson: '{"order":["$BROWSER","$SCREEN_LOCKER","$BAR_TOGGLER","$AI_PROMPT","$TASK_TRACKER","$FILE_MANAGER","$WINDOW_RENAMER","$DICTATION_EN","$NOTIFICATION_CENTER"],"tokens":{'
    + '"$BROWSER":{"token":"$BROWSER","provider":"vivaldi-stable --remote-debugging-port=9222"},'
    + '"$SCREEN_LOCKER":{"token":"$SCREEN_LOCKER","provider":"swaylock"},'
    + '"$BAR_TOGGLER":{"token":"$BAR_TOGGLER","provider":"pkill -x waybar || waybar --config ~/.config/waybar/config.niri.jsonc &"},'
    + '"$AI_PROMPT":{"token":"$AI_PROMPT","provider":"Browser membuka ChatGPT temporary chat"},'
    + '"$TASK_TRACKER":{"token":"$TASK_TRACKER","provider":"flatpak run com.super_productivity.SuperProductivity"},'
    + '"$FILE_MANAGER":{"token":"$FILE_MANAGER","provider":"thunar"},'
    + '"$WINDOW_RENAMER":{"token":"$WINDOW_RENAMER","provider":"fuzzel-utils rename-window"},'
    + '"$DICTATION_EN":{"token":"$DICTATION_EN","provider":"hyprwhspr record toggle"},'
    + '"$NOTIFICATION_CENTER":{"token":"$NOTIFICATION_CENTER","provider":"swaync-client -t"}}}'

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
    model.setModels(JSON.parse(leaderJson), JSON.parse(rolesJson));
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

  function test_roleTokenResolvesToProvider() {
    compare(model.resolveRole("$SCREEN_LOCKER"), "swaylock");
    compare(model.resolveRole("$FILE_MANAGER"), "thunar");
    compare(model.resolveRole("$NOPE"), "");
  }

  function test_systemLockRoutesThroughRole() {
    model.pressKey("p");
    var hit = model.pressKey("l");
    compare(hit.action.kind, "system");
    compare(hit.command, "swaylock");
  }

  function test_argActionsResolveToCompositorCommands() {
    model.pressKey("t");
    compare(model.pressKey("t").command, "niri msg action toggle-tabbed-display");
    model.reset();
    model.pressKey("s");
    compare(model.pressKey("a").command, "grim -g \"$(slurp)\" - | wl-copy");
    compare(model.pressKey("w").command, "niri msg action screenshot-window");
    model.reset();
    model.pressKey("p");
    model.pressKey("o");
    compare(model.pressKey("r").command, "systemctl reboot");
  }

  function test_nestedScaleSubmenu() {
    model.pressKey("l");
    compare(model.childKeys(), ["s"]);
    model.pressKey("s");
    compare(model.childKeys(), ["1", "2", "3", "4"]);
    compare(model.pressKey("3").command, "niri msg output eDP-1 scale 1.2");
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
    compare(executor.lastCommand, "pkill -x waybar || waybar --config ~/.config/waybar/config.niri.jsonc &");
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
    compare(hit.command, "swaylock");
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
