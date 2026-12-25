.pragma library

// When to say that the battery runs out, in percent. The colour in the bar is not seen while
// something is in fullscreen.
var LEVELS = [15, 5];

// What was said before, 100 for nothing: it was charged when there is clearly more in it. The
// charger is not asked, because it may come and go while the laptop sleeps, or be loose.
function known(percent, told) {
  return percent > told + 5 ? 100 : told;
}

// The level to warn about now, or 0: each is said once, however the number goes up and down.
function warning(percent, told) {
  return LEVELS.filter(function (level) { return percent > 0 && percent <= level && level < told; }).pop() || 0;
}
