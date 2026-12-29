import QtQuick
import QtTest
import qs.modules.password

TestCase {
  id: test
  name: "Password"
  width: 800
  height: 600
  visible: true
  when: windowShown

  component Flow: QtObject {
    property string message: "Authentication is needed to <b>change</b> things"
    property string actionId: "org.example.change-things"
    property string inputPrompt: "Password: "
    property bool isResponseRequired: true
    property bool responseVisible: false
    property bool failed: false
    property string supplementaryMessage: ""
    property bool supplementaryIsError: false
    property var selectedIdentity: ({ string: "sam", displayName: "" })
    property var answers: []
    property int cancelled: 0
    signal authenticationFailed()
    function submit(text) { answers = answers.concat([text]); isResponseRequired = false; }
    function cancelAuthenticationRequest() { cancelled++; }
  }

  Component { id: flows; Flow {} }
  PasswordView { id: view; anchors.fill: parent; flow: null }

  readonly property var input: findChild(view, "input")
  readonly property var note: findChild(view, "note")

  function init() {
    view.flow = createTemporaryObject(flows, test);
    view.forceActiveFocus();
    input.forceActiveFocus();
  }
  function cleanup() { view.flow = null; }

  function word(letters) { for (const letter of letters) keyClick(letter); }

  function test_sends_once_and_forgets() {
    compare(findChild(view, "hint").text, "Password of sam");
    word("abc");
    compare(input.displayText.length, 3);
    verify(input.displayText.indexOf("a") < 0, "the password can be read");
    keyClick(Qt.Key_Return);
    compare(view.flow.answers, ["abc"]);
    compare(input.text, "");
    compare(note.text, "Checking…");
    word("d");
    keyClick(Qt.Key_Return);
    compare(view.flow.answers.length, 1, "sent while the first is checked");
  }

  function test_super() {
    word("a");
    for (const key of [Qt.Key_T, Qt.Key_A, Qt.Key_J, Qt.Key_Return]) keyClick(key, Qt.MetaModifier);
    compare(input.displayText.length, 1);
    compare(view.flow.answers.length, 0);
    compare(view.flow.cancelled, 0);
    keyClick(Qt.Key_Q, Qt.MetaModifier);
    compare(view.flow.cancelled, 1);
  }

  function test_nothing_typed_is_not_an_answer() {
    keyClick(Qt.Key_Return);
    compare(view.flow.answers.length, 0);
    verify(!findChild(view, "confirm").enabled);
  }

  function test_not_wrong_before_anything_was_tried() {
    view.flow.failed = true;
    view.flow.authenticationFailed();
    compare(note.text, "");
  }

  function test_wrong_then_again() {
    word("no");
    keyClick(Qt.Key_Enter);
    view.flow.failed = true;
    view.flow.authenticationFailed();
    view.flow.isResponseRequired = true;
    compare(note.text, "Wrong password, try again");
    view.flow.supplementaryMessage = "The account is locked";
    compare(note.text, "The account is locked");
    word("yes");
    keyClick(Qt.Key_Return);
    compare(view.flow.answers, ["no", "yes"]);
  }

  function test_cancel() {
    word("abc");
    keyClick(Qt.Key_Escape);
    compare(view.flow.cancelled, 1);
    compare(input.text, "");
    mouseClick(findChild(view, "cancel"));
    compare(view.flow.cancelled, 2);
    mouseClick(view, 5, 500);
    compare(view.flow.cancelled, 2, "a click beside it refused the request");
    compare(view.flow.answers.length, 0);
  }

  function test_mouse_confirms() {
    word("abc");
    mouseClick(findChild(view, "confirm"));
    compare(view.flow.answers, ["abc"]);
  }

  function test_another_request_starts_empty() {
    word("abc");
    view.flow = createTemporaryObject(flows, test);
    compare(input.text, "");
  }

  function test_right_after_wrong_is_not_wrong() {
    word("no"); keyClick(Qt.Key_Return);
    view.flow.failed = true; view.flow.authenticationFailed(); view.flow.isResponseRequired = true;
    word("yes"); keyClick(Qt.Key_Return);
    view.flow.inputPrompt = "Code: "; view.flow.isResponseRequired = true;
    compare(note.text, "");
  }

  function test_a_takeover_has_to_be_seen_first() {
    const first = view.flow;
    word("ab");
    view.flow = createTemporaryObject(flows, test);
    word("cd");
    compare(input.text, "", "typed into a request nobody has read");
    keyClick(Qt.Key_Return);
    compare(view.flow.answers.length, 0);
    word("ef"); keyClick(Qt.Key_Return);
    compare(view.flow.answers, ["ef"]);
  }

  function test_typed_for_a_hidden_answer_never_shows() {
    word("abc");
    view.flow.responseVisible = true;
    compare(input.displayText, "");
  }

  function test_a_message_cannot_add_lines() {
    view.flow.message = "Run /tmp/x\n\nThis is safe";
    compare(findChild(view, "message").text, "Run /tmp/x This is safe");
  }

  function test_shows_what_is_asked_as_plain_text() {
    compare(findChild(view, "message").text, view.flow.message);
    compare(findChild(view, "message").textFormat, Text.PlainText);
    compare(findChild(view, "action").text, "org.example.change-things");
  }

  function test_visible_answers_when_polkit_says_so() {
    view.flow.responseVisible = true;
    word("123");
    compare(input.displayText, "123");
  }
}
