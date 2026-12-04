import QtQuick
import qs.Commons
import qs.Ui

// A light settings line: title, optional detail, and a switch at the end.
// The whole row is the click target, like Omarchy's own Toggle, but without
// the boxed chrome so several can stack inside a compact panel.
Item {
  id: root

  property string label: ""
  property string detail: ""
  property bool checked: false
  property bool busy: false
  property bool hasCursor: false
  property bool enabled: true
  property color foreground: Color.foreground
  property string fontFamily: Style.font.family

  signal toggled()

  implicitWidth: Style.space(300)
  implicitHeight: Math.max(Style.spacing.controlHeight + Style.space(6), texts.implicitHeight + Style.space(10))
  opacity: enabled ? 1 : 0.45

  function activate() { if (root.enabled && !root.busy) root.toggled() }

  Rectangle {
    anchors.fill: parent
    anchors.leftMargin: -Style.space(6)
    anchors.rightMargin: -Style.space(6)
    radius: Style.cornerRadius > 0 ? Style.space(6) : 0
    color: (mouse.containsMouse || root.hasCursor) && root.enabled ? Style.hoverFillFor(root.foreground, Color.accent) : "transparent"
    border.width: root.hasCursor ? Math.max(1, Style.hoverBorderWidth) : 0
    border.color: Style.hoverBorderFor(root.foreground, Color.accent)
    Behavior on color { ColorAnimation { duration: Style.duration(100) } }
  }

  Column {
    id: texts
    anchors.left: parent.left
    anchors.right: toggle.left
    anchors.rightMargin: Style.space(12)
    anchors.verticalCenter: parent.verticalCenter
    spacing: Style.space(2)

    Text {
      width: parent.width
      textFormat: Text.PlainText
      text: root.label
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
      elide: Text.ElideRight
    }

    Text {
      width: parent.width
      visible: root.detail !== ""
      textFormat: Text.PlainText
      text: root.detail
      color: root.foreground
      opacity: 0.55
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      wrapMode: Text.WordWrap
    }
  }

  ToggleSwitch {
    id: toggle
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    checked: root.checked
    busy: root.busy
    interactive: false
    foreground: root.foreground
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: root.activate()
  }
}
