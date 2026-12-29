#!/usr/bin/env bash
# Makes the pictures of report.md from those of shots.sh and mockups.sh.
#   docs/explorations/picker-modes/figures.sh <folder they wrote to>
set -euo pipefail
raw="$(realpath "$1")"
cd "$(dirname "${BASH_SOURCE[0]}")/images"
font="$(fc-match -f '%{file}' 'JetBrainsMono Nerd Font')"
mkdir -p "$raw/parts"
# cap <picture> <height> <text> <result>
cap() {
  magick "$1" -crop "x$2+0+0" +repage -bordercolor '#343332' -border 1 "$raw/parts/one.png"
  magick -background '#E6E4D9' -fill '#100F0F' -font "$font" -pointsize 19 -size "$(identify -format %w "$raw/parts/one.png")x36" -gravity west caption:"  $3" "$raw/parts/one.png" -append "$4"
}
four() { montage "$raw/parts/$1"[0-3].png -tile 2x2 -geometry +8+8 -background white -colors 128 "$2"; }
cap "$raw/step-0.png" 400 "1.  Super+D" "$raw/parts/s0.png"
cap "$raw/step-1.png" 400 "2.  .        the list of modes" "$raw/parts/s1.png"
cap "$raw/step-2.png" 400 "3.  .a       AI sessions" "$raw/parts/s2.png"
cap "$raw/step-3.png" 400 "4.  .a fix   search in them" "$raw/parts/s3.png"
four s typing-inline.png
cap "$raw/chips-0.png" 330 "1.  Super+D  all modes are listed" "$raw/parts/c0.png"
cap "$raw/chips-1.png" 330 "2.  .a" "$raw/parts/c1.png"
cap "$raw/chips-2.png" 330 "3.  space    the prefix becomes a label" "$raw/parts/c2.png"
cap "$raw/chips-3.png" 330 "4.  fix      Backspace 4x leaves again" "$raw/parts/c3.png"
four c typing-chips.png
cap "$raw/before-apps.png" 240 "Today: Super+D" "$raw/parts/b0.png"
cap "$raw/step-0.png" 240 "With modes (inline): Super+D, the same" "$raw/parts/b1.png"
cap "$raw/before-dot-a.png" 240 "Today: .a is only text" "$raw/parts/b2.png"
cap "$raw/step-2.png" 240 "With modes (inline): .a" "$raw/parts/b3.png"
four b before-after.png
for picture in "$raw"/inline-*.png; do name="$(basename "$picture")"; magick "$picture" -colors 128 "mode-${name#inline-}"; done
for picture in "$raw"/mock-*.png; do
  height=330; [[ "$picture" != */mock-actions.png ]] || height=355
  cap "$picture" "$height" "MOCKUP, NOT BUILT" "$raw/parts/mock.png"; magick "$raw/parts/mock.png" -colors 128 "$(basename "$picture")"
done
