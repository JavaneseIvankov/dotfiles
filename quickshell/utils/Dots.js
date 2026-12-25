.pragma library

// Where the dots of the "dots" texture go: lists of { x, y, r, on }. A dot that is on
// counts, one that is off only shows where there could be one.
var OFF = 0.3; // radius of those, as part of the others

function dot(x, y, r, on) {
  return { x: x, y: y, r: r, on: on };
}

// A level as a row of dots. The last one is as large as its part of the level.
function line(width, height, fraction, pitch) {
  var count = Math.max(1, Math.floor(width / pitch)), r = pitch * 0.4, out = [];
  for (var i = 0; i < count; i++) {
    var part = Math.max(0, Math.min(1, fraction * count - i));
    out.push(dot(r + i * (width - r * 2) / Math.max(1, count - 1), height / 2, part > 0 ? r * Math.max(OFF + 0.2, Math.sqrt(part)) : r * OFF, part > 0));
  }
  return out;
}

// A hundred dots, filled from the bottom: as many as there are percent.
function hundred(size, percent) {
  var pitch = size / 10, full = Math.round(Math.max(0, Math.min(100, percent))), out = [];
  for (var i = 0; i < 100; i++) {
    out.push(dot((i % 10 + 0.5) * pitch, size - (Math.floor(i / 10) + 0.5) * pitch, pitch * (i < full ? 0.4 : 0.4 * OFF), i < full));
  }
  return out;
}

// A screen turned by 45 degrees, as in print: calls each(x, y) for every place on it.
function screen(width, height, pitch, each) {
  var step = pitch / Math.SQRT2;
  for (var j = 0, y = 0; y <= height + step; j++, y = j * step) {
    for (var x = j % 2 ? step : 0; x <= width + step; x += step * 2) each(x, y);
  }
}

// Dense at the left and gone at the right.
function edge(width, height, pitch) {
  var out = [];
  screen(width, height, pitch, function (x, y) {
    var r = pitch * 0.62 * Math.pow(Math.max(0, 1 - x / width), 0.7);
    if (r > 0.4) out.push(dot(x, y, r, true));
  });
  return out;
}

// Evenly spread, for a strip of a shadow that begins `left` from the shadow's own edge.
function shade(left, width, height, pitch) {
  var step = pitch / Math.SQRT2, out = [];
  for (var j = 0; j * step < height + step; j++) {
    for (var i = j % 2 + 2 * Math.max(0, Math.floor((left / step - 1) / 2)); i * step < left + width + step; i += 2) {
      out.push(dot(i * step - left, j * step, pitch * 0.34, true));
    }
  }
  return out;
}

// After this much further down the dots are where they were.
function period(pitch) {
  return pitch * Math.SQRT2;
}

// A picture: `light(x, y)` says how light it is there, 0 to 1.
function picture(width, height, pitch, light) {
  var out = [];
  screen(width, height, pitch, function (x, y) {
    if (x > width || y > height) return;
    var r = pitch * 0.62 * Math.sqrt(Math.max(0, Math.min(1, light(x / width, y / height))));
    if (r > 0.45) out.push(dot(x, y, r, true));
  });
  return out;
}

// The last finished pictures, by what they were made from: painting one takes a moment.
var MOST_KEPT = 4;
var pictures = [];

function keep(name, picture) {
  pictures = [{ name: name, picture: picture }].concat(pictures.filter(function (one) { return one.name !== name; })).slice(0, MOST_KEPT);
  return picture;
}

// For grabToImage. Its answer can come when what asked for the picture is gone, and a
// function written there would then crash the shell; this one stays. `asker.item` is null
// from then on.
function finisher(name, asker) {
  return function (picture) {
    keep(name, picture);
    if (asker.item) asker.item.show(name, picture);
  };
}

function kept(name) {
  var found = pictures.filter(function (one) { return one.name === name; })[0];
  return found ? found.picture : null;
}
