import QtQuick
import Quickshell.Io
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
  readonly property var budget: status.budget || ({})
  readonly property var learned: budget.learned || ({})
  readonly property var cpu: budget.cpu || ({})
  readonly property var igpu: telemetry.igpu || null
  readonly property var dgpu: runtime === "active" ? (telemetry.dgpu || null) : null
  readonly property bool onBattery: g14 ? g14.onBattery : false
  readonly property var rows: Model.budgetRows(budget, onBattery)
  readonly property real dgpuIdle: Number(learned.dgpu_idle) || 0
  readonly property var cost: dgpu && onBattery && budget.battery
    ? Model.dgpuBatteryCost(budget.battery.now_wh, telemetry.battery_power, dgpu.power) : null

  spacing: Style.space(16)

  function t(key) { return strings ? strings.t(key) : key }

  function navItems() {
    var items = [gpuSeg, fixButton, refreshSeg]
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

  function modeCost(mode) {
    var watts = page.dgpuIdle > 0 ? Model.formatWatts(page.dgpuIdle) : ""
    return t("gpu." + mode + (watts ? "Cost" : "CostPlain")).arg(watts)
  }

  function sourceNote() {
    var src = page.onBattery ? "battery" : "ac"
    var spl = Model.rangeOf(page.learned, src, "ppt_pl1_spl")
    var fppt = Model.rangeOf(page.learned, src, "ppt_pl3_fppt")
    if (page.onBattery) {
      if (!spl || !fppt) return ""
      return t("budget.sourceBattery").arg(spl.max).arg(fppt.max)
    }
    var tgp = Model.rangeOf(page.learned, "ac", "nv_tgp")
    var boost = Model.rangeOf(page.learned, "ac", "nv_dynamic_boost")
    if (!fppt || !tgp || !boost) return ""
    return t("budget.sourceAc").arg(Math.max(fppt.max, spl ? spl.max : 0)).arg(tgp.min).arg(tgp.max).arg(boost.max)
  }

  function limiterText() {
    if (!page.dgpu) return ""
    var text = t("gpu.limiter." + (page.dgpu.limiter || "none"))
    return page.dgpu.limiter === "power" ? text.arg(Model.formatWatts(page.dgpu.cap)) : text
  }

  function inTerminal(args) {
    if (launcher.running || !page.g14) return
    launcher.command = ["omarchy", "launch", "terminal", page.g14.helperPath].concat(args)
    launcher.running = true
  }

  Process { id: launcher; onExited: if (page.g14) page.g14.refresh() }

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

    Note { text: page.modeCost(page.target) }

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

  // ------------------------------------------------------------- power by mode
  Section {
    width: parent.width
    title: page.t("budget.title")
    trailing: page.onBattery ? page.t("budget.onBattery") : page.t("budget.onAc")
    foreground: page.foreground
    fontFamily: page.fontFamily

    Column {
      width: parent.width
      spacing: Style.space(2)

      BudgetRow {
        header: true
        cells: [page.t("budget.mode"), page.t("budget.cpu"), page.t("budget.dgpu"), page.t("budget.draw"), page.t("budget.life")]
      }

      Repeater {
        model: page.rows
        BudgetRow {
          required property var modelData
          active: page.g14 && modelData.profile === page.g14.profile
          cells: [
            page.t("profile." + modelData.profile.toLowerCase()) + (modelData.custom ? " *" : ""),
            Model.formatGhz(modelData.cpuMhz) + (modelData.boost === false ? " " + page.t("budget.base") : ""),
            Model.formatWatts(modelData.dgpuCap),
            Model.formatWatts(modelData.draw),
            Model.formatHours(modelData.hours)
          ]
        }
      }
    }

    Rectangle {
      visible: page.cpu.capped === true
      width: parent.width
      height: cappedColumn.implicitHeight + Style.space(16)
      radius: Style.cornerRadius > 0 ? Style.space(6) : 0
      color: Qt.rgba(Color.urgent.r, Color.urgent.g, Color.urgent.b, 0.12)
      border.width: Math.max(1, Style.normalBorderWidth)
      border.color: Qt.rgba(Color.urgent.r, Color.urgent.g, Color.urgent.b, 0.6)

      Column {
        id: cappedColumn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Style.space(8)
        spacing: Style.space(8)

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: page.t("budget.capped").arg(Model.formatGhz(page.cpu.ceiling_mhz)).arg(Model.formatGhz(page.cpu.max_mhz))
          color: page.foreground
          font.family: page.fontFamily
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }

        NavButton {
          id: fixButton
          visible: page.cpu.capped === true
          width: parent.width
          text: page.t("budget.fix")
          tooltipText: page.t("budget.fixDetail")
          foreground: page.foreground
          fontFamily: page.fontFamily
          hasCursor: page.cursorItem === fixButton
          onClicked: page.inTerminal(["cpu-ceiling", "reset"])
        }
      }
    }

    Note { text: page.sourceNote() }
    Note { text: page.t("budget.boost").arg(Model.formatGhz(page.cpu.max_mhz)) }
    Note { text: page.t("budget.learned") }
  }

  // ------------------------------------------------------------- iGPU
  Section {
    visible: page.igpu !== null
    width: parent.width
    title: page.t("igpu.title").arg(page.status.igpu_name || "")
    foreground: page.foreground
    fontFamily: page.fontFamily

    Row {
      width: parent.width
      readonly property real cell: width / 4
      Readout {
        width: parent.cell
        caption: page.t("gpu.clock")
        value: page.igpu && page.igpu.clock_mhz !== null ? String(page.igpu.clock_mhz) : "—"
        detail: page.igpu ? "/ " + page.igpu.clock_max_mhz : ""
        foreground: page.foreground
        fontFamily: page.fontFamily
      }
      Readout {
        width: parent.cell
        caption: page.t("igpu.load")
        value: page.igpu && page.igpu.busy !== null ? page.igpu.busy + "%" : "—"
        foreground: page.foreground
        fontFamily: page.fontFamily
      }
      Readout {
        width: parent.cell
        caption: page.t("igpu.memory")
        value: page.igpu ? Model.formatMemory(page.igpu.vram_mb) : "—"
        foreground: page.foreground
        fontFamily: page.fontFamily
      }
      Readout {
        width: parent.cell
        caption: page.t("igpu.apu")
        value: page.igpu ? Model.formatWatts(page.igpu.apu_power) : "—"
        foreground: page.foreground
        fontFamily: page.fontFamily
      }
    }

    Note {
      text: (page.igpu ? page.t("igpu.shared").arg(Model.formatMemory(page.igpu.shared_mb)) + ". " : "") + page.t("igpu.detail")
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

    Row {
      visible: page.dgpu !== null
      width: parent.width
      readonly property real cell: width / 4
      Readout {
        width: parent.cell
        caption: page.t("gpu.state")
        value: page.dgpu ? page.dgpu.pstate : "—"
        foreground: page.foreground
        fontFamily: page.fontFamily
      }
      Readout {
        width: parent.cell
        caption: page.t("gpu.clock")
        value: page.dgpu ? String(page.dgpu.clock_mhz) : "—"
        detail: page.dgpu ? "/ " + page.dgpu.clock_max_mhz : ""
        foreground: page.foreground
        fontFamily: page.fontFamily
      }
      Readout {
        width: parent.cell
        caption: page.t("gpu.power")
        value: page.dgpu ? Model.formatWatts(page.dgpu.power) : "—"
        detail: page.dgpu ? "/ " + Model.formatWatts(page.dgpu.cap) : ""
        foreground: page.foreground
        fontFamily: page.fontFamily
      }
      Readout {
        width: parent.cell
        caption: page.t("gpu.temp")
        value: page.dgpu ? Model.formatTemp(page.dgpu.temp) : "—"
        foreground: page.foreground
        fontFamily: page.fontFamily
      }
    }

    Note { visible: page.dgpu !== null; text: page.limiterText() }

    Note {
      visible: page.cost !== null
      text: page.cost ? page.t("gpu.batteryCost")
        .arg(Model.formatWatts(page.dgpu.power))
        .arg(Math.round(page.cost.share * 100) + "%")
        .arg(Model.formatHours(page.cost.hoursWithout))
        .arg(Model.formatHours(page.cost.hours)) : ""
    }

    Note {
      text: page.runtime === "active"
        ? (page.users.length > 0 ? page.t("gpu.heldBy").arg(page.users.join(", ")) : page.t("gpu.awakeNoUsers"))
        : (page.runtime === "suspended" ? page.t("gpu.sleeping") : page.t("gpu.disabled"))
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

  component Note: Text {
    width: parent ? parent.width : 0
    visible: text !== ""
    textFormat: Text.PlainText
    color: page.foreground
    opacity: 0.65
    font.family: page.fontFamily
    font.pixelSize: Style.font.caption
    wrapMode: Text.WordWrap
  }

  // One line of the power-by-mode table. The running mode is marked with an
  // accent bar and the selected fill.
  component BudgetRow: Rectangle {
    id: budgetRow
    property var cells: []
    property bool header: false
    property bool active: false
    readonly property var weights: [0.25, 0.27, 0.14, 0.14, 0.20]

    width: parent ? parent.width : 0
    height: rowContent.implicitHeight + Style.space(header ? 4 : 10)
    radius: Style.cornerRadius > 0 ? Style.space(4) : 0
    color: active ? Style.selectedAccentFill : "transparent"

    Rectangle {
      visible: budgetRow.active
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(3)
      height: parent.height - Style.space(8)
      radius: Style.cornerRadius > 0 ? width / 2 : 0
      color: Color.accent
    }

    Row {
      id: rowContent
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.leftMargin: Style.space(10)
      anchors.verticalCenter: parent.verticalCenter

      Repeater {
        model: budgetRow.cells
        Text {
          required property var modelData
          required property int index
          width: (rowContent.width) * budgetRow.weights[index]
          textFormat: Text.PlainText
          text: budgetRow.header ? String(modelData).toUpperCase() : String(modelData)
          color: page.foreground
          opacity: budgetRow.header ? 0.5 : (budgetRow.active ? 1 : 0.8)
          font.family: page.fontFamily
          font.pixelSize: budgetRow.header ? Style.font.caption : Style.font.body
          font.bold: budgetRow.header || (budgetRow.active && index === 0)
          font.letterSpacing: budgetRow.header ? 1.1 : 0
          elide: Text.ElideRight
        }
      }
    }
  }
}
