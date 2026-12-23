import QtQuick
import qs.components

// Draws dots from utils/Dots.js. Painted once for each change, not for each frame.
Canvas {
  id: root

  property var dots: []
  property color tone: Tokens.body
  property color off: Tokens.tx3

  onDotsChanged: requestPaint()
  onToneChanged: requestPaint()
  onOffChanged: requestPaint()
  onPaint: {
    const ctx = getContext("2d");
    ctx.reset();
    [true, false].forEach((on) => {
      ctx.fillStyle = on ? root.tone : root.off;
      ctx.beginPath();
      dots.forEach((dot) => {
        if (dot.on !== on) return;
        ctx.moveTo(dot.x + dot.r, dot.y);
        ctx.arc(dot.x, dot.y, dot.r, 0, Math.PI * 2);
      });
      ctx.fill();
    });
  }
}
