import QtQuick
import QtTest
import "../../quickshell/common"

TestCase {
  name: "Format"
  Format { id: fmt }

  function test_pad2() {
    compare(fmt.pad2(3), "03");
    compare(fmt.pad2(12), "12");
  }
}
