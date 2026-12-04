import QtQuick
import QtQuick.Shapes
import qs.Commons
import "../Model.js" as Model

// Eight-point fan curve: temperature across, fan speed up. Drag a point, or
// with the keyboard press Enter to edit, Left/Right to pick a point and
// Up/Down to move it; Enter again to finish. Points never cross: moving one
// pushes its neighbours along.
Item {
  id: root

  property var points: []              // [{ temp, percent }] x8
  property real liveTemp: NaN          // current sensor reading, drawn as a guide
  property bool hasCursor: false
  property bool editing: false
  property int selected: 0
  property color foreground: Color.foreground
  property color accent: Color.accent
  property string fontFamily: Style.font.family
  readonly property bool capturesVertical: editing

  readonly property real minTemp: 20
  readonly property real maxTemp: 100
  readonly property real axisLeft: Style.space(26)
  readonly property real axisBottom: Style.space(16)
  readonly property real plotWidth: width - axisLeft - Style.space(6)
  readonly property real plotHeight: height - axisBottom - Style.space(6)

  signal edited(var points)

  implicitWidth: Style.space(300)
  implicitHeight: Style.space(150)

  onHasCursorChanged: if (!hasCursor) editing = false

  function xFor(temp) { return axisLeft + (temp - minTemp) / (maxTemp - minTemp) * plotWidth }
  function yFor(percent) { return Style.space(6) + (1 - percent / 100) * plotHeight }

  function move(index, temp, percent) {
    if (index < 0 || index >= points.length) return
    var next = points.map(function(p) { return { temp: p.temp, percent: p.percent } })
    next[index].temp = Math.round(temp)
    next[index].percent = Math.round(percent)
    points = Model.enforceMonotonic(next, index)
    root.edited(points)
  }

  function activate() { editing = !editing }
  function navLeft() { if (!editing) return false; selected = Math.max(0, selected - 1); return true }
  function navRight() { if (!editing) return false; selected = Math.min(points.length - 1, selected + 1); return true }
  function navUp() { if (points[selected]) move(selected, points[selected].temp, points[selected].percent + 2) }
  function navDown() { if (points[selected]) move(selected, points[selected].temp, points[selected].percent - 2) }

  // Grid
  Repeater {
    model: [0, 25, 50, 75, 100]
    Item {
      required property var modelData
      Rectangle {
        x: root.axisLeft; y: root.yFor(modelData)
        width: root.plotWidth; height: 1
        color: root.foreground; opacity: modelData === 0 ? 0.25 : 0.08
      }
      Text {
        x: 0; width: root.axisLeft - Style.space(5)
        y: root.yFor(modelData) - height / 2
        horizontalAlignment: Text.AlignRight
        textFormat: Text.PlainText
        text: modelData + "%"
        color: root.foreground; opacity: 0.45
        font.family: root.fontFamily; font.pixelSize: Style.font.caption - 1
      }
    }
  }

  Repeater {
    model: [20, 40, 60, 80, 100]
    Item {
      required property var modelData
      Rectangle {
        x: root.xFor(modelData); y: Style.space(6)
        width: 1; height: root.plotHeight
        color: root.foreground; opacity: 0.08
      }
      Text {
        x: root.xFor(modelData) - width / 2
        y: root.height - root.axisBottom + Style.space(3)
        textFormat: Text.PlainText
        text: modelData + "°"
        color: root.foreground; opacity: 0.45
        font.family: root.fontFamily; font.pixelSize: Style.font.caption - 1
      }
    }
  }

  // Live temperature guide
  Rectangle {
    visible: isFinite(root.liveTemp) && root.liveTemp >= root.minTemp && root.liveTemp <= root.maxTemp
    x: root.xFor(root.liveTemp); y: Style.space(6)
    width: Math.max(1, Style.space(1)); height: root.plotHeight
    color: root.accent; opacity: 0.55
  }

  // Area and line
  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    visible: root.points.length === 8

    ShapePath {
      strokeWidth: 0
      strokeColor: "transparent"
      fillColor: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.14)
      startX: root.xFor(root.minTemp); startY: root.yFor(0)
      PathLine { x: root.xFor(root.minTemp); y: root.points.length ? root.yFor(root.points[0].percent) : 0 }
      PathPolyline { path: root.points.map(function(p) { return Qt.point(root.xFor(p.temp), root.yFor(p.percent)) }) }
      PathLine { x: root.xFor(root.maxTemp); y: root.points.length ? root.yFor(root.points[7].percent) : 0 }
      PathLine { x: root.xFor(root.maxTemp); y: root.yFor(0) }
    }

    ShapePath {
      strokeWidth: Math.max(2, Style.space(2))
      strokeColor: root.accent
      fillColor: "transparent"
      joinStyle: ShapePath.RoundJoin
      capStyle: ShapePath.RoundCap
      PathPolyline { path: root.points.map(function(p) { return Qt.point(root.xFor(p.temp), root.yFor(p.percent)) }) }
    }
  }

  Rectangle {
    anchors.fill: parent
    visible: root.hasCursor
    color: "transparent"
    radius: Style.cornerRadius > 0 ? Style.space(6) : 0
    border.width: Math.max(1, root.editing ? Style.selectedBorderWidth + 1 : Style.hoverBorderWidth)
    border.color: root.editing ? root.accent : Style.hoverBorderFor(root.foreground, root.accent)
  }

  Repeater {
    model: root.points.length

    Rectangle {
      id: handle
      required property int index
      readonly property var point: root.points[index] || ({ temp: 0, percent: 0 })
      readonly property bool active: drag.pressed || (root.editing && root.selected === index) || hover.containsMouse

      width: Style.space(active ? 12 : 9)
      height: width
      radius: Style.cornerRadius > 0 ? width / 2 : Style.space(1)
      x: root.xFor(point.temp) - width / 2
      y: root.yFor(point.percent) - height / 2
      color: active ? root.accent : Color.popups.background
      border.width: Math.max(2, Style.space(2))
      border.color: root.accent

      Behavior on width { NumberAnimation { duration: Style.duration(90) } }

      Text {
        visible: handle.active
        anchors.bottom: parent.top
        anchors.bottomMargin: Style.space(3)
        anchors.horizontalCenter: parent.horizontalCenter
        textFormat: Text.PlainText
        text: Math.round(handle.point.temp) + "° · " + Math.round(handle.point.percent) + "%"
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        font.bold: true
      }

      MouseArea {
        id: drag
        anchors.fill: parent
        anchors.margins: -Style.space(6)
        cursorShape: Qt.SizeAllCursor
        preventStealing: true
        onPressed: root.selected = handle.index
        onPositionChanged: function(mouse) {
          if (!pressed) return
          var p = mapToItem(root, mouse.x, mouse.y)
          var temp = root.minTemp + (p.x - root.axisLeft) / root.plotWidth * (root.maxTemp - root.minTemp)
          var percent = (1 - (p.y - Style.space(6)) / root.plotHeight) * 100
          root.move(handle.index, temp, percent)
        }
      }

      MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
      }
    }
  }
}
