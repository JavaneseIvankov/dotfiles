import QtQuick
import QtTest
import "../../quickshell/modules/bar"
import "../../quickshell/components"
import "../../quickshell/utils/Format.js" as F

// Rendering seam for the bar's pure-render components (no Quickshell import,
// so these run under qmltestrunner offscreen).
TestCase {
  name: "BarModules"

  // Minimal stand-in for NiriState: same public surface, driven by the reducer.
  function niriWith(events) {
    var state = F.niriInitialState();
    for (var i = 0; i < events.length; i++) state = F.applyNiriEvent(state, events[i]);
    return {
      state: state,
      workspacesOnOutput: function (output) { return F.workspacesForOutput(state, output); },
      focusedWindow: function () { return F.focusedWindow(state); }
    };
  }

  Component {
    id: workspacesComp
    ModuleWorkspaces {}
  }

  Component {
    id: windowComp
    ModuleWindow {}
  }

  Component {
    id: separatorComp
    BarSeparator {}
  }

  // Row children include the Repeater itself; delegates carry modelData.
  function delegateCount(row) {
    var n = 0;
    for (var i = 0; i < row.children.length; i++) {
      if (row.children[i].modelData !== undefined) n++;
    }
    return n;
  }

  function test_separator_renders_pipe() {
    var sep = createTemporaryObject(separatorComp, null);
    compare(sep.text, "|");
    compare(sep.implicitHeight, 26);
  }

  function test_workspaces_render_one_button_per_workspace() {
    var niri = niriWith([{ WorkspacesChanged: { workspaces: [
      { id: 1, idx: 1, name: "(1)main", output: "eDP-1", is_active: false, is_urgent: false },
      { id: 4, idx: 2, name: null, output: "eDP-1", is_active: true, is_urgent: false }
    ] } }]);
    var row = createTemporaryObject(workspacesComp, null, { niri: niri, output: "eDP-1" });
    verify(row !== null);
    compare(delegateCount(row), 2);
  }

  function test_workspaces_filtered_by_output() {
    var niri = niriWith([{ WorkspacesChanged: { workspaces: [
      { id: 1, idx: 1, name: null, output: "eDP-1" },
      { id: 2, idx: 2, name: null, output: "HDMI-A-1" }
    ] } }]);
    var row = createTemporaryObject(workspacesComp, null, { niri: niri, output: "HDMI-A-1" });
    verify(row !== null);
    compare(delegateCount(row), 1);
  }

  function test_window_module_shows_focused_title() {
    var niri = niriWith([
      { WindowsChanged: { windows: [
        { id: 53, title: "Obsidian", is_focused: false },
        { id: 58, title: "Orca", is_focused: true }
      ] } },
      { WindowFocusChanged: { id: 58 } }
    ]);
    var mod = createTemporaryObject(windowComp, null, { niri: niri });
    compare(mod.text, "Orca");
    verify(mod.visible);
  }

  function test_window_module_hidden_without_focus() {
    var niri = niriWith([{ WindowsChanged: { windows: [] } }]);
    var mod = createTemporaryObject(windowComp, null, { niri: niri });
    compare(mod.text, "");
    verify(!mod.visible);
  }

  function test_module_geometry_matches_waybar_style() {
    var sep = createTemporaryObject(separatorComp, null);
    // .module { padding 0 5px; margin-bottom 4px } with bar height 30.
    compare(sep.implicitHeight, 26);
    compare(sep.fontSize, 13);
    compare(sep.fontFamily, "JetBrainsMono Nerd Font");
    compare(sep.color.r, 0);
    compare(sep.color.g, 0);
    compare(sep.color.b, 0);
    fuzzyCompare(sep.color.a, 0.5, 0.01);
  }
}
