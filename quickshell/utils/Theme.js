.pragma library

// A theme is a small JSON file with only what differs from components/Tokens.qml.
// Colours are "#rrggbb"; those that stand for a meaning may also name another one:
//   { "about": "…", "accent": "purple", "radius": 10, "fontSize": 16 }
var HUES = ["bg", "bg2", "ui", "ui2", "ui3", "tx", "tx2", "tx3", "red", "orange", "yellow", "green", "cyan", "blue", "purple", "magenta"];
var MEANINGS = ["body", "accent", "attention", "recording", "success"];
// Least and most. Outside of these something no longer fits or cannot be clicked.
var NUMBERS = {
  fontSize: [11, 22], fontSizeName: [12, 28], fontSizeSmall: [10, 20], radius: [0, 16], radiusSmall: [0, 13], border: [0, 4], mark: [1, 6],
  margin: [8, 40], gap: [4, 16], gapSmall: [2, 12], gapTiny: [1, 8], rowHeight: [24, 56], barHeight: [24, 56], trackHeight: [2, 12],
  centerWidth: [480, 1200], sidebarWidth: [300, 700], backdrop: [0, 0.9], motion: [0, 400]
};
var TEXTS = ["fontFamily", "picture"];
var CHOICES = { texture: ["plain", "dots"] };

function wrong(key, value) {
  if (HUES.indexOf(key) >= 0 || MEANINGS.indexOf(key) >= 0) {
    if (/^#[0-9a-f]{6}$/i.test(value) || MEANINGS.indexOf(key) >= 0 && HUES.indexOf(value) >= 0) return "";
    return "is not a colour like #4385BE" + (MEANINGS.indexOf(key) >= 0 ? " or a name like blue" : "");
  }
  if (NUMBERS[key]) {
    var least = NUMBERS[key][0], most = NUMBERS[key][1];
    return typeof value === "number" && value >= least && value <= most ? "" : "is not a number from " + least + " to " + most;
  }
  if (CHOICES[key]) return CHOICES[key].indexOf(value) >= 0 ? "" : "is not one of " + CHOICES[key].join(", ");
  if (key === "pictureArea") {
    var parts = Array.isArray(value) && value.length === 4 && value.every(function (part) { return typeof part === "number" && part >= 0 && part <= 1; });
    return parts && value[2] > 0 && value[3] > 0 ? "" : "is not [left, top, width, height] in parts of 1";
  }
  if (TEXTS.indexOf(key) >= 0) return typeof value === "string" && value.trim() ? "" : "is not a name";
  return "is not something a theme can set";
}

// What can be used of it, and what is wrong with the rest: one mistake must not cost
// the whole theme, and never the shell.
function parse(text) {
  var values = {}, problems = [], given;
  if (!String(text).trim()) return { values: values, problems: ["the file is missing or empty"] };
  try {
    given = JSON.parse(text);
  } catch (error) {
    return { values: values, problems: ["not JSON: " + error.message] };
  }
  if (!given || typeof given !== "object" || Array.isArray(given)) return { values: values, problems: ["not a list of names and values"] };
  Object.keys(given).forEach(function (key) {
    if (key === "about") return;
    var why = wrong(key, given[key]);
    if (why) problems.push(key + " " + why);
    else values[key] = given[key];
  });
  return { values: values, problems: problems };
}

function light(hex) {
  var part = [1, 3, 5].map(function (i) {
    var c = parseInt(hex.slice(i, i + 2), 16) / 255;
    return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
  });
  return 0.2126 * part[0] + 0.7152 * part[1] + 0.0722 * part[2];
}

function contrast(one, other) {
  var a = light(one), b = light(other);
  return (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05);
}

// Pairs that are on screen together: text needs 4.5, lines and icons 3.
var PAIRS = [["tx", "bg", 4.5], ["tx", "ui", 4.5], ["tx", "ui2", 4.5], ["body", "bg", 4.5], ["body", "ui", 4.5], ["tx2", "bg", 4.5], ["bg", "attention", 4.5], ["attention", "bg", 4.5], ["attention", "ui", 4.5],
  ["success", "bg", 4.5], ["success", "ui", 4.5], ["accent", "bg", 3], ["recording", "bg", 3], ["red", "bg", 3]];

// colours: "#rrggbb" by name, all of them as they are used.
function hardToRead(colours) {
  return PAIRS.filter(function (pair) { return contrast(colours[pair[0]], colours[pair[1]]) < pair[2]; }).map(function (pair) {
    return pair[0] + " on " + pair[1] + " is hard to read: contrast " + contrast(colours[pair[0]], colours[pair[1]]).toFixed(1) + ", needs " + pair[2];
  });
}
