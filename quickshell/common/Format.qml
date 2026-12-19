import QtQuick

QtObject {
  function pad2(n: int): string {
    return n < 10 ? "0" + n : "" + n;
  }
}
