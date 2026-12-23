import QtQuick
import QtTest
import "../../quickshell/utils/Format.js" as F

TestCase {
  name: "Format"
  function test_pad2() {
    compare(F.pad2(3), "03");
    compare(F.pad2(12), "12");
  }

  function test_duration_and_clock() {
    compare([F.duration(59 * 60), F.duration(3 * 3600 + 5 * 60), F.duration(20)], ["59m", "3h 05m", "0m"]);
    compare([F.clock(7), F.clock(65)], ["0:07", "1:05"]);
  }

  function test_month() {
    // December 2026 starts on a Tuesday.
    compare(F.month(2026, 11), { name: "December", year: "2026", days: [0].concat(Array.from({ length: 31 }, (_, i) => i + 1)) });
    compare([F.month(2026, 12).name, F.month(2026, 12).year], ["January", "2027"]);
    compare([F.month(2026, -1).name, F.month(2026, -1).year], ["December", "2025"]);
    compare(F.month(2028, 1).days.slice(-1), [29]);
  }

  function test_fileUrl() {
    compare(F.fileUrl("/a b/C# 50%?.png"), "file:///a%20b/C%23%2050%25%3F.png");
  }

  function test_cpu_and_memory() {
    var before = F.parseProcStat("cpu  100 0 100 800 0 0 0\ncpu0 1 2 3");
    compare(F.cpuUsage(before, F.parseProcStat("cpu  150 0 100 850 0 0 0")), 50);
    compare(F.cpuUsage(before, before), 0);
    compare(F.parseProcStat("nonsense"), null);
    compare(F.memoryPercent(F.parseMeminfo("MemTotal: 1000 kB\nMemFree: 100 kB\nMemAvailable: 400 kB\n")), 60);
    compare(F.memoryPercent(F.parseMeminfo("")), 0);
  }
}
