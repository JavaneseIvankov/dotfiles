import QtQuick
import QtTest
import "../../quickshell/utils/Format.js" as F

TestCase {
  name: "BarNiriEvents"

  function initialState() {
    return F.applyNiriEvent(F.niriInitialState(), {
      WorkspacesChanged: { workspaces: [
        { id: 1, idx: 1, name: "(1)main", output: "eDP-1", is_active: false, is_focused: false, is_urgent: false, active_window_id: 53 },
        { id: 4, idx: 2, name: null, output: "eDP-1", is_active: true, is_focused: true, is_urgent: false, active_window_id: 58 },
        { id: 5, idx: 3, name: null, output: "eDP-1", is_active: false, is_focused: false, is_urgent: false, active_window_id: null }
      ] }
    });
  }

  function test_workspaces_changed_sets_state() {
    var s = initialState();
    compare(s.workspaces.length, 3);
    compare(F.workspacesForOutput(s, "eDP-1").length, 3);
    compare(F.workspacesForOutput(s, "HDMI-A-1").length, 0);
    compare(F.workspacesForOutput(s, "").map(function (w) { return w.idx; }).join(","), "1,2,3");
  }

  function test_windows_changed_and_focused_window() {
    var s = initialState();
    s = F.applyNiriEvent(s, { WindowsChanged: { windows: [
      { id: 53, title: "Obsidian", app_id: "obsidian", workspace_id: 1, is_focused: false },
      { id: 58, title: "Orca", app_id: "orca-ide", workspace_id: 4, is_focused: true }
    ] } });
    compare(s.windows.length, 2);
    compare(F.focusedWindow(s).title, "Orca");
  }

  function test_window_focus_changed_updates_flags() {
    var s = initialState();
    s = F.applyNiriEvent(s, { WindowsChanged: { windows: [
      { id: 53, title: "Obsidian", is_focused: false },
      { id: 58, title: "Orca", is_focused: true }
    ] } });
    s = F.applyNiriEvent(s, { WindowFocusChanged: { id: 53 } });
    compare(F.focusedWindow(s).title, "Obsidian");
    verify(s.windows[0].is_focused);
    verify(!s.windows[1].is_focused);
    // focusing nothing clears the title
    s = F.applyNiriEvent(s, { WindowFocusChanged: { id: null } });
    compare(F.focusedWindow(s), null);
  }

  function test_windows_of_the_shown_workspace_left_to_right() {
    var place = (column, row) => ({ pos_in_scrolling_layout: column ? [column, row] : null });
    var s = F.applyNiriEvent(initialState(), { WindowsChanged: { windows: [
      { id: 1, workspace_id: 4, layout: place(2, 1) }, { id: 2, workspace_id: 4, layout: place(1, 2) },
      { id: 3, workspace_id: 4, layout: place(0) }, { id: 4, workspace_id: 1, layout: place(1, 1) },
      { id: 5, workspace_id: 4, layout: place(1, 1) }] } });
    compare(F.windowsForOutput(s, "eDP-1").map((w) => w.id), [5, 2, 1, 3]);
    s = F.applyNiriEvent(s, { WindowLayoutsChanged: { changes: [[1, place(1, 0)]] } });
    compare(F.windowsForOutput(s, "eDP-1")[0].id, 1, "moved");
    compare(F.windowsForOutput(s, "HDMI-A-1"), []);
  }

  function test_window_opened_or_changed_appends_and_replaces() {
    var s = initialState();
    s = F.applyNiriEvent(s, { WindowOpenedOrChanged: { window: { id: 60, title: "A", is_focused: true } } });
    compare(s.windows.length, 1);
    compare(s.focusedWindowId, 60);
    s = F.applyNiriEvent(s, { WindowOpenedOrChanged: { window: { id: 60, title: "B", is_focused: true } } });
    compare(s.windows.length, 1);
    compare(s.windows[0].title, "B");
  }

  function test_window_closed_removes_and_clears_focus() {
    var s = initialState();
    s = F.applyNiriEvent(s, { WindowsChanged: { windows: [{ id: 58, title: "Orca", is_focused: true }] } });
    s = F.applyNiriEvent(s, { WindowFocusChanged: { id: 58 } });
    s = F.applyNiriEvent(s, { WindowClosed: { id: 58 } });
    compare(s.windows.length, 0);
    compare(s.focusedWindowId, null);
    compare(F.focusedWindow(s), null);
  }

  function test_workspace_activated_moves_active_flag() {
    var s = initialState();
    s = F.applyNiriEvent(s, { WorkspaceActivated: { id: 5, focused: true } });
    var active = s.workspaces.filter(function (w) { return w.is_active; });
    compare(active.length, 1);
    compare(active[0].id, 5);
    var focused = s.workspaces.filter(function (w) { return w.is_focused; });
    compare(focused.length, 1);
    compare(focused[0].id, 5);
  }

  function test_workspace_activated_unfocused_keeps_focus() {
    var s = initialState();
    s = F.applyNiriEvent(s, { WorkspaceActivated: { id: 5, focused: false } });
    compare(s.workspaces.filter(function (w) { return w.is_active; })[0].id, 5);
    compare(s.workspaces.filter(function (w) { return w.is_focused; })[0].id, 4);
  }

  function test_workspace_urgency_events() {
    var s = initialState();
    s = F.applyNiriEvent(s, { WorkspaceUrgencyChanged: { id: 1, urgent: true } });
    compare(s.workspaces[0].is_urgent, true);
    s = F.applyNiriEvent(s, { WindowUrgencyChanged: { id: 53, urgent: true } });
    // unknown window id is ignored
    compare(s.windows.length, 0);
  }

  function test_workspace_active_window_changed() {
    var s = initialState();
    s = F.applyNiriEvent(s, { WorkspaceActiveWindowChanged: { workspace_id: 5, active_window_id: 60 } });
    compare(s.workspaces[2].active_window_id, 60);
  }

  function test_onlyOneWindowHasTheFocus() {
    var s = F.applyNiriEvent(F.niriInitialState(), { WindowsChanged: { windows: [{ id: 1, is_focused: true }, { id: 2, is_focused: false }] } });
    s = F.applyNiriEvent(s, { WindowOpenedOrChanged: { window: { id: 3, is_focused: true } } });
    compare(s.windows.map(function (w) { return w.is_focused; }), [false, false, true]);
    s = F.applyNiriEvent(s, { WindowFocusChanged: { id: null } });
    compare(s.windows.filter(function (w) { return w.is_focused; }), []);
  }

  function test_unknown_events_are_ignored() {
    var s = initialState();
    var before = JSON.stringify(s.workspaces);
    s = F.applyNiriEvent(s, { KeyboardLayoutsChanged: { keyboard_layouts: { names: ["English (US)"], current_idx: 0 } } });
    s = F.applyNiriEvent(s, { OverviewOpenedOrClosed: { is_open: false } });
    s = F.applyNiriEvent(s, { ConfigLoaded: { failed: false } });
    compare(JSON.stringify(s.workspaces), before);
    // null / malformed events do not throw
    s = F.applyNiriEvent(s, null);
    verify(s !== null);
  }

  function test_events_do_not_mutate_previous_state() {
    var a = initialState();
    var snapshot = JSON.stringify(a.workspaces);
    var b = F.applyNiriEvent(a, { WorkspaceUrgencyChanged: { id: 1, urgent: true } });
    compare(JSON.stringify(a.workspaces), snapshot);
    compare(b.workspaces[0].is_urgent, true);
  }

  function test_parse_niri_line() {
    var ev = F.parseNiriLine('{"WindowFocusChanged":{"id":58}}');
    compare(ev.WindowFocusChanged.id, 58);
    compare(F.parseNiriLine(""), null);
    compare(F.parseNiriLine("not json"), null);
  }
}
