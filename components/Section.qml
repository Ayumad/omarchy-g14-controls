import QtQuick
import qs.Commons

// A titled group with an optional value on the right of its heading.
Column {
  id: root

  property string title: ""
  property string trailing: ""
  property color foreground: Color.foreground
  property string fontFamily: Style.font.family
  default property alias content: body.data

  spacing: Style.space(8)

  Item {
    width: parent.width
    implicitHeight: heading.implicitHeight

    Text {
      id: heading
      anchors.left: parent.left
      textFormat: Text.PlainText
      text: root.title.toUpperCase()
      color: root.foreground
      opacity: 0.6
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      font.letterSpacing: 1.4
      font.bold: true
    }

    Text {
      anchors.right: parent.right
      anchors.baseline: heading.baseline
      visible: root.trailing !== ""
      textFormat: Text.PlainText
      text: root.trailing
      color: root.foreground
      opacity: 0.6
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      font.letterSpacing: 0.6
    }
  }

  Column {
    id: body
    width: parent.width
    spacing: Style.space(8)
  }
}
