.pragma library

// Pure formatting and parsing for the bar and the System tab.
// No Qt/Quickshell imports: importable from qmltestrunner offscreen.

function pad2(n) {
  var v = Math.round(Number(n) || 0);
  return v < 10 ? "0" + v : "" + v;
}

// Seconds as "3h 10m" or "12m".
function duration(seconds) {
  var minutes = Math.round(seconds / 60);
  return minutes >= 60 ? Math.floor(minutes / 60) + "h " + pad2(minutes % 60) + "m" : minutes + "m";
}

// Seconds as "0:07".
function clock(seconds) {
  return Math.floor(seconds / 60) + ":" + pad2(seconds % 60);
}

var MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
var WEEKDAYS = ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"];

// A month for the calendar, Monday first: { name, year, days }, with 0 for the empty
// places before the 1st. `month` may be below 0 or above 11.
function month(year, month) {
  var first = new Date(year, month, 1);
  var days = [];
  for (var i = (first.getDay() + 6) % 7; i > 0; i--) days.push(0);
  for (var d = 1; d <= new Date(year, month + 1, 0).getDate(); d++) days.push(d);
  return { name: MONTHS[first.getMonth()], year: String(first.getFullYear()), days: days };
}

// A file as an address. "#" and "?" in a name would otherwise end it.
function fileUrl(path) {
  return "file://" + String(path).split("/").map(encodeURIComponent).join("/");
}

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

// ---------------------------------------------------------------- cpu

// /proc/stat line 0: "cpu  user nice system idle iowait irq softirq steal guest guest_nice"
function parseProcStat(text) {
  if (!text) return null;
  var line = String(text).split("\n")[0].trim().split(/\s+/);
  if (line.length < 5 || line[0] !== "cpu") return null;
  var nums = line.slice(1).map(Number);
  for (var i = 0; i < nums.length; i++) {
    if (!isFinite(nums[i])) return null;
  }
  var idle = nums[3] + (nums[4] || 0);
  var total = 0;
  for (var j = 0; j < nums.length; j++) total += nums[j];
  return { total: total, idle: idle };
}

function cpuUsage(prev, cur) {
  if (!prev || !cur) return 0;
  var dt = cur.total - prev.total;
  var di = cur.idle - prev.idle;
  if (dt <= 0) return 0;
  var pct = Math.round((1 - di / dt) * 100);
  return Math.max(0, Math.min(100, pct));
}

// ------------------------------------------------------------- memory

function parseMeminfo(text) {
  if (!text) return null;
  var out = {};
  var lines = String(text).split("\n");
  for (var i = 0; i < lines.length; i++) {
    var m = /^(\w+):\s+(\d+)/.exec(lines[i]);
    if (m) out[m[1]] = Number(m[2]);
  }
  if (out.MemTotal === undefined) return null;
  var avail = out.MemAvailable !== undefined
    ? out.MemAvailable
    : (out.MemFree || 0) + (out.Buffers || 0) + (out.Cached || 0);
  return { total: out.MemTotal, available: avail };
}

// waybar memory "{}%" = used percentage (total - available) / total
function memoryPercent(info) {
  if (!info || !info.total) return 0;
  return Math.round((info.total - info.available) / info.total * 100);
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

