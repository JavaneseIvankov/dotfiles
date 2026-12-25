.pragma library

// When to say that the battery runs out, in percent. The colour in the bar is not seen while
// something is in fullscreen.
var LEVELS = [15, 5];

// The level to warn about now, or 0. `told` is the last one that was, 100 after charging:
// each is said once, however the number goes up and down.
function warning(percent, told) {
  return LEVELS.filter(function (level) { return percent > 0 && percent <= level && level < told; }).pop() || 0;
}
