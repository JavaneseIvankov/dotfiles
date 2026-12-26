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

  function test_held() {
    const why = [], text = (held) => JSON.stringify({ held: held, finish: "ctrl+d" });
    compare(["", "{", "{}", "null", text("super"), text("typing"), text("yes")].map(ShellConfig.parseHeld), ["typing", "typing", "typing", "typing", "super", "typing", "typing"]);
    compare(ShellConfig.parseKeys(text("super"), (reason) => why.push(reason)).finish, "ctrl+d");
    compare(why.length, 0, "it is no action");
    ShellConfig.parseKeys(text("yes"), (reason) => why.push(reason));
    compare(why, ["held is typing or super"]);
  }

  function test_keys() {
    var why = [], read = (given) => ShellConfig.parseKeys(typeof given === "string" ? given : JSON.stringify(given), (reason) => why.push(reason));
    compare(read(""), ShellConfig.KEYS, "without the file");
    compare(read({ finish: "Shift + Alt + D", copy: "ctrl+/", undo: "shift+super+u" }), Object.assign({}, ShellConfig.KEYS, { finish: "alt+shift+d", copy: "ctrl+/", undo: "super+shift+u" }));
    compare(why, []);
    for (var wrong of ["{", "[]", { finsh: "alt+q" }, { finish: "d" }, { finish: "shift+d" }, { finish: "alt+enter" }, { finish: 1 }, { finish: "super+e" }]) {
      why = [];
      compare(read(wrong), ShellConfig.KEYS, JSON.stringify(wrong));
      compare(why.length, 1, JSON.stringify(wrong));
    }
    compare(read({ finish: "d", copy: "alt+q" }).copy, "alt+q", "the others still count");
    compare(read({ finish: "super+e", edit: "super+f" }).finish, "super+e", "two can change places");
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
