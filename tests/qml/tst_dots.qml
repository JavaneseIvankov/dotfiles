import QtQuick
import QtTest
import qs.components
import "../../quickshell/utils/Dots.js" as D

TestCase {
  id: test
  name: "Dots"
  width: 400
  height: 400
  visible: true
  when: windowShown

  function on(dots) {
    return dots.filter((dot) => dot.on).length;
  }

  function test_aHundredAreCounted() {
    compare([0, 1, 22, 65, 100, 140, -3].map((percent) => on(D.hundred(80, percent))), [0, 1, 22, 65, 100, 100, 0]);
    const some = D.hundred(100, 12);
    compare(some.length, 100);
    verify(some[0].on && some[0].y > some[99].y, "filled from the bottom");
    verify(some.every((dot) => dot.x - dot.r >= 0 && dot.x + dot.r <= 100 && dot.y - dot.r >= 0 && dot.y + dot.r <= 100));
  }

  function test_aLevel() {
    compare([0, 0.5, 1].map((level) => on(D.line(200, 20, level, 10))), [0, 10, 20]);
    const part = D.line(200, 20, 0.52, 10);
    compare(on(part), 11);
    verify(part[10].r < part[9].r, "the last one is only partly there");
    verify(part.every((dot) => dot.x - dot.r >= -0.01 && dot.x + dot.r <= 200.01));
    compare(D.line(200, 20, 7, 10).length, 20);
  }

  function test_edgeAndShadow() {
    const edge = D.edge(20, 60, 6);
    verify(edge.length > 10 && edge.every((dot) => dot.x <= 20), "it does not reach the marks");
    verify(edge.find((dot) => dot.x < 1).r > edge[edge.length - 1].r || edge[0].r > 2);
    // The same dots as the whole screen of them, seen through the strip.
    const all = [];
    D.screen(300, 100, 5, (x, y) => { if (x >= 287 && x <= 300 && y <= 100) all.push([x, y].map((at) => at.toFixed(2)).join()); });
    const strip = D.shade(287, 13, 100, 5);
    const placed = strip.map((dot) => [dot.x + 287, dot.y].map((at) => at.toFixed(2)).join());
    verify(all.length > 20);
    compare(all.filter((at) => !placed.includes(at)), []);
    verify(strip.every((dot) => dot.x > -8 && dot.x < 17 && dot.y < 104), "only what can be seen");
    const moved = strip.filter((dot) => dot.y > 50).map((dot) => (dot.y - D.period(5)).toFixed(2));
    verify(moved.every((y) => strip.some((dot) => dot.y.toFixed(2) === y)), "it repeats");
  }

  function test_pictureFollowsTheLight() {
    const half = D.picture(100, 100, 5, (x) => x > 0.5 ? 1 : 0);
    verify(half.length > 50 && half.every((dot) => dot.x > 49));
    compare(D.picture(100, 100, 5, () => 0), []);
    compare(D.kept("a"), null);
    D.keep("a", half);
    compare(D.kept("a").length, half.length);
    for (let i = 0; i < 5; i++) D.keep("b" + i, []);
    compare(D.kept("a"), null, "not forever");
  }

  Component {
    id: pictures
    DotPicture {
      y: 100
      width: 100
      height: 100
      source: Qt.resolvedUrl("../fixtures/white.png")
    }
  }

  // Painting takes longer than the sidebar needs to slide in.
  function test_aPictureIsPaintedOnce() {
    const first = createTemporaryObject(pictures, test);
    compare(first.finished, null, "not while it slides in");
    tryVerify(() => first.finished !== null, 3000);
    const again = createTemporaryObject(pictures, test, { x: 200 });
    compare(again.finished, first.finished, "there at once");
    tryVerify(() => grabImage(again).equals(grabImage(first)));
    const empty = createTemporaryObject(pictures, test, { x: 200, y: 250, source: "" });
    verify(!grabImage(empty).equals(grabImage(first)), "it is not empty");
    again.width = 90;
    compare(again.finished, null, "another size is another picture");
    tryVerify(() => again.finished !== null, 3000);
  }

  Mark {
    id: mark
    state: "working"
  }

  SystemRow {
    id: row
    y: 40
    width: 380
    row: ({ label: "Volume", glyph: "x", value: "45%", fraction: 0.45, bare: true, icon: "", enabled: true, action: true, more: "" })
  }

  function test_theTextureIsAChoice() {
    verify(!Tokens.dots);
    const still = grabImage(row);
    Tokens.theme = { texture: "dots" };
    waitForRendering(row);
    tryVerify(() => !grabImage(row).equals(still));
    compare(row.height, Tokens.controlHeight, "nothing changes its place");
    const before = grabImage(mark);
    tryVerify(() => !grabImage(mark).equals(before), 2000, "a session at work moves");
    compare(Wave.watchers, 1);
    mark.state = "done";
    compare(Wave.watchers, 0, "it stands still when nothing works");
    mark.state = "working";
    Tokens.theme = {};
    compare(Wave.watchers, 0);
    tryVerify(() => grabImage(row).equals(still), 1000, "and back");
  }
}
