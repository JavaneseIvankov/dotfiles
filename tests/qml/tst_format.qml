import QtQuick
import QtTest
import "../../quickshell/utils/Format.js" as F

TestCase {
  name: "Format"
  function test_pad2() {
    compare(F.pad2(3), "03");
    compare(F.pad2(12), "12");
  }
}
