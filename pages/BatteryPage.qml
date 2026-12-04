import QtQuick
import qs.Commons
import qs.Ui
import "../components"
import "../Model.js" as Model

Column {
  id: page

  property var g14: null
  property var strings: null
  property QtObject bar: null
  property var host: null
  property var cursorItem: null
  property color foreground: Color.foreground
  property string fontFamily: Style.font.family

  readonly property var status: g14 ? g14.status : ({})
  readonly property var telemetry: g14 ? g14.telemetry : ({})
  readonly property int limit: status.charge_limit || 100
  readonly property bool charging: String(telemetry.battery_status || "") === "Charging"
  readonly property bool full: String(telemetry.battery_status || "") === "Full"

  spacing: Style.space(16)

  function t(key) { return strings ? strings.t(key) : key }

  function navItems() {
    return [presetSeg, limitSlider, oneshotButton].filter(function(item) { return item && item.visible })
  }

  function stateLabel() {
    var s = String(telemetry.battery_status || "")
    if (s === "Charging") return t("battery.charging")
    if (s === "Discharging") return t("battery.discharging")
    if (s === "Full") return t("battery.full")
    if (s === "Not charging") return t("battery.holding")
    return s ? s.toUpperCase() : "—"
  }

  // ------------------------------------------------------------- readings
  Item {
    width: parent.width
    implicitHeight: Math.max(percent.implicitHeight, readings.implicitHeight)

    Text {
      id: percent
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: (page.telemetry.battery_percent !== null && page.telemetry.battery_percent !== undefined
        ? page.telemetry.battery_percent : "—") + "%"
      color: page.foreground
      font.family: page.fontFamily
      font.pixelSize: Style.font.displayLarge
      font.bold: true
    }

    Row {
      id: readings
      anchors.left: percent.right
      anchors.leftMargin: Style.space(18)
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(12)

      Readout {
        width: (readings.width - readings.spacing * 2) / 3
        caption: page.stateLabel()
        value: Model.formatWatts(page.telemetry.battery_power)
        foreground: page.foreground
        fontFamily: page.fontFamily
      }
      Readout {
        width: (readings.width - readings.spacing * 2) / 3
        caption: page.t("battery.health")
        value: page.telemetry.battery_health !== null && page.telemetry.battery_health !== undefined ? page.telemetry.battery_health + "%" : "—"
        foreground: page.foreground
        fontFamily: page.fontFamily
      }
      Readout {
        width: (readings.width - readings.spacing * 2) / 3
        caption: page.t("battery.cycles")
        value: page.telemetry.battery_cycles !== null && page.telemetry.battery_cycles !== undefined ? String(page.telemetry.battery_cycles) : "—"
        foreground: page.foreground
        fontFamily: page.fontFamily
      }
    }
  }

  // Charge bar with the limit marked on it
  Item {
    width: parent.width
    height: Style.space(8)

    Rectangle {
      id: track
      anchors.fill: parent
      radius: Style.cornerRadius > 0 ? height / 2 : 0
      color: Qt.rgba(page.foreground.r, page.foreground.g, page.foreground.b, 0.12)
    }

    Rectangle {
      height: parent.height
      radius: track.radius
      width: Math.max(height, parent.width * Math.min(1, Number(page.telemetry.battery_percent || 0) / 100))
      color: page.foreground
      Behavior on width { NumberAnimation { duration: Style.duration(320); easing.type: Easing.OutCubic } }

      SequentialAnimation on opacity {
        running: page.charging && page.visible && Style.duration(100) > 0
        loops: Animation.Infinite
        alwaysRunToEnd: true
        NumberAnimation { from: 1.0; to: 0.55; duration: Style.duration(950); easing.type: Easing.InOutSine }
        NumberAnimation { from: 0.55; to: 1.0; duration: Style.duration(950); easing.type: Easing.InOutSine }
      }
    }

    Rectangle {
      visible: page.limit < 100
      x: parent.width * page.limit / 100 - width / 2
      y: -Style.space(3)
      width: Math.max(2, Style.space(2))
      height: parent.height + Style.space(6)
      color: Color.accent
    }
  }

  // ------------------------------------------------------------- limit
  Section {
    width: parent.width
    title: page.t("battery.limit")
    trailing: page.limit + "%"
    foreground: page.foreground
    fontFamily: page.fontFamily

    Segmented {
      id: presetSeg
      width: parent.width
      options: [
        { value: "60", label: "60%", tooltip: page.t("battery.preset60") },
        { value: "80", label: "80%", tooltip: page.t("battery.preset80") },
        { value: "100", label: "100%", tooltip: page.t("battery.preset100") }
      ]
      value: String(page.limit)
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === presetSeg
      onPicked: function(v) { page.g14.run(["battery", "limit", v]) }
    }

    ValueSlider {
      id: limitSlider
      width: parent.width
      bar: page.bar
      label: page.t("battery.custom").toUpperCase()
      unit: "%"
      value: page.limit
      minimum: 20
      maximum: 100
      step: 5
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === limitSlider
      onCommitted: function(v) { page.g14.run(["battery", "limit", String(Math.round(v))]) }
    }

    Text {
      width: parent.width
      textFormat: Text.PlainText
      text: page.t("battery.limitDetail")
      color: page.foreground
      opacity: 0.6
      font.family: page.fontFamily
      font.pixelSize: Style.font.caption
      wrapMode: Text.WordWrap
    }

    NavButton {
      id: oneshotButton
      visible: page.limit < 100
      width: parent.width
      iconText: "\u{f140b}"
      text: page.t("battery.oneshot")
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === oneshotButton
      onClicked: page.g14.run(["battery", "oneshot"])
    }
  }
}
