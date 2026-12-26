import QtQuick
import qs.components
import qs.modules

pragma ComponentBehavior: Bound

// What is asked for, and a place to type the password. `flow` is polkit's AuthFlow.
// Knows nothing about windows. A click beside it does nothing: that would refuse a
// program something by accident.
CenterPanel {
  id: root

  required property var flow

  readonly property bool waiting: flow?.isResponseRequired ?? false
  property bool tried: false
  // Not `flow.failed`: that stays true, and choosing whose password it is sets it too.
  property bool refused: false
  readonly property bool wrong: waiting && refused
  // Another request took the place of the one on screen, maybe in the middle of a word.
  // Nothing is taken for it before Enter or a click says that it was seen.
  property bool unseen: false
  property bool busy: false
  // What polkit said since the last answer. `supplementaryMessage` keeps old ones.
  property string said: ""
  // What polkit adds, like "The account is locked", is more precise than "wrong".
  readonly property string note: unseen ? "Another program asks now. Read it first" : !flow ? "" : said || (!waiting ? (tried ? "Checking…" : "") : wrong ? "Wrong password, try again" : "")

  panelWidth: Tokens.passwordWidth

  function submit() {
    if (unseen) { unseen = false; return; }
    if (!waiting || input.text === "") return;
    const answer = input.text;
    input.clear();
    tried = true;
    refused = false;
    said = "";
    flow.submit(answer);
  }

  function cancel() {
    input.clear();
    flow?.cancelAuthenticationRequest();
  }

  onFlowChanged: {
    unseen = busy && flow !== null;
    busy = flow !== null;
    input.clear();
    tried = refused = false;
    said = flow?.supplementaryMessage ?? "";
  }

  Connections {
    target: root.flow
    // What was typed for a hidden answer must not show up in a visible one.
    function onResponseVisibleChanged() { input.clear(); }
    function onAuthenticationFailed() { root.refused = root.tried; }
    function onSupplementaryMessageChanged() { root.said = root.flow.supplementaryMessage; }
  }

  // Nothing may open over it, so that is all.
  PanelKeys {
    id: superKeys
    onClosed: root.cancel()
  }

  Item {
    width: parent.width
    height: Tokens.headHeight

    ShellText {
      objectName: "title"
      x: Tokens.margin
      width: close.x - x - Tokens.gap
      height: parent.height
      verticalAlignment: Text.AlignVCenter
      title: true
      text: "Password needed"
    }

    KeyButton {
      id: close
      objectName: "cancel"
      anchors.right: parent.right
      anchors.rightMargin: Tokens.margin - Tokens.gapSmall
      anchors.verticalCenter: parent.verticalCenter
      key: "esc"
      label: "cancel"
      onClicked: root.cancel()
    }
  }

  ShellText {
    objectName: "message"
    x: Tokens.margin
    width: parent.width - x * 2
    wrapMode: Text.Wrap
    maximumLineCount: 6
    // On one line: a made-up program name must not look like a line of ours.
    text: (root.flow?.message ?? "").replace(/\s+/g, " ")
  }

  ShellText {
    objectName: "action"
    x: Tokens.margin
    width: parent.width - x * 2
    topPadding: Tokens.gapTiny
    small: true
    text: root.flow?.actionId ?? ""
  }

  Item {
    width: parent.width
    height: Tokens.headHeight

    TextInput {
      id: input
      objectName: "input"
      x: Tokens.margin
      width: parent.width - x * 2
      height: parent.height
      verticalAlignment: Text.AlignVCenter
      clip: true
      focus: true
      readOnly: root.unseen
      echoMode: root.flow?.responseVisible ? TextInput.Normal : TextInput.Password
      passwordMaskDelay: 0
      inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
      color: Tokens.tx
      selectionColor: Tokens.ui3
      selectedTextColor: Tokens.tx
      font.family: Tokens.fontFamily
      font.pixelSize: Tokens.fontSizeName
      Accessible.role: Accessible.EditableText
      Accessible.name: hint.text
      Accessible.passwordEdit: true
      Keys.forwardTo: [superKeys]
      Keys.onReturnPressed: root.submit()
      Keys.onEnterPressed: root.submit()
      Keys.onEscapePressed: root.cancel()

      ShellText {
        id: hint
        objectName: "hint"
        anchors.fill: parent
        verticalAlignment: Text.AlignVCenter
        visible: input.text === ""
        color: Tokens.tx2
        text: {
          const who = root.flow?.selectedIdentity;
          const asked = (root.flow?.inputPrompt ?? "").replace(/:\s*$/, "") || "Password";
          return who ? `${asked} of ${who.displayName || who.string}` : asked;
        }
      }
    }

    Rectangle {
      anchors.bottom: parent.bottom
      anchors.bottomMargin: Tokens.gap
      x: Tokens.margin
      width: parent.width - x * 2
      height: Tokens.mark
      color: root.wrong ? Tokens.attention : Tokens.accent
    }
  }

  Item {
    width: parent.width
    height: Tokens.footHeight

    ShellText {
      objectName: "note"
      x: Tokens.margin
      width: confirm.x - x - Tokens.gap
      height: parent.height
      verticalAlignment: Text.AlignVCenter
      small: true
      color: root.wrong || root.said !== "" && root.flow?.supplementaryIsError ? Tokens.attention : Tokens.tx2
      text: root.note
    }

    KeyButton {
      id: confirm
      objectName: "confirm"
      anchors.right: parent.right
      anchors.rightMargin: Tokens.margin - Tokens.gapSmall
      anchors.verticalCenter: parent.verticalCenter
      enabled: root.unseen || root.waiting && input.text !== ""
      key: "enter"
      label: root.unseen ? "continue" : "confirm"
      onClicked: root.submit()
    }
  }
}
