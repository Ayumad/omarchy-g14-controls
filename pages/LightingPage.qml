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

  readonly property var aura: g14 ? g14.aura : ({})
  readonly property var slash: g14 ? g14.slash : ({ supported: false })
  readonly property string effect: aura.mode || "static"
  readonly property bool usesColor: Model.AURA_USES_COLOR[effect] === true
  readonly property bool usesColor2: Model.AURA_USES_COLOR2[effect] === true
  readonly property bool usesSpeed: Model.AURA_USES_SPEED[effect] === true
  readonly property int idleTimeout: host ? Number(host.setting("keyboardIdleSec", 0)) : 0
  readonly property bool idleBatteryOnly: host ? host.setting("keyboardIdleBatteryOnly", true) === true : true

  readonly property bool slashDropdownOpen: slashModeDrop.popupOpen

  spacing: Style.space(16)

  function t(key) { return strings ? strings.t(key) : key }

  function navItems() {
    var items = [levelSeg, effectSeg, colorStrip, themeButton, color2Strip, speedSeg, lockRow, idleSeg, idleBatteryRow]
    if (slash.supported) items.push(slashRow, slashModeDrop, slashBrightness, slashIntervalSeg, slashBoot, slashSleep, slashShutdown, slashBattery, slashWarning)
    return items.filter(function(item) { return item && item.visible })
  }

  function setAura(mode, color, color2, speed) {
    g14.run(["aura", mode || "-", color || "-", color2 || "-", speed || "-"])
  }

  // The theme's accent, unless it is too grey to read as a key colour; then
  // the most saturated of the theme's foundational colours.
  function themeColor() {
    var candidates = [Color.accent, Color.urgent, Color.foreground]
    for (var i = 0; i < candidates.length; i++) {
      var hex = String(candidates[i]).replace(/^#(..)?(......)$/, "$2")
      if (hex.length === 6 && Model.saturation(hex) >= 0.25) return hex
    }
    return Model.normalizedHex(String(Color.accent).slice(-6)) || "ffffff"
  }

  // ------------------------------------------------------------- keyboard
  Section {
    width: parent.width
    title: page.t("light.keyboard")
    trailing: page.t("aura." + page.effect)
    foreground: page.foreground
    fontFamily: page.fontFamily

    Segmented {
      id: levelSeg
      width: parent.width
      options: ["off", "low", "med", "high"].map(function(v) { return { value: v, label: page.t("level." + v) } })
      value: page.g14 ? page.g14.keyboard : ""
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === levelSeg
      onPicked: function(v) { page.g14.run(["keyboard", v], { keyboard: v }) }
    }

    Segmented {
      id: effectSeg
      width: parent.width
      options: (page.aura.modes || ["static"]).map(function(m) { return { value: m, label: page.t("aura." + m) } })
      value: page.effect
      fontSize: Style.font.caption
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === effectSeg
      onPicked: function(v) { page.setAura(v) }
    }

    Item {
      visible: page.usesColor
      width: parent.width
      height: colorStrip.height

      Rectangle {
        id: swatch
        width: Style.space(26)
        height: width
        anchors.verticalCenter: parent.verticalCenter
        radius: Style.cornerRadius > 0 ? width / 2 : Style.space(2)
        color: "#" + (colorStrip.editing ? Model.hueToHex(colorStrip.hue) : (Model.normalizedHex(page.aura.color) || "ff2244"))
        border.width: Math.max(1, Style.normalBorderWidth)
        border.color: Qt.rgba(page.foreground.r, page.foreground.g, page.foreground.b, 0.5)
      }

      HueStrip {
        id: colorStrip
        anchors.left: swatch.right
        anchors.leftMargin: Style.space(10)
        anchors.right: themeButton.left
        anchors.rightMargin: Style.space(10)
        color: page.aura.color || "ff2244"
        foreground: page.foreground
        hasCursor: page.cursorItem === colorStrip
        onCommitted: function(hex) { page.setAura(page.effect, hex) }
      }

      NavButton {
        id: themeButton
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        iconText: "\u{f03d8}"
        text: page.t("light.theme")
        tooltipText: page.t("light.themeDetail")
        foreground: page.foreground
        fontFamily: page.fontFamily
        hasCursor: page.cursorItem === themeButton
        onClicked: page.setAura(page.effect, page.themeColor())
      }
    }

    Item {
      visible: page.usesColor2
      width: parent.width
      height: color2Strip.height

      Text {
        id: color2Label
        width: Style.space(84)
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: page.t("light.secondColor").toUpperCase()
        color: page.foreground
        opacity: 0.6
        font.family: page.fontFamily
        font.pixelSize: Style.font.caption
        font.bold: true
        font.letterSpacing: 0.8
      }

      HueStrip {
        id: color2Strip
        anchors.left: color2Label.right
        anchors.right: parent.right
        color: page.aura.color2 || "000000"
        foreground: page.foreground
        hasCursor: page.cursorItem === color2Strip
        onCommitted: function(hex) { page.setAura(page.effect, "-", hex) }
      }
    }

    Segmented {
      id: speedSeg
      visible: page.usesSpeed
      width: parent.width
      options: Model.SPEEDS.map(function(s) { return { value: s, label: page.t("speed." + s) } })
      value: page.aura.speed || "med"
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === speedSeg
      onPicked: function(v) { page.setAura(page.effect, "-", "-", v) }
    }

    SettingRow {
      id: lockRow
      width: parent.width
      label: page.t("light.lock")
      detail: page.t("light.lockDetail")
      checked: page.aura.locked === true
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === lockRow
      onToggled: page.g14.run(["aura-lock", page.aura.locked === true ? "off" : "on"])
    }
  }

  // ------------------------------------------------------------- idle
  Section {
    width: parent.width
    title: page.t("light.idle")
    foreground: page.foreground
    fontFamily: page.fontFamily

    Segmented {
      id: idleSeg
      width: parent.width
      options: [
        { value: "0", label: page.t("light.never") },
        { value: "30", label: "30s" },
        { value: "60", label: "1m" },
        { value: "300", label: "5m" }
      ]
      value: String(page.idleTimeout)
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === idleSeg
      onPicked: function(v) { page.host.setSetting("keyboardIdleSec", Number(v)) }
    }

    SettingRow {
      id: idleBatteryRow
      visible: page.idleTimeout > 0
      width: parent.width
      label: page.t("light.idleBattery")
      checked: page.idleBatteryOnly
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === idleBatteryRow
      onToggled: page.host.setSetting("keyboardIdleBatteryOnly", !page.idleBatteryOnly)
    }
  }

  // ------------------------------------------------------------- slash
  Section {
    visible: page.slash.supported === true
    width: parent.width
    title: page.t("slash.title")
    trailing: page.slash.enabled ? page.t("slash.anim." + page.slash.mode) : page.t("slash.off")
    foreground: page.foreground
    fontFamily: page.fontFamily

    SettingRow {
      id: slashRow
      width: parent.width
      label: page.t("slash.enable")
      detail: page.t("slash.enableDetail")
      checked: page.slash.enabled === true
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === slashRow
      onToggled: page.g14.run(["slash", page.slash.enabled ? "off" : "on"])
    }

    Dropdown {
      id: slashModeDrop
      width: parent.width
      enabled: page.slash.enabled === true
      opacity: enabled ? 1 : 0.45
      label: page.t("slash.animation")
      value: page.slash.mode || "Bounce"
      options: Model.SLASH_MODES.map(function(m) { return { value: m, label: page.t("slash.anim." + m) } })
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === slashModeDrop
      onChanged: function(v) { page.g14.run(["slash", "mode", v]) }
      function activate() { if (enabled) open() }
    }

    ValueSlider {
      id: slashBrightness
      width: parent.width
      bar: page.bar
      enabled: page.slash.enabled === true
      label: page.t("slash.brightness").toUpperCase()
      value: page.slash.brightness || 0
      minimum: 0
      maximum: 255
      step: 16
      format: function(v) { return Math.round(v / 2.55) + "%" }
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === slashBrightness
      onCommitted: function(v) { page.g14.run(["slash", "brightness", String(Math.round(v))]) }
    }

    Item {
      width: parent.width
      height: slashIntervalSeg.height

      Text {
        id: intervalLabel
        width: Style.space(84)
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: page.t("slash.interval").toUpperCase()
        color: page.foreground
        opacity: 0.6
        font.family: page.fontFamily
        font.pixelSize: Style.font.caption
        font.bold: true
        font.letterSpacing: 0.8
      }

      Segmented {
        id: slashIntervalSeg
        anchors.left: intervalLabel.right
        anchors.right: parent.right
        enabled: page.slash.enabled === true
        options: ["0", "1", "2", "3", "4", "5"]
        value: String(page.slash.interval || 0)
        fontSize: Style.font.caption
        foreground: page.foreground
        fontFamily: page.fontFamily
        hasCursor: page.cursorItem === slashIntervalSeg
        onPicked: function(v) { page.g14.run(["slash", "interval", v]) }
      }
    }

    Text {
      width: parent.width
      textFormat: Text.PlainText
      text: page.t("slash.showWhen").toUpperCase()
      color: page.foreground
      opacity: 0.6
      font.family: page.fontFamily
      font.pixelSize: Style.font.caption
      font.bold: true
      font.letterSpacing: 0.8
    }

    Flow {
      width: parent.width
      spacing: Style.space(6)

      Chip { id: slashBoot; key: "boot" }
      Chip { id: slashSleep; key: "sleep" }
      Chip { id: slashShutdown; key: "shutdown" }
      Chip { id: slashBattery; key: "battery" }
      Chip { id: slashWarning; key: "warning" }
    }
  }

  component Chip: NavButton {
    id: chip
    property string key: ""
    readonly property bool on: page.slash[key] === true
    enabled: page.slash.enabled === true
    text: page.t("slash.when." + key)
    selected: on
    foreground: page.foreground
    fontFamily: page.fontFamily
    hasCursor: page.cursorItem === chip
    onClicked: page.g14.run(["slash", key, on ? "false" : "true"])
  }
}
