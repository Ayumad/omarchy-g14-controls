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
  readonly property string profile: g14 ? g14.profile : ""
  readonly property bool auto: g14 ? g14.autoProfile : false
  readonly property var limits: status.limits || []
  readonly property bool tuning: status.tuning === true
  readonly property var fanList: (g14 && g14.fans && g14.fans.profile === profile) ? g14.fans.fans : []
  readonly property bool fansCustom: fanList.length > 0 && fanList.every(function(f) { return f.enabled })

  property string fanChoice: "cpu"
  property var drafts: ({})
  property bool dirty: false

  spacing: Style.space(16)

  function t(key) { return strings ? strings.t(key) : key }

  function profileOptions(withIcons) {
    return Model.PROFILES.map(function(p) {
      return { value: p, label: t("profile." + p.toLowerCase()), icon: withIcons ? Model.profileGlyph(p) : "" }
    })
  }

  function navItems() {
    var items = []
    if (!page.auto) items.push(modeSeg)
    items.push(autoRow)
    if (page.auto) items.push(acSeg, batterySeg)
    items.push(fansRow)
    if (page.fansCustom) items.push(fanPicker, curve, applyButton, resetFansButton)
    if (page.limits.length > 0) {
      items.push(tuningRow)
      if (page.tuning) {
        for (var i = 0; i < limitRepeater.count; i++) items.push(limitRepeater.itemAt(i))
        items.push(resetLimitsButton)
      }
    }
    return items.filter(function(item) { return item && item.visible })
  }

  function setProfile(value) {
    g14.run(["profile", value.toLowerCase()], { profile: value, auto: false, ac_profile: value, battery_profile: value })
  }

  function setAuto(ac, battery) {
    var current = g14.onBattery ? battery : ac
    g14.run(["profile", "auto", ac.toLowerCase(), battery.toLowerCase()],
            { profile: current, auto: ac !== battery, ac_profile: ac, battery_profile: battery })
  }

  function toggleAuto() {
    if (page.auto) setProfile(page.profile || "Balanced")
    else setAuto("Balanced", "Quiet")
  }

  function currentCurve() {
    if (drafts[fanChoice]) return drafts[fanChoice]
    for (var i = 0; i < fanList.length; i++)
      if (fanList[i].fan === fanChoice) return Model.curveFromFirmware(fanList[i])
    return []
  }

  function applyCurves() {
    for (var fan in drafts)
      g14.run(["fan-curve", page.profile.toLowerCase(), fan, Model.curveToArgument(drafts[fan])])
    drafts = ({})
    dirty = false
    g14.loadFans(page.profile)
  }

  function limitLabel(name) { return t("limit." + name) }

  onProfileChanged: { drafts = ({}); dirty = false; if (g14) g14.loadFans(profile) }
  Component.onCompleted: if (g14) g14.loadFans(profile)

  Connections {
    target: page.g14
    function onActionFinished(action, ok) {
      if (action.indexOf("fans") === 0 || action.indexOf("tuning") === 0) page.g14.loadFans(page.profile)
    }
  }

  // ------------------------------------------------------------- mode
  Section {
    width: parent.width
    title: page.t("power.mode")
    trailing: page.auto ? page.t("power.autoNow").arg(page.t("profile." + page.profile.toLowerCase()).toUpperCase()) : ""
    foreground: page.foreground
    fontFamily: page.fontFamily

    Segmented {
      id: modeSeg
      visible: !page.auto
      width: parent.width
      options: page.profileOptions(true)
      value: page.profile
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === modeSeg
      onPicked: function(v) { page.setProfile(v) }
    }

    SettingRow {
      id: autoRow
      width: parent.width
      label: page.t("power.auto")
      detail: page.t("power.autoDetail")
      checked: page.auto
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === autoRow
      onToggled: page.toggleAuto()
    }

    PairRow {
      id: acRow
      visible: page.auto
      label: page.t("power.onAc")
      live: !page.g14.onBattery
      value: page.g14.acProfile
      segment.hasCursor: page.cursorItem === acRow.segment
      onPicked: function(v) { page.setAuto(v, page.g14.batteryProfile) }
    }

    PairRow {
      id: batteryRow
      visible: page.auto
      label: page.t("power.onBattery")
      live: page.g14.onBattery
      value: page.g14.batteryProfile
      segment.hasCursor: page.cursorItem === batteryRow.segment
      onPicked: function(v) { page.setAuto(page.g14.acProfile, v) }
    }
  }

  readonly property Item acSeg: acRow.segment
  readonly property Item batterySeg: batteryRow.segment

  component PairRow: Item {
    id: pair
    property string label: ""
    property bool live: false
    property string value: ""
    property alias segment: seg
    signal picked(string value)

    width: parent ? parent.width : 0
    height: seg.height

    Text {
      id: caption
      width: Style.space(84)
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: (pair.live ? "● " : "") + pair.label.toUpperCase()
      color: page.foreground
      opacity: pair.live ? 1 : 0.6
      font.family: page.fontFamily
      font.pixelSize: Style.font.caption
      font.bold: true
      font.letterSpacing: 0.8
    }

    Segmented {
      id: seg
      anchors.left: caption.right
      anchors.right: parent.right
      options: page.profileOptions(true)
      value: pair.value
      foreground: page.foreground
      fontFamily: page.fontFamily
      onPicked: function(v) { pair.picked(v) }
    }
  }

  // ------------------------------------------------------------- fans
  Section {
    width: parent.width
    title: page.t("power.fans")
    trailing: page.t("power.fanSpeeds")
      .arg(Model.formatRpm(page.telemetry.cpu_fan))
      .arg(Model.formatRpm(page.telemetry.gpu_fan))
    foreground: page.foreground
    fontFamily: page.fontFamily

    SettingRow {
      id: fansRow
      width: parent.width
      label: page.t("power.customFans")
      detail: page.fansCustom ? page.t("power.customFansOn").arg(page.t("profile." + page.profile.toLowerCase()))
                              : page.t("power.customFansOff")
      checked: page.fansCustom
      enabled: page.fanList.length > 0
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === fansRow
      onToggled: page.g14.run(["fans-enable", page.profile.toLowerCase(), page.fansCustom ? "false" : "true"])
    }

    Segmented {
      id: fanPicker
      visible: page.fansCustom
      width: parent.width
      options: page.fanList.map(function(f) { return { value: f.fan, label: page.t("fan." + f.fan) } })
      value: page.fanChoice
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === fanPicker
      onPicked: function(v) { page.fanChoice = v }
    }

    FanCurveEditor {
      id: curve
      visible: page.fansCustom
      width: parent.width
      points: page.currentCurve()
      liveTemp: {
        var t = page.telemetry
        var v = page.fanChoice === "gpu"
          ? (t.dgpu_temp !== null && t.dgpu_temp !== undefined ? t.dgpu_temp : t.igpu_temp)
          : t.cpu_temp
        return (v === null || v === undefined) ? NaN : Number(v)
      }
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === curve
      onEdited: function(points) {
        var next = Object.assign({}, page.drafts)
        next[page.fanChoice] = points
        page.drafts = next
        page.dirty = true
      }
    }

    Row {
      visible: page.fansCustom
      width: parent.width
      spacing: Style.space(6)

      NavButton {
        id: applyButton
        width: (parent.width - parent.spacing) / 2
        text: page.dirty ? page.t("power.applyCurve") : page.t("power.curveSaved")
        enabled: page.dirty
        foreground: page.foreground
        fontFamily: page.fontFamily
        hasCursor: page.cursorItem === applyButton
        onClicked: page.applyCurves()
      }

      NavButton {
        id: resetFansButton
        width: (parent.width - parent.spacing) / 2
        text: page.t("power.resetCurve")
        foreground: page.foreground
        fontFamily: page.fontFamily
        hasCursor: page.cursorItem === resetFansButton
        onClicked: { page.drafts = ({}); page.dirty = false; page.g14.run(["fans-reset", page.profile.toLowerCase()]) }
      }
    }
  }

  // ------------------------------------------------------------- limits
  Section {
    visible: page.limits.length > 0
    width: parent.width
    title: page.t("power.limits")
    trailing: page.tuning ? page.t("power.limitsCustom") : page.t("power.limitsStock")
    foreground: page.foreground
    fontFamily: page.fontFamily

    SettingRow {
      id: tuningRow
      width: parent.width
      label: page.t("power.customLimits")
      detail: page.t("power.customLimitsDetail").arg(page.t("profile." + page.profile.toLowerCase()))
      checked: page.tuning
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === tuningRow
      onToggled: page.g14.run(["tuning", page.tuning ? "off" : "on"])
    }

    Repeater {
      id: limitRepeater
      model: page.tuning ? page.limits : []

      ValueSlider {
        id: limitSlider
        required property var modelData
        width: parent.width
        bar: page.bar
        label: page.limitLabel(modelData.name)
        unit: Model.limitUnit(modelData.name)
        value: modelData.value
        minimum: modelData.min
        maximum: modelData.max
        defaultValue: modelData.default
        foreground: page.foreground
        fontFamily: page.fontFamily
        hasCursor: page.cursorItem === limitSlider
        onCommitted: function(v) { page.g14.run(["limit", modelData.name, String(Math.round(v))]) }
      }
    }

    NavButton {
      id: resetLimitsButton
      visible: page.tuning
      width: parent.width
      text: page.t("power.resetLimits")
      foreground: page.foreground
      fontFamily: page.fontFamily
      hasCursor: page.cursorItem === resetLimitsButton
      onClicked: page.g14.run(["limits", "reset"])
    }
  }
}
