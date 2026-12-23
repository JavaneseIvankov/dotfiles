import QtQuick
import QtTest
import qs.modules.calendar

TestCase {
  id: test
  name: "Calendar"
  width: 800
  height: 600
  visible: true
  when: windowShown

  CalendarView {
    id: view
    anchors.fill: parent
    today: new Date(2026, 11, 23)
  }

  SignalSpy { id: closed; target: view; signalName: "dismissed" }

  function title() {
    return findChild(view, "title").text + " " + findChild(view, "year").text;
  }

  function init() {
    view.offset = 0;
    closed.clear();
    view.forceActiveFocus();
  }

  function test_keyboard() {
    compare(title(), "December 2026");
    verify(findChild(view, "today"));
    keyClick(Qt.Key_Right);
    compare(title(), "January 2027");
    waitForRendering(view);
    verify(!findChild(view, "today"), "the 23rd of another month is not today");
    keyClick(Qt.Key_Home);
    keyClick(Qt.Key_Left);
    compare(title(), "November 2026");
    keyClick(Qt.Key_L);
    keyClick(Qt.Key_J);
    compare(title(), "January 2027");
    keyClick(Qt.Key_H);
    keyClick(Qt.Key_K);
    compare(title(), "November 2026");
    keyClick(Qt.Key_Escape);
    compare(closed.count, 1);
  }

  function test_mouse() {
    mouseClick(findChild(view, "next"));
    compare(title(), "January 2027");
    mouseClick(findChild(view, "previous"));
    mouseWheel(findChild(view, "panel"), 100, 100, 0, 120);
    compare(title(), "November 2026");
    mouseClick(findChild(view, "back"));
    compare(title(), "December 2026");
    mouseClick(findChild(view, "close"));
    mouseClick(view, 5, 500);
    compare(closed.count, 2);
  }
}
