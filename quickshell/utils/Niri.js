.pragma library

// What niri tells, as the lists the bar shows. Pure: services/Niri.qml has the stream.

// ----------------------------------------------------------- workspaces

// waybar niri/workspaces: explicit workspace name wins, else the index.
function workspaceLabel(ws) {
  if (!ws) return "";
  if (ws.name !== null && ws.name !== undefined && String(ws.name).length > 0) {
    return String(ws.name);
  }
  return String(ws.idx === undefined || ws.idx === null ? "" : ws.idx);
}

function sortWorkspaces(list) {
  var arr = (list || []).slice();
  arr.sort(function (a, b) { return (Number(a.idx) || 0) - (Number(b.idx) || 0); });
  return arr;
}

// -------------------------------------------------------- niri events

function niriInitialState() {
  return { workspaces: [], windows: [], focusedWindowId: null };
}

function cloneState(s) {
  return {
    workspaces: (s.workspaces || []).slice(),
    windows: (s.windows || []).slice(),
    focusedWindowId: s.focusedWindowId === undefined ? null : s.focusedWindowId
  };
}

function findById(list, id) {
  for (var i = 0; i < list.length; i++) {
    if (list[i].id === id) return i;
  }
  return -1;
}

// One window has the focus, so all others do not: niri does not repeat that.
function focusOnly(s, id) {
  s.focusedWindowId = id === undefined ? null : id;
  s.windows = s.windows.map(function (w) {
    return !!w.is_focused === (w.id === s.focusedWindowId) ? w : Object.assign({}, w, { is_focused: w.id === s.focusedWindowId });
  });
}

// Pure reducer over niri's IPC event stream (niri msg --json event-stream).
// Unknown events are ignored so new niri releases cannot break the bar.
function applyNiriEvent(state, event) {
  var s = cloneState(state || niriInitialState());
  if (!event) return s;

  if (event.WorkspacesChanged) {
    s.workspaces = (event.WorkspacesChanged.workspaces || []).slice();
    return s;
  }
  if (event.WindowsChanged) {
    s.windows = (event.WindowsChanged.windows || []).slice();
    return s;
  }
  if (event.WindowOpenedOrChanged) {
    var w = event.WindowOpenedOrChanged.window;
    if (!w) return s;
    var wi = findById(s.windows, w.id);
    if (wi >= 0) s.windows[wi] = w; else s.windows.push(w);
    if (w.is_focused) focusOnly(s, w.id);
    return s;
  }
  if (event.WindowLayoutsChanged) {
    (event.WindowLayoutsChanged.changes || []).forEach(function (change) {
      var li = findById(s.windows, change[0]);
      if (li >= 0) s.windows[li] = Object.assign({}, s.windows[li], { layout: change[1] });
    });
    return s;
  }
  if (event.WindowClosed) {
    var ci = findById(s.windows, event.WindowClosed.id);
    if (ci >= 0) s.windows.splice(ci, 1);
    if (s.focusedWindowId === event.WindowClosed.id) s.focusedWindowId = null;
    return s;
  }
  if (event.WindowFocusChanged) {
    focusOnly(s, event.WindowFocusChanged.id);
    return s;
  }
  if (event.WindowFocusTimestampChanged) {
    var ti = findById(s.windows, event.WindowFocusTimestampChanged.id);
    if (ti >= 0) s.windows[ti] = Object.assign({}, s.windows[ti], { focus_timestamp: event.WindowFocusTimestampChanged.focus_timestamp });
    return s;
  }
  if (event.WindowUrgencyChanged) {
    var ui = findById(s.windows, event.WindowUrgencyChanged.id);
    if (ui >= 0) s.windows[ui] = Object.assign({}, s.windows[ui], { is_urgent: !!event.WindowUrgencyChanged.urgent });
    return s;
  }
  if (event.WorkspaceUrgencyChanged) {
    var vi = findById(s.workspaces, event.WorkspaceUrgencyChanged.id);
    if (vi >= 0) s.workspaces[vi] = Object.assign({}, s.workspaces[vi], { is_urgent: !!event.WorkspaceUrgencyChanged.urgent });
    return s;
  }
  if (event.WorkspaceActivated) {
    var aid = event.WorkspaceActivated.id;
    var focused = !!event.WorkspaceActivated.focused;
    var target = null;
    for (var a = 0; a < s.workspaces.length; a++) {
      if (s.workspaces[a].id === aid) { target = s.workspaces[a]; break; }
    }
    if (!target) return s;
    for (var b = 0; b < s.workspaces.length; b++) {
      var ws = s.workspaces[b];
      if (ws.output !== target.output) continue;
      s.workspaces[b] = Object.assign({}, ws, {
        is_active: ws.id === aid,
        is_focused: focused ? ws.id === aid : (ws.id === aid ? false : ws.is_focused)
      });
    }
    return s;
  }
  if (event.WorkspaceActiveWindowChanged) {
    var wsi = findById(s.workspaces, event.WorkspaceActiveWindowChanged.workspace_id);
    if (wsi >= 0) {
      s.workspaces[wsi] = Object.assign({}, s.workspaces[wsi], {
        active_window_id: event.WorkspaceActiveWindowChanged.active_window_id
      });
    }
    return s;
  }
  return s;
}

// Workspaces on the bar's output, in niri index order.
function workspacesForOutput(state, output) {
  var list = (state && state.workspaces) || [];
  var out = [];
  for (var i = 0; i < list.length; i++) {
    if (!output || list[i].output === output) out.push(list[i]);
  }
  return sortWorkspaces(out);
}

// Windows on the workspace shown on an output, left to right, floating ones last.
function windowsForOutput(state, output) {
  var shown = workspacesForOutput(state, output).filter(function (w) { return w.is_active; })[0];
  if (!shown) return [];
  var place = function (w) {
    var at = w.layout && w.layout.pos_in_scrolling_layout;
    return at ? at[0] * 1000 + at[1] : 1e9 + w.id;
  };
  return state.windows.filter(function (w) { return w.workspace_id === shown.id; })
    .sort(function (a, b) { return place(a) - place(b); });
}

// Focused window resolved from the event stream.
function focusedWindow(state) {
  if (!state) return null;
  var list = state.windows || [];
  if (state.focusedWindowId !== null && state.focusedWindowId !== undefined) {
    var idx = findById(list, state.focusedWindowId);
    if (idx >= 0) return list[idx];
  }
  for (var i = 0; i < list.length; i++) {
    if (list[i].is_focused) return list[i];
  }
  return null;
}

function parseNiriLine(line) {
  var s = String(line || "").trim();
  if (s.length === 0) return null;
  try {
    return JSON.parse(s);
  } catch (e) {
    return null;
  }
}
