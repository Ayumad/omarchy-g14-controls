import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "components"
import "Model.js" as Model

BarWidget {
  id: root
  moduleName: "ayumad.g14-controls"

  readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")
  readonly property string helperPath: configHome + "/omarchy/plugins/ayumad.g14-controls/g14ctl"
  readonly property bool showProfileGlyph: setting("showProfileGlyph", true) !== false
  readonly property bool showGpuGlyph: setting("showGpuGlyph", true) !== false
  readonly property string refreshMode: String(setting("refreshMode", "manual"))
  readonly property int keyboardIdleSec: Number(setting("keyboardIdleSec", 0)) || 0
  readonly property bool keyboardIdleBatteryOnly: setting("keyboardIdleBatteryOnly", true) === true
  readonly property bool onBattery: UPower.onBattery
  readonly property color glyphColor: root.bar ? root.bar.foreground : Color.foreground
  readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false
  property var panelAnchor: null
  property string idleSavedLevel: ""

  // This module paints its own open-panel mark under the glyph that opened it.
  readonly property real openPanelIndicatorWidth: 0.1
  readonly property real openPanelIndicatorHeight: 0.1

  implicitWidth: root.vertical ? root.barSize : glyphs.implicitWidth
  implicitHeight: root.vertical ? glyphs.implicitHeight : root.barSize

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  property alias g14: core
  G14State {
    id: core
    helperPath: root.helperPath
    statusIntervalMs: Math.max(5, Number(root.setting("refreshIntervalSec", 10))) * 1000
  }

  // ------------------------------------------------------------- settings
  function setSetting(key, value) {
    var next = Object.assign({}, root.settings)
    next[key] = value
    root.settings = next
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, next)
  }

  // ------------------------------------------------------------- panel
  function openPage(page, anchor) {
    var target = panelLoader.item
    if (!target) return
    root.panelAnchor = anchor || slashButton
    inject()
    target.openPage(page)
  }

  function togglePage(page, anchor) {
    var target = panelLoader.item
    if (!target) return
    var next = anchor || slashButton
    if (target.opened && root.panelAnchor === next && target.page === page) target.close()
    else root.openPage(page, next)
  }

  function open() { openPage(panelLoader.item ? panelLoader.item.page : "power", slashButton) }
  function close() { if (panelLoader.item) panelLoader.item.close() }
  function toggle() {
    var target = panelLoader.item
    if (target && target.opened) target.close()
    else root.open()
  }

  function inject() {
    var target = panelLoader.item
    if (!target) return
    target.bar = root.bar
    target.settings = root.settings
    target.anchorItem = root.panelAnchor || slashButton
    target.hostWidget = root
  }

  function press(button, page, anchor) {
    if (button === Qt.LeftButton) root.togglePage(page, anchor)
    else if (button === Qt.RightButton) core.run(["profile", "next"])
    else if (button === Qt.MiddleButton) core.refresh()
  }

  // ------------------------------------------------------------- automation
  function applyRefreshPolicy() {
    if (root.refreshMode !== "auto" || !core.loaded) return
    var display = core.status.display || {}
    var rate = Model.autoRefreshRate(display.rates || [], root.onBattery)
    if (rate && rate !== display.refresh) core.run(["refresh", String(rate), "quiet"])
  }

  onOnBatteryChanged: {
    core.refresh()
    refreshPolicyTimer.restart()
  }
  onRefreshModeChanged: applyRefreshPolicy()

  Connections {
    target: core
    function onLoadedChanged() { root.applyRefreshPolicy() }
  }

  Timer {
    // asusd and the shell both react to a power-source change; let them settle.
    id: refreshPolicyTimer
    interval: 1500
    onTriggered: { root.applyRefreshPolicy(); core.refresh() }
  }

  // Keyboard backlight timeout. The monitor is created only while it is
  // wanted, with its final timeout: Quickshell does not start watching when an
  // existing IdleMonitor is enabled later. Inhibitors (a playing video, an app
  // keeping the screen on) are ignored where the compositor allows it: they
  // keep the display awake, but nobody is typing, so the keys can go dark.
  readonly property bool keyboardIdleWanted: keyboardIdleSec > 0 && (!keyboardIdleBatteryOnly || onBattery)

  function keyboardIdleChanged(idle) {
    if (idle) {
      var level = core.keyboard
      if (level && level !== "off" && level !== "unknown") {
        root.idleSavedLevel = level
        core.run(["keyboard", "off"], { keyboard: "off" })
      }
    } else if (root.idleSavedLevel) {
      var restore = root.idleSavedLevel
      root.idleSavedLevel = ""
      core.run(["keyboard", restore], { keyboard: restore })
    }
  }

  onKeyboardIdleWantedChanged: if (!keyboardIdleWanted && idleSavedLevel) keyboardIdleChanged(false)

  Loader {
    active: root.keyboardIdleWanted
    sourceComponent: Component {
      Item {
        IdleMonitor {
          timeout: Math.max(5, root.keyboardIdleSec)
          respectInhibitors: false
          onIsIdleChanged: root.keyboardIdleChanged(isIdle)
        }
      }
    }
  }

  // ------------------------------------------------------------- IPC
  IpcHandler {
    target: "ayumad.g14-controls"

    function refresh(): void { core.refresh() }
    function profileChanged(profileName: string): void { core.refresh() }
    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
    function openPage(page: string): void { root.openPage(page, slashButton) }
    function openProfile(): void { root.openPage("power", profileButton.visible ? profileButton : slashButton) }
    function openGraphics(): void { root.openPage("graphics", gpuButton.visible ? gpuButton : slashButton) }
  }

  Loader {
    id: panelLoader
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: { root.inject(); Qt.callLater(root.inject) }
  }

  onBarChanged: inject()
  onSettingsChanged: inject()

  // ------------------------------------------------------------- glyphs
  function profileTooltip() {
    var name = strings.t("profile." + String(core.profile).toLowerCase())
    if (!core.autoProfile) return strings.t("bar.profile").arg(name)
    return strings.t("bar.profileAuto").arg(name)
      .arg(strings.t("profile." + String(core.acProfile).toLowerCase()))
      .arg(strings.t("profile." + String(core.batteryProfile).toLowerCase()))
  }

  function gpuTooltip() {
    var s = core.status
    var mode = strings.t("gpu." + core.gpuTarget)
    var name = core.gpuTarget === "integrated" ? s.igpu_name
      : core.gpuTarget === "ultimate" ? s.dgpu_name
      : (s.igpu_name || "") + " + " + (s.dgpu_name || "")
    var text = mode + " · " + (name || "")
    if (core.gpuPending) text += " · " + strings.t("gpu.afterReboot").toLowerCase()
    if (core.dgpuRuntime === "active") text += " · " + strings.t("bar.dgpuAwake")
    return text
  }

  function glyphActive(button) { return root.opened && root.panelAnchor === button }

  Grid {
    id: glyphs
    anchors.centerIn: parent
    columns: root.vertical ? 1 : 3
    spacing: Style.space(1)

    BarIconButton {
      id: slashButton
      bar: root.bar
      iconComponent: Component {
        SlashMark {
          segments: 3
          level: Model.profileLevel(core.profile) / 3
          color: root.glyphColor
          dimOpacity: 0.32
          thickness: Math.max(2, Math.round(height * 0.17))
          gapRatio: 0.28
        }
      }
      tooltipText: strings.t("bar.title").arg(strings.t("profile." + String(core.profile).toLowerCase()))
      onPressed: function(b) { root.press(b, panelLoader.item ? panelLoader.item.page : "power", slashButton) }
      ActiveMark { active: root.glyphActive(slashButton) }
    }

    BarIconButton {
      id: profileButton
      visible: root.showProfileGlyph
      bar: root.bar
      iconComponent: Component {
        Item {
          Text {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: core.autoProfile ? -Style.space(1) : 0
            textFormat: Text.PlainText
            text: Model.profileGlyph(core.autoProfile ? "auto" : core.profile)
            color: root.glyphColor
            font.family: root.bar ? root.bar.fontFamily : Style.font.family
            font.pixelSize: Style.bar.iconFont
          }

          // Auto is a policy, not a fourth firmware profile: its own glyph,
          // with one to three marks for the profile it is running right now.
          Row {
            visible: core.autoProfile
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            spacing: Style.space(1)
            Repeater {
              model: Model.profileLevel(core.profile)
              Rectangle {
                width: Style.space(3)
                height: Style.space(2)
                radius: Style.cornerRadius > 0 ? height / 2 : 0
                color: root.glyphColor
              }
            }
          }
        }
      }
      tooltipText: root.profileTooltip()
      onPressed: function(b) { root.press(b, "power", profileButton) }
      ActiveMark { active: root.glyphActive(profileButton) }
    }

    BarIconButton {
      id: gpuButton
      visible: root.showGpuGlyph
      bar: root.bar
      iconComponent: Component {
        Item {
          Text {
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: Model.gpuGlyph(core.gpuTarget)
            color: root.glyphColor
            font.family: root.bar ? root.bar.fontFamily : Style.font.family
            font.pixelSize: Style.bar.iconFont
          }

          // A queued mode change waits for a reboot.
          Rectangle {
            visible: core.gpuPending !== ""
            anchors.right: parent.right
            anchors.top: parent.top
            width: Style.space(4)
            height: width
            radius: width / 2
            color: Color.accent
          }
        }
      }
      tooltipText: root.gpuTooltip()
      onPressed: function(b) { root.press(b, "graphics", gpuButton) }
      ActiveMark { active: root.glyphActive(gpuButton) }
    }
  }

  component ActiveMark: Rectangle {
    property bool active: false
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Style.space(2)
    width: Math.max(Style.space(10), Math.round(parent.width * 0.55))
    height: Style.space(2)
    radius: Style.cornerRadius > 0 ? height / 2 : 0
    color: Color.accent
    opacity: active ? 0.9 : 0
    Behavior on opacity { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
  }
}
