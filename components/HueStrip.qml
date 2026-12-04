import QtQuick
import qs.Commons
import "../Model.js" as Model

// Keyboard colour picker. The strip stays multicoloured on purpose: it
// previews the light the keys will actually emit, not a UI theme colour.
Item {
  id: root

  property string color: "ff2244"     // committed hex, no '#'
  property real hue: Model.hexToHue(color)
  property bool hasCursor: false
  property bool enabled: true
  property color foreground: Color.foreground
  property bool dragging: false
  // True while the strip shows a hue that has not been sent yet.
  readonly property bool editing: dragging || commitTimer.running

  signal committed(string hex)

  onColorChanged: if (!dragging && !commitTimer.running) hue = Model.hexToHue(color)

  implicitWidth: Style.space(300)
  implicitHeight: Style.space(26)
  opacity: enabled ? 1 : 0.45

  function commitSoon() { commitTimer.restart() }

  function navLeft() { if (!enabled) return false; hue = (hue + 1 - 1 / 36) % 1; commitSoon(); return true }
  function navRight() { if (!enabled) return false; hue = (hue + 1 / 36) % 1; commitSoon(); return true }
  function activate() { if (enabled) root.committed(Model.hueToHex(hue)) }

  Timer {
    id: commitTimer
    interval: 350
    onTriggered: root.committed(Model.hueToHex(root.hue))
  }

  Rectangle {
    id: track
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    height: Style.space(10)
    radius: Style.cornerRadius > 0 ? height / 2 : 0
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0 / 6; color: "#ff0000" }
      GradientStop { position: 1 / 6; color: "#ffff00" }
      GradientStop { position: 2 / 6; color: "#00ff00" }
      GradientStop { position: 3 / 6; color: "#00ffff" }
      GradientStop { position: 4 / 6; color: "#0000ff" }
      GradientStop { position: 5 / 6; color: "#ff00ff" }
      GradientStop { position: 6 / 6; color: "#ff0000" }
    }
  }

  Rectangle {
    anchors.fill: track
    anchors.margins: -Style.space(4)
    visible: root.hasCursor
    color: "transparent"
    radius: Style.cornerRadius > 0 ? height / 2 : 0
    border.width: Math.max(1, Style.hoverBorderWidth)
    border.color: Style.hoverBorderFor(root.foreground, Color.accent)
  }

  Rectangle {
    id: knob
    width: Style.space(18)
    height: width
    radius: Style.cornerRadius > 0 ? width / 2 : Style.space(2)
    anchors.verticalCenter: track.verticalCenter
    x: root.hue * (root.width - width)
    color: "#" + Model.hueToHex(root.hue)
    border.width: Math.max(2, Style.space(2))
    border.color: root.foreground
  }

  MouseArea {
    anchors.fill: parent
    enabled: root.enabled
    cursorShape: Qt.PointingHandCursor
    function hueAt(x) { return Math.max(0, Math.min(0.999, (x - knob.width / 2) / Math.max(1, root.width - knob.width))) }
    onPressed: function(mouse) { root.dragging = true; root.hue = hueAt(mouse.x) }
    onPositionChanged: function(mouse) { if (pressed) root.hue = hueAt(mouse.x) }
    onReleased: { root.dragging = false; root.committed(Model.hueToHex(root.hue)) }
    onWheel: function(wheel) { wheel.angleDelta.y > 0 ? root.navRight() : root.navLeft() }
  }
}
