import QtQuick
import qs.components
import qs.utils as Utils

// A picture in dots, for a place that would be empty. The file is read once; its dots are
// kept, so that opening the sidebar again does not wait for them.
Dots {
  id: root

  property url source: ""
  property rect area: Qt.rect(0, 0, 1, 1) // the part of it to show
  property real pitch: Tokens.dotPitch / 2
  property string drawn: ""
  readonly property string wanted: `${source} ${area} ${width} ${height} ${pitch}`

  tone: Tokens.tx2
  onWantedChanged: start()
  Component.onCompleted: start()
  onImageLoaded: requestPaint()

  function start() {
    if (source.toString() === "" || !available || drawn === wanted) return;
    const known = Utils.Dots.kept(wanted);
    if (known) {
      drawn = wanted;
      return Qt.callLater(root.show, known);
    }
    if (isImageLoaded(source)) requestPaint();
    else loadImage(source);
  }

  onAvailableChanged: start()
  onPaint: {
    if (drawn === wanted || !isImageLoaded(source)) return;
    drawn = wanted;
    const whole = getContext("2d").createImageData(source.toString()); // it takes only text
    if (!whole) return;
    const w = whole.width, h = whole.height, data = whole.data;
    // All of the part is shown, against the lower right corner.
    const right = (area.x + area.width) * w, bottom = (area.y + area.height) * h;
    const scale = Math.max(area.width * w / width, area.height * h / height);
    const reach = Math.max(1, Math.round(pitch * scale / 3));
    const light = (x, y) => {
      const px = Math.floor(right - (1 - x) * width * scale), py = Math.floor(bottom - (1 - y) * height * scale);
      if (px < area.x * w || py < area.y * h || px >= w || py >= h) return 0;
      let sum = 0; // around it, as far as the dot reaches
      for (let i = 0; i < 9; i++) {
        const at = (Math.min(h - 1, py + Math.floor(i / 3) * reach) * w + Math.min(w - 1, px + i % 3 * reach)) * 4;
        sum += data[at] * 0.3 + data[at + 1] * 0.59 + data[at + 2] * 0.11;
      }
      return Math.max(0, sum / 9 / 255 - 0.1) * 1.9 * Math.min(1, y * 12); // black stays empty, and no hard edge at the top
    };
    const found = Utils.Dots.keep(wanted, Utils.Dots.picture(width, height, pitch, light));
    unloadImage(source);
    Qt.callLater(root.show, found); // asking for another painting while painting is lost
  }

  function show(found) {
    dots = found;
  }
}
