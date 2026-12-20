.pragma library

// Pure formatting/parsing logic for the quickshell bar.
// No Qt/Quickshell imports: importable from qmltestrunner offscreen.

function pad2(n) {
  var v = Math.round(Number(n) || 0);
  return v < 10 ? "0" + v : "" + v;
}

// ---------------------------------------------------------------- clock

// waybar clock default format "{:%H:%M}"
function clockText(hours, minutes) {
  return pad2(hours) + ":" + pad2(minutes);
}

// waybar clock format-alt "{:%Y-%m-%d}"
function clockAltText(date) {
  if (!date) return "";
  return date.getFullYear() + "-" + pad2(date.getMonth() + 1) + "-" + pad2(date.getDate());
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

function workspaceUrgent(ws) { return !!(ws && ws.is_urgent); }
function workspaceActive(ws) { return !!(ws && ws.is_active); }

// ------------------------------------------------------------- window

// waybar niri/window default format "{title}"
function windowLabel(win) {
  if (!win) return "";
  if (win.title === null || win.title === undefined) return "";
  return String(win.title);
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

// waybar cpu format "{usage}% "
function cpuText(usage) {
  return Math.round(Number(usage) || 0) + "% ";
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

// waybar memory format "{}% "
function memoryText(pct) {
  return Math.round(Number(pct) || 0) + "% ";
}

// -------------------------------------------------------- temperature

// hwmon/temp1_input and thermal_zone*/temp are milli-degrees celsius.
function parseTempMilli(text) {
  if (text === null || text === undefined) return null;
  var s = String(text).trim();
  if (s.length === 0) return null;
  var v = Number(s);
  if (!isFinite(v)) return null;
  return Math.round(v / 1000);
}

// waybar picks one sensor; we take the hottest reading available.
function pickTemperature(readings) {
  var best = null;
  var list = readings || [];
  for (var i = 0; i < list.length; i++) {
    var c = parseTempMilli(list[i]);
    if (c !== null && (best === null || c > best)) best = c;
  }
  return best;
}

var TEMP_ICON = "\uF2C9";

// waybar temperature format "{temperatureC}\u00b0C {icon}"
function temperatureText(celsius) {
  if (celsius === null || celsius === undefined) return "--\u00b0C " + TEMP_ICON;
  return Math.round(Number(celsius)) + "\u00b0C " + TEMP_ICON;
}

// waybar critical-threshold: 80
function temperatureCritical(celsius, threshold) {
  var t = threshold === undefined ? 80 : threshold;
  if (celsius === null || celsius === undefined) return false;
  return Number(celsius) >= t;
}

// ----------------------------------------------------------- battery

var BATTERY_ICONS = ["\uF244", "\uF243", "\uF242", "\uF241", "\uF240"];

// waybar battery format-icons selection: index = floor(capacity / (100 / n)).
function batteryIcon(capacity, icons) {
  var list = (icons && icons.length) ? icons : BATTERY_ICONS;
  var n = list.length;
  var cap = Number(capacity);
  if (!isFinite(cap)) cap = 0;
  cap = Math.max(0, Math.min(100, cap));
  var idx = Math.floor(cap * n / 100);
  if (idx >= n) idx = n - 1;
  if (idx < 0) idx = 0;
  return list[idx];
}

// waybar battery states: warning 30, critical 15 (CSS only styles .warning).
function batteryState(capacity, status) {
  var s = String(status || "");
  if (s === "Charging") return "charging";
  if (s === "Full") return "full";
  if (s === "Not charging") return "plugged";
  var cap = Number(capacity);
  if (!isFinite(cap)) return "normal";
  if (cap < 30) return "warning";
  return "normal";
}

function batteryCritical(capacity) {
  var cap = Number(capacity);
  return isFinite(cap) && cap < 15;
}

// waybar battery format / format-charging / format-plugged / format-full
function batteryText(capacity, status, icons) {
  var cap = Math.round(Number(capacity) || 0);
  var st = batteryState(cap, status);
  if (st === "charging") return cap + "% 󰂄";
  if (st === "plugged") return cap + "% \uF1E6";
  return cap + "% " + batteryIcon(cap, icons);
}

// parse the two-line output of "cat capacity; echo; cat status"
function parseBattery(text) {
  var lines = String(text || "").split("\n");
  var capRaw = lines.length > 0 ? String(lines[0]).trim() : "";
  var cap = capRaw.length > 0 ? Number(capRaw) : NaN;
  var status = lines.length > 1 ? String(lines[1]).trim() : "";
  return {
    capacity: isFinite(cap) ? cap : null,
    status: status
  };
}

// -------------------------------------------------------- pulseaudio

var PULSE_ICONS = ["\uF026", "\uF027", "\uF028"];

function pulseIcon(volume, icons) {
  var list = (icons && icons.length) ? icons : PULSE_ICONS;
  var n = list.length;
  var v = Number(volume);
  if (!isFinite(v)) v = 0;
  v = Math.max(0, Math.min(100, v));
  var idx = Math.floor(v * n / 100);
  if (idx >= n) idx = n - 1;
  if (idx < 0) idx = 0;
  return list[idx];
}

// "wpctl get-volume @DEFAULT_AUDIO_SINK@" -> "Volume: 1.00" / "Volume: 0.40 [MUTED]"
function parseWpctlVolume(text) {
  var s = String(text || "");
  var m = /Volume:\s*([0-9.]+)/.exec(s);
  if (!m) return null;
  var vol = Number(m[1]);
  if (!isFinite(vol)) return null;
  return { volume: Math.round(vol * 100), muted: /\[MUTED\]/.test(s) };
}

// waybar pulseaudio: format "{volume}% {icon} {format_source}", format-muted "󰝟 {format_source}"
function pulseText(state) {
  var st = state || {};
  var vol = Math.round(Number(st.volume) || 0);
  var srcVol = Math.round(Number(st.sourceVolume) || 0);
  var src = st.sourceMuted ? "\uF131" : " " + srcVol + "% \uF130";
  if (st.muted) return "󰝟 " + src;
  return vol + "% " + pulseIcon(vol) + " " + src;
}

// ------------------------------------------------- power-profiles-daemon

function powerProfileKey(name) {
  var s = String(name || "").toLowerCase().replace(/[\s_-]/g, "");
  if (s === "powersaver") return "power-saver";
  if (s === "performance") return "performance";
  if (s === "balanced") return "balanced";
  return "default";
}

// waybar power-profiles-daemon format-icons
function powerProfileIcon(name) {
  var key = powerProfileKey(name);
  if (key === "power-saver") return "\uF06C";
  if (key === "balanced") return "\uF24E";
  return "\uF0E7";
}

// ------------------------------------------------------- idle inhibitor

// waybar idle_inhibitor format-icons activated / deactivated
function idleIcon(activated) {
  return activated ? "\uF06E" : "\uF070";
}

// ------------------------------------------------------------------ mpd

// Flattens an MPD protocol dump ("key: value" lines, "OK"/"ACK" separators).
function parseMpdLines(text) {
  var map = {};
  if (!text) return map;
  var lines = String(text).split("\n");
  for (var i = 0; i < lines.length; i++) {
    var l = lines[i].trim();
    if (l.length === 0) continue;
    if (l.indexOf("OK") === 0 || l.indexOf("ACK") === 0) continue;
    var sep = l.indexOf(":");
    if (sep < 0) continue;
    var k = l.slice(0, sep).trim().toLowerCase();
    var v = l.slice(sep + 1).trim();
    map[k] = v;
  }
  return map;
}

function mpdClock(seconds) {
  var s = Number(seconds);
  if (!isFinite(s) || s < 0) return "0:00";
  var total = Math.floor(s);
  var m = Math.floor(total / 60);
  var sec = total % 60;
  return m + ":" + pad2(sec);
}

function mpdState(map) {
  if (!map || map.state === undefined) return { connected: false };
  var elapsed = map.elapsed !== undefined ? map.elapsed : (map.time !== undefined ? String(map.time).split(":")[0] : "0");
  var duration = map.duration !== undefined ? map.duration : (map.time !== undefined ? String(map.time).split(":")[1] : "0");
  return {
    connected: true,
    playing: map.state === "play",
    paused: map.state === "pause",
    stopped: map.state === "stop",
    artist: map.artist || "",
    album: map.album || "",
    title: map.title || "",
    elapsed: elapsed,
    duration: duration,
    song: map.song !== undefined ? map.song : "",
    queue: map.playlistlength !== undefined ? map.playlistlength : "",
    volume: map.volume !== undefined ? map.volume : "",
    consume: map.consume === "1",
    random: map.random === "1",
    repeat: map.repeat === "1",
    single: map.single === "1"
  };
}

// waybar mpd format / format-stopped / format-disconnected.
// NOTE: waybar's random-off icon wraps the glyph in a red <span>. The bar uses
// plain Text (no rich text), so the glyph renders in the module's text colour.
function mpdText(st) {
  if (!st || !st.connected) return "Disconnected \uF001";
  var consume = st.consume ? "\uF0C4 " : "";
  var random = st.random ? "\uF074 " : "\uF074 ";
  var repeat = st.repeat ? "\uF01E " : "";
  var single = st.single ? "\uF01E1 " : "";
  var flags = consume + random + repeat + single;
  if (st.stopped) return flags + "Stopped \uF001";
  var stateIcon = st.paused ? "\uF04C" : "\uF04B";
  return stateIcon + " " + flags
    + st.artist + " - " + st.album + " - " + st.title
    + " (" + mpdClock(st.elapsed) + "/" + mpdClock(st.duration) + ")"
    + " \u2E28" + st.song + "|" + st.queue + "\u2E29"
    + " " + st.volume + "% \uF001";
}

// --------------------------------------------------------------- colours

function parseTempList(text) {
  return String(text || "").split("\n");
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
    if (w.is_focused) s.focusedWindowId = w.id;
    return s;
  }
  if (event.WindowClosed) {
    var ci = findById(s.windows, event.WindowClosed.id);
    if (ci >= 0) s.windows.splice(ci, 1);
    if (s.focusedWindowId === event.WindowClosed.id) s.focusedWindowId = null;
    return s;
  }
  if (event.WindowFocusChanged) {
    var id = event.WindowFocusChanged.id;
    s.focusedWindowId = (id === undefined) ? null : id;
    for (var k = 0; k < s.windows.length; k++) {
      var copy = s.windows[k];
      s.windows[k] = Object.assign({}, copy, { is_focused: copy.id === s.focusedWindowId });
    }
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

