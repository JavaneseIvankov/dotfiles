import QtQuick
import QtQuick.Window
import qs.components
import qs.utils as Utils

// A picture in dots, for a place that would be empty. Painting the thousands of them takes
// longer than the sidebar needs to slide in. So that is done once, when nothing moves any
// more, and from then on the finished image is shown.
Item {
  id: root

  property url source: ""
  property rect area: Qt.rect(0, 0, 1, 1) // the part of it to show
  property real pitch: Tokens.dotPitch / 2
  readonly property color tone: Tokens.tx2
  readonly property string wanted: `${source} ${area} ${width} ${height} ${pitch} ${tone} ${Screen.devicePixelRatio}`
  property var finished: null // what grabToImage gave: the image lives as long as this does

  readonly property var asker: ({ item: root })
  Component.onDestruction: asker.item = null

  onWantedChanged: find()
  Component.onCompleted: find()

  function find() {
    painter.active = false;
    finished = Utils.Dots.kept(wanted);
    if (finished || source.toString() === "" || width <= 0 || height <= 0) later.stop();
    else later.restart();
  }

  function show(name, picture) {
    if (name !== wanted) return;
    finished = picture;
    painter.active = false;
  }

  Image {
    anchors.fill: parent
    source: root.finished?.url ?? ""
  }

  Timer {
    id: later
    interval: Tokens.motionNormal * 3
    onTriggered: painter.active = true
  }

  Loader {
    id: painter
    anchors.fill: parent
    active: false

    sourceComponent: Dots {
      id: canvas
      property bool read: false

      tone: root.tone
      onAvailableChanged: load()
      Component.onCompleted: load()
      onImageLoaded: requestPaint()

      function load() {
        if (!available) return;
        if (isImageLoaded(root.source)) requestPaint();
        else loadImage(root.source);
      }

      onPaint: {
        if (read || !isImageLoaded(root.source)) return;
        read = true;
        const whole = getContext("2d").createImageData(root.source.toString()); // it takes only text
        if (!whole) return;
        const found = Utils.Dots.picture(width, height, root.pitch, light(whole));
        unloadImage(root.source);
        Qt.callLater(show, found); // asking for another painting while painting is lost
      }

      onPainted: {
        if (dots.length) grabToImage(Utils.Dots.finisher(root.wanted, root.asker));
      }

      function show(found) {
        dots = found;
      }

      // How light the picture is at a place, 0 to 1.
      function light(whole) {
        const area = root.area, w = whole.width, h = whole.height, data = whole.data;
        // All of the part is shown, against the lower right corner.
        const right = (area.x + area.width) * w, bottom = (area.y + area.height) * h;
        const scale = Math.max(area.width * w / width, area.height * h / height);
        const reach = Math.max(1, Math.round(root.pitch * scale / 3));
        return (x, y) => {
          const px = Math.floor(right - (1 - x) * width * scale), py = Math.floor(bottom - (1 - y) * height * scale);
          if (px < area.x * w || py < area.y * h || px >= w || py >= h) return 0;
          let sum = 0; // around it, as far as the dot reaches
          for (let i = 0; i < 9; i++) {
            const at = (Math.min(h - 1, py + Math.floor(i / 3) * reach) * w + Math.min(w - 1, px + i % 3 * reach)) * 4;
            sum += data[at] * 0.3 + data[at + 1] * 0.59 + data[at + 2] * 0.11;
          }
          return Math.max(0, sum / 9 / 255 - 0.1) * 1.9 * Math.min(1, y * 12); // black stays empty, and no hard edge at the top
        };
      }
    }
  }
}
