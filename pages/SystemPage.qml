import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Ui
import "../components"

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
  readonly property var power: (status.aura && status.aura.power) || ({})
  property bool hotkeysInstalled: false
  property string launchError: ""

  spacing: Style.space(16)

  function t(key) { return strings ? strings.t(key) : key }

  function navItems() {
    return [bootRow, lightBoot, lightAwake, lightSleep, lightShutdown,
            captureButton, setupButton, removeButton, profileGlyphRow, gpuGlyphRow, rogButton]
      .filter(function(item) { return item && item.visible })
  }

  function refreshHotkeys() {
    if (page.g14 && page.g14.helperPath && !hotkeyProbe.running) hotkeyProbe.running = true
  }

  function inTerminal(args) {
    if (launcher.running) return
    page.launchError = ""
    launcher.command = ["omarchy", "launch", "terminal", page.g14.helperPath].concat(args)
    launcher.running = true
  }

  function setPower(key) {
    var next = { boot: power.boot === true, awake: power.awake === true, sleep: power.sleep === true, shutdown: power.shutdown === true }
    next[key] = !next[key]
    g14.run(["aura-power", String(next.boot), String(next.awake), String(next.sleep), String(next.shutdown)])
  }

  onVisibleChanged: if (visible) refreshHotkeys()
  onG14Changed: refreshHotkeys()
  Component.onCompleted: refreshHotkeys()

  Process {
    id: hotkeyProbe
    command: [page.g14 ? page.g14.helperPath : "", "hotkeys", "status"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: page.hotkeysInstalled = String(text).trim() === "installed"
    }
  }

  Process {
    id: launcher
    stderr: StdioCollector { id: launcherErr; waitForEnd: true }
    onExited: function(code) {
      if (code !== 0) page.launchError = String(launcherErr.text || "").trim() || page.t("system.launchFailed")
      page.refreshHotkeys()
    }
  }

  Process { id: rogProc }

  // ------------------------------------------------------------- firmware
  Section {
    width: parent.width
    title: page.t("system.firmware")
    foreground: page.foreground
    fontFamily: page.fontFamily

    SettingRow {
      id: bootRow
      visible: page.status.boot_sound !== null && page.status.boot_sound !== undefined
      width: parent.width
      label: page.t("system.bootSound")
      detail: page.t("system.bootSoundDetail")
      checked: page.status.boot_sound === true
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === bootRow
      onToggled: page.g14.run(["boot-sound", page.status.boot_sound === true ? "off" : "on"])
    }

    Text {
      width: parent.width
      textFormat: Text.PlainText
      text: page.t("system.keyboardPower").toUpperCase()
      color: page.foreground
      opacity: 0.6
      font.family: page.fontFamily
      font.pixelSize: Style.font.caption
      font.bold: true
      font.letterSpacing: 0.8
    }

    Row {
      width: parent.width
      spacing: Style.space(6)
      PowerChip { id: lightBoot; key: "boot" }
      PowerChip { id: lightAwake; key: "awake" }
      PowerChip { id: lightSleep; key: "sleep" }
      PowerChip { id: lightShutdown; key: "shutdown" }
    }
  }

  // ------------------------------------------------------------- hotkeys
  Section {
    width: parent.width
    title: page.t("system.hotkeys")
    trailing: page.hotkeysInstalled ? page.t("system.hotkeysOn") : page.t("system.hotkeysOff")
    foreground: page.foreground
    fontFamily: page.fontFamily

    Text {
      width: parent.width
      textFormat: Text.PlainText
      text: page.t("system.hotkeysDetail")
      color: page.foreground
      opacity: 0.6
      font.family: page.fontFamily
      font.pixelSize: Style.font.caption
      wrapMode: Text.WordWrap
    }

    Row {
      width: parent.width
      spacing: Style.space(6)

      NavButton {
        id: captureButton
        width: (parent.width - parent.spacing * 2) / 3
        text: page.t("system.capture")
        tooltipText: page.t("system.captureDetail")
        foreground: page.foreground
        fontFamily: page.fontFamily
        hasCursor: page.cursorItem === captureButton
        onClicked: page.inTerminal(["hotkeys", "capture"])
      }
      NavButton {
        id: setupButton
        width: (parent.width - parent.spacing * 2) / 3
        text: page.hotkeysInstalled ? page.t("system.redo") : page.t("system.setup")
        tooltipText: page.t("system.setupDetail")
        foreground: page.foreground
        fontFamily: page.fontFamily
        hasCursor: page.cursorItem === setupButton
        onClicked: page.inTerminal(["hotkeys", "setup"])
      }
      NavButton {
        id: removeButton
        width: (parent.width - parent.spacing * 2) / 3
        enabled: page.hotkeysInstalled
        text: page.t("system.remove")
        foreground: page.foreground
        fontFamily: page.fontFamily
        hasCursor: page.cursorItem === removeButton
        onClicked: page.inTerminal(["hotkeys", "remove"])
      }
    }

    Text {
      visible: page.launchError !== ""
      width: parent.width
      textFormat: Text.PlainText
      text: page.launchError
      color: Color.urgent
      font.family: page.fontFamily
      font.pixelSize: Style.font.caption
      wrapMode: Text.WordWrap
    }
  }

  // ------------------------------------------------------------- bar
  Section {
    width: parent.width
    title: page.t("system.bar")
    foreground: page.foreground
    fontFamily: page.fontFamily

    SettingRow {
      id: profileGlyphRow
      width: parent.width
      label: page.t("system.showProfile")
      checked: page.host ? page.host.setting("showProfileGlyph", true) !== false : true
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === profileGlyphRow
      onToggled: page.host.setSetting("showProfileGlyph", !checked)
    }

    SettingRow {
      id: gpuGlyphRow
      width: parent.width
      label: page.t("system.showGpu")
      checked: page.host ? page.host.setting("showGpuGlyph", true) !== false : true
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === gpuGlyphRow
      onToggled: page.host.setSetting("showGpuGlyph", !checked)
    }

    NavButton {
      id: rogButton
      width: parent.width
      text: page.t("system.rogcc")
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === rogButton
      onClicked: { rogProc.command = [page.g14.helperPath, "gui"]; rogProc.running = true }
    }
  }

  component PowerChip: NavButton {
    id: chip
    property string key: ""
    readonly property bool on: page.power[key] === true
    width: (parent.width - parent.spacing * 3) / 4
    text: page.t("system.power." + key)
    selected: on
    foreground: page.foreground
    fontFamily: page.fontFamily
    hasCursor: page.cursorItem === chip
    onClicked: page.setPower(key)
  }
}
