import QtQuick
import qs.Commons
import qs.Ui

// Label, live value and a theme slider. The value is committed on release
// (or per keyboard step), never on every pixel of a drag.
Item {
  id: root

  property QtObject bar: null
  property string label: ""
  property string unit: ""
  property real value: 0
  property real minimum: 0
  property real maximum: 100
  property real step: 1
  property real defaultValue: NaN
  property bool hasCursor: false
  property bool enabled: true
  property color foreground: Color.foreground
  property string fontFamily: Style.font.family
  property var format: null           // optional function(value) -> string

  property real shownValue: value
  onValueChanged: if (!slider.dragging) shownValue = value

  signal committed(real value)

  implicitWidth: Style.space(300)
  implicitHeight: header.implicitHeight + Style.space(4) + slider.implicitHeight
  opacity: enabled ? 1 : 0.45

  function text(v) {
    if (typeof root.format === "function") return root.format(v)
    return Math.round(v) + root.unit
  }

  function nudge(direction) {
    if (!root.enabled) return false
    var next = Math.max(root.minimum, Math.min(root.maximum, root.value + direction * root.step))
    if (next === root.value) return true
    root.shownValue = next
    root.committed(next)
    return true
  }

  function navLeft() { return nudge(-1) }
  function navRight() { return nudge(1) }
  function activate() {}

  Item {
    id: header
    width: parent.width
    implicitHeight: labelText.implicitHeight

    Text {
      id: labelText
      anchors.left: parent.left
      textFormat: Text.PlainText
      text: root.label
      color: root.foreground
      opacity: 0.7
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      font.letterSpacing: 0.6
    }

    Text {
      anchors.right: parent.right
      anchors.baseline: labelText.baseline
      textFormat: Text.PlainText
      text: root.text(root.shownValue)
            + (isFinite(root.defaultValue) && Math.round(root.shownValue) !== Math.round(root.defaultValue) ? "  ·  " + root.text(root.defaultValue) : "")
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
      font.bold: true
    }
  }

  PanelSlider {
    id: slider
    anchors.top: header.bottom
    anchors.topMargin: Style.space(4)
    width: parent.width
    bar: root.bar
    enabled: root.enabled
    minimum: root.minimum
    maximum: root.maximum
    step: root.step
    integer: root.step >= 1
    value: root.value
    onMoved: function(v) { root.shownValue = v }
    onReleased: function(v) { root.shownValue = v; if (Math.round(v) !== Math.round(root.value)) root.committed(v) }

    Rectangle {
      // A cursor ring around the track keeps keyboard focus legible.
      anchors.fill: parent
      anchors.margins: -Style.space(3)
      visible: root.hasCursor
      color: "transparent"
      radius: Style.cornerRadius > 0 ? height / 2 : 0
      border.width: Math.max(1, Style.hoverBorderWidth)
      border.color: Style.hoverBorderFor(root.foreground, Color.accent)
    }
  }
}
