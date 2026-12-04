import QtQuick
import qs.Commons

// One cell of the telemetry strip: a small spaced caption over a figure.
Column {
  id: root

  property string caption: ""
  property string value: "—"
  property string detail: ""
  property color foreground: Color.foreground
  property string fontFamily: Style.font.family

  spacing: Style.space(1)

  Text {
    width: parent.width
    textFormat: Text.PlainText
    text: root.caption.toUpperCase()
    color: root.foreground
    opacity: 0.5
    font.family: root.fontFamily
    font.pixelSize: Style.font.caption
    font.letterSpacing: 1.1
    font.bold: true
    elide: Text.ElideRight
  }

  Row {
    spacing: Style.space(4)

    Text {
      textFormat: Text.PlainText
      text: root.value
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.heading
      font.bold: true
    }

    Text {
      anchors.baseline: parent.children[0].baseline
      visible: root.detail !== ""
      textFormat: Text.PlainText
      text: root.detail
      color: root.foreground
      opacity: 0.5
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
    }
  }
}
