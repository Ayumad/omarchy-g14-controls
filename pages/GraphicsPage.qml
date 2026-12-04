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
  readonly property var display: status.display || ({})
  readonly property var rates: display.rates || []
  readonly property string refreshMode: host ? String(host.setting("refreshMode", "manual")) : "manual"
  readonly property string target: g14 ? g14.gpuTarget : ""
  readonly property bool queued: g14 ? g14.gpuPending !== "" : false
  readonly property string runtime: g14 ? g14.dgpuRuntime : ""
  readonly property var users: telemetry.dgpu_users || []

  spacing: Style.space(16)

  function t(key) { return strings ? strings.t(key) : key }

  function navItems() {
    var items = [gpuSeg, refreshSeg]
    if (status.overdrive !== null && status.overdrive !== undefined) items.push(overdriveRow)
    return items.filter(function(item) { return item && item.visible })
  }

  function modeDetail(mode) {
    var igpu = status.igpu_name || t("gpu.integratedFallback")
    var dgpu = status.dgpu_name || t("gpu.discreteFallback")
    switch (mode) {
      case "integrated": return t("gpu.integratedDetail").arg(igpu)
      case "ultimate": return t("gpu.ultimateDetail").arg(dgpu)
      default: return t("gpu.hybridDetail").arg(igpu).arg(dgpu)
    }
  }

  function runtimeLabel() {
    if (runtime === "active") {
      var bits = [t("gpu.active")]
      if (telemetry.dgpu_temp !== null && telemetry.dgpu_temp !== undefined) bits.push(Model.formatTemp(telemetry.dgpu_temp))
      if (telemetry.dgpu_power !== null && telemetry.dgpu_power !== undefined) bits.push(Model.formatWatts(telemetry.dgpu_power))
      return bits.join(" · ")
    }
    if (runtime === "suspended") return t("gpu.asleep")
    if (runtime === "absent") return t("gpu.off")
    return runtime ? runtime.toUpperCase() : "—"
  }

  function setRefresh(value) {
    if (value === "auto") {
      host.setSetting("refreshMode", "auto")
      var rate = Model.autoRefreshRate(page.rates, page.g14.onBattery)
      if (rate && rate !== page.display.refresh) page.g14.run(["refresh", String(rate)])
    } else {
      host.setSetting("refreshMode", "manual")
      page.g14.run(["refresh", value])
    }
  }

  // ------------------------------------------------------------- GPU mode
  Section {
    width: parent.width
    title: page.t("gpu.mode")
    trailing: page.queued ? page.t("gpu.afterReboot") : ""
    foreground: page.foreground
    fontFamily: page.fontFamily

    Segmented {
      id: gpuSeg
      width: parent.width
      options: Model.GPU_MODES.map(function(m) {
        return { value: m, label: page.t("gpu." + m), tooltip: page.modeDetail(m) }
      })
      value: page.target
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === gpuSeg
      onPicked: function(v) {
        page.g14.run(["graphics", v], { gpu_pending: v === page.g14.gpuMode ? "" : v })
      }
    }

    Text {
      width: parent.width
      textFormat: Text.PlainText
      text: page.modeDetail(page.target)
      color: page.foreground
      opacity: 0.65
      font.family: page.fontFamily
      font.pixelSize: Style.font.caption
      wrapMode: Text.WordWrap
    }

    Rectangle {
      visible: page.queued
      width: parent.width
      height: queuedText.implicitHeight + Style.space(12)
      radius: Style.cornerRadius > 0 ? Style.space(6) : 0
      color: Style.selectedAccentFill
      border.width: Math.max(1, Style.normalBorderWidth)
      border.color: Qt.rgba(Color.accent.r, Color.accent.g, Color.accent.b, 0.6)

      Text {
        id: queuedText
        anchors.fill: parent
        anchors.margins: Style.space(6)
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
        text: page.t("gpu.queued")
          .arg(page.t("gpu." + (page.g14 ? page.g14.gpuMode : "")))
          .arg(page.t("gpu." + page.target))
        color: page.foreground
        font.family: page.fontFamily
        font.pixelSize: Style.font.caption
        font.bold: true
        wrapMode: Text.WordWrap
      }
    }
  }

  // ------------------------------------------------------------- dGPU
  Section {
    visible: page.runtime !== "absent" && page.runtime !== ""
    width: parent.width
    title: page.t("gpu.discrete").arg(page.status.dgpu_name || "")
    trailing: page.runtimeLabel()
    foreground: page.foreground
    fontFamily: page.fontFamily

    Text {
      width: parent.width
      textFormat: Text.PlainText
      text: page.runtime === "active"
        ? (page.users.length > 0 ? page.t("gpu.heldBy").arg(page.users.join(", ")) : page.t("gpu.awakeNoUsers"))
        : (page.runtime === "suspended" ? page.t("gpu.sleeping") : page.t("gpu.disabled"))
      color: page.foreground
      opacity: 0.65
      font.family: page.fontFamily
      font.pixelSize: Style.font.caption
      wrapMode: Text.WordWrap
    }
  }

  // ------------------------------------------------------------- display
  Section {
    visible: page.rates.length > 0
    width: parent.width
    title: page.t("display.title")
    trailing: page.display.width ? page.display.width + "×" + page.display.height + " · " + page.display.refresh + "Hz" : ""
    foreground: page.foreground
    fontFamily: page.fontFamily

    Segmented {
      id: refreshSeg
      width: parent.width
      options: [{ value: "auto", label: page.t("display.auto"), tooltip: page.t("display.autoDetail") }]
        .concat(page.rates.map(function(r) { return { value: String(r), label: r + " Hz" } }))
      value: page.refreshMode === "auto" ? "auto" : String(page.display.refresh || "")
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === refreshSeg
      onPicked: function(v) { page.setRefresh(v) }
    }

    SettingRow {
      id: overdriveRow
      visible: page.status.overdrive !== null && page.status.overdrive !== undefined
      width: parent.width
      label: page.t("display.overdrive")
      detail: page.t("display.overdriveDetail")
      checked: page.status.overdrive === true
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === overdriveRow
      onToggled: page.g14.run(["overdrive", page.status.overdrive === true ? "off" : "on"])
    }
  }
}
