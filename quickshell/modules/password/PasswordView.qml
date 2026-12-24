import QtQuick
import qs.components

pragma ComponentBehavior: Bound

// What is asked for, and a place to type the password. `flow` is polkit's AuthFlow.
// Knows nothing about windows. A click beside it does nothing: that would refuse a
// program something by accident.
CenterPanel {
  id: root

  required property var flow

  readonly property bool waiting: flow?.isResponseRequired ?? false
  // Choosing whose password it is also counts as "failed" for polkit's side.
  property bool tried: false
  readonly property bool wrong: waiting && tried && (flow?.failed ?? false)
  // What polkit adds, like "The account is locked", is more precise than "wrong".
  readonly property string note: !flow ? "" : !waiting ? (tried ? "Checking…" : "") : flow.supplementaryMessage || (wrong ? "Wrong password, try again" : "")

  panelWidth: Tokens.passwordWidth

  function submit() {
    if (!waiting || input.text === "") return;
    const answer = input.text;
    input.clear();
    tried = true;
    flow.submit(answer);
  }

  function cancel() {
    input.clear();
    flow?.cancelAuthenticationRequest();
  }

  onFlowChanged: { input.clear(); tried = false; }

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
    text: root.flow?.message ?? ""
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
      color: root.wrong || root.flow?.supplementaryIsError ? Tokens.attention : Tokens.tx2
      text: root.note
    }

    KeyButton {
      id: confirm
      objectName: "confirm"
      anchors.right: parent.right
      anchors.rightMargin: Tokens.margin - Tokens.gapSmall
      anchors.verticalCenter: parent.verticalCenter
      enabled: root.waiting && input.text !== ""
      key: "enter"
      label: "confirm"
      onClicked: root.submit()
    }
  }
}
