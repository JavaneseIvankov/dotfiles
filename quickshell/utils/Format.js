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

// The clock of Quickshell strikes the minute a little early, about a tenth of a second. Then
// `now` is still in the one before. More than a second ahead is a clock that was set back.
function struck(minute, now) {
  return minute > now && minute - now < 1000 ? minute : now;
}
