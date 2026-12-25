import QtQuick
import QtTest
import "../../quickshell/utils/ShellConfig.js" as ShellConfig

TestCase {
  name: "ShellConfig"

  function test_missing_or_malformed_leader_uses_empty_tree() {
    var missing = ShellConfig.parseLeader("");
    var malformed = ShellConfig.parseLeader("not-json");
    compare(missing.root.kind, "submenu");
    compare(missing.root.children.length, 0);
    compare(malformed.root.children.length, 0);
  }

  function test_saysWhy() {
    var why = [];
    ShellConfig.parseLeader("<<<<<<< HEAD", (reason) => why.push(reason));
    ShellConfig.parseRoles("[]", (reason) => why.push(reason));
    compare(why.length, 2);
    verify(/SyntaxError/.test(why[0]) && /not a table/.test(why[1]), why.join());
  }

  function test_keys() {
    var why = [], read = (given) => ShellConfig.parseKeys(typeof given === "string" ? given : JSON.stringify(given), (reason) => why.push(reason));
    compare(read(""), ShellConfig.KEYS, "without the file");
    compare(read({ done: "Shift + Alt + D", copy: "ctrl+/" }), Object.assign({}, ShellConfig.KEYS, { done: "alt+shift+d", copy: "ctrl+/" }));
    compare(why, []);
    for (var wrong of ["{", "[]", { dnoe: "alt+q" }, { done: "d" }, { done: "shift+d" }, { done: "alt+enter" }, { done: 1 }, { done: "alt+e" }]) {
      why = [];
      compare(read(wrong), ShellConfig.KEYS, JSON.stringify(wrong));
      compare(why.length, 1, JSON.stringify(wrong));
    }
    compare(read({ done: "d", copy: "alt+q" }).copy, "alt+q", "the others still count");
    compare(read({ done: "alt+e", change: "alt+d" }).done, "alt+e", "two can change places");
  }

  function test_wrong_shaped_leader_uses_empty_tree() {
    compare(ShellConfig.parseLeader("null").root.children.length, 0);
    compare(ShellConfig.parseLeader("[]").root.children.length, 0);
    compare(ShellConfig.parseLeader("{\"root\":{\"kind\":\"submenu\"}} ").root.children.length, 0);
    var brokenChild = { root: { kind: "submenu", children: [{ kind: "submenu", key: "e" }] } };
    compare(ShellConfig.parseLeader(JSON.stringify(brokenChild)).root.children.length, 0);
  }

  function test_missing_or_malformed_roles_uses_empty_tokens() {
    var missing = ShellConfig.parseRoles("");
    var malformed = ShellConfig.parseRoles("not-json");
    compare(missing.order.length, 0);
    compare(Object.keys(missing.tokens).length, 0);
    compare(malformed.order.length, 0);
    compare(Object.keys(malformed.tokens).length, 0);
  }

  function test_wrong_shaped_roles_uses_empty_tokens() {
    compare(ShellConfig.parseRoles("null").tokens, ({}));
    compare(ShellConfig.parseRoles("{\"order\":[],\"tokens\":[]}").order.length, 0);
    compare(ShellConfig.parseRoles("{\"order\":null,\"tokens\":null}").order.length, 0);
  }
}
