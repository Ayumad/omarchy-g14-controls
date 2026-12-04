import QtQuick
import qs.Commons

// The Zephyrus G14's signature: a diagonal run of short light segments, like
// the Slash bar on the lid. Lit segments show a level; the rest stay faint.
// Colours come from the theme the caller passes in.
Item {
  id: root

  property int segments: 7
  property real level: 1.0           // 0..1, fraction of segments lit
  property color color: Color.foreground
  property color litColor: color
  property real dimOpacity: 0.22
  property real thickness: Math.max(2, Math.round(Math.min(width, height) * 0.13))
  property real gapRatio: 0.32       // share of each slot left empty
  property bool sweep: false         // light segments one after another
  property int sweepStep: 0

  readonly property real angle: Math.atan2(height, width)
  readonly property real diagonal: Math.sqrt(width * width + height * height)
  readonly property real slot: diagonal / Math.max(1, segments)
  readonly property int litCount: Math.round(Math.max(0, Math.min(1, level)) * segments)

  implicitWidth: 24
  implicitHeight: 24

  function restartSweep() {
    if (Style.duration(100) === 0) { sweepStep = segments; return }
    sweepStep = 0
    sweepTimer.restart()
  }

  Timer {
    id: sweepTimer
    interval: Style.duration(28)
    repeat: true
    running: false
    onTriggered: {
      root.sweepStep += 1
      if (root.sweepStep >= root.segments) stop()
    }
  }

  Repeater {
    model: root.segments

    Rectangle {
      required property int index
      readonly property real t: (index + 0.5) / root.segments
      readonly property bool lit: index < root.litCount
      readonly property bool shown: !root.sweep || index < root.sweepStep

      width: root.slot * (1 - root.gapRatio)
      height: root.thickness
      radius: Style.cornerRadius > 0 ? height / 2 : 0
      x: t * root.width - width / 2
      y: (1 - t) * root.height - height / 2
      rotation: -root.angle * 180 / Math.PI
      antialiasing: true
      color: lit ? root.litColor : root.color
      opacity: shown ? (lit ? 1 : root.dimOpacity) : 0

      Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
      Behavior on color { ColorAnimation { duration: Style.duration(160) } }
    }
  }
}
