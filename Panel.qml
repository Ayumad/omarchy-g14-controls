import QtQuick
import QtQuick.Controls
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "components"
import "pages"
import "Model.js" as Model

Panel {
  id: root
  moduleName: "ayumad.g14-controls"
  ipcTarget: "ayumad.g14-controls"
  manageIpc: false

  property var anchorItem: null
  property var hostWidget: null
  property var g14: hostWidget ? hostWidget.g14 : null
  property string page: "power"
  property int cursorRow: -1          // -1: the tab strip
  property bool cursorActive: false

  readonly property var pages: ["power", "graphics", "lighting", "battery", "system"]
  readonly property color fg: root.bar ? root.bar.foreground : Color.foreground
  readonly property string fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
  readonly property var status: g14 ? g14.status : ({})
  readonly property var telemetry: g14 ? g14.telemetry : ({})

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  function t(key) { return strings.t(key) }

  function currentPage() {
    switch (root.page) {
      case "graphics": return graphicsPage
      case "lighting": return lightingPage
      case "battery": return batteryPage
      case "system": return systemPage
      default: return powerPage
    }
  }

  function navItems() {
    var p = currentPage()
    return p && p.navItems ? p.navItems() : []
  }

  readonly property var cursorItem: {
    if (!root.cursorActive || root.cursorRow < 0) return null
    var items = root.navItems()
    return root.cursorRow < items.length ? items[root.cursorRow] : null
  }

  function showPage(name) {
    if (root.pages.indexOf(name) < 0) name = "power"
    if (root.page === name) return
    root.page = name
    root.cursorRow = -1
    if (scroller.contentItem) scroller.contentItem.contentY = 0
  }

  function moveCursor(dx, dy) {
    var item = root.cursorItem
    if (!root.cursorActive) {
      root.cursorActive = true
      root.cursorRow = -1
      return
    }
    if (item && item.capturesVertical && dy !== 0) {
      dy < 0 ? item.navUp() : item.navDown()
      return
    }
    if (dy !== 0) {
      var count = root.navItems().length
      root.cursorRow = Math.max(-1, Math.min(count - 1, root.cursorRow + dy))
      Qt.callLater(root.ensureCursorVisible)
      return
    }
    if (root.cursorRow < 0) {
      var i = root.pages.indexOf(root.page) + dx
      if (i >= 0 && i < root.pages.length) { root.showPage(root.pages[i]); root.cursorRow = -1 }
      return
    }
    if (item) dx < 0 ? (item.navLeft && item.navLeft()) : (item.navRight && item.navRight())
  }

  function activateCursor() {
    var item = root.cursorItem
    if (item && item.activate) item.activate()
  }

  function ensureCursorVisible() {
    var target = root.cursorItem
    var flick = scroller.contentItem
    if (!target || !flick || !("contentY" in flick)) return
    var top = target.mapToItem(pageColumn, 0, 0).y
    var bottom = top + target.height
    if (top < flick.contentY) flick.contentY = Math.max(0, top - Style.space(12))
    else if (bottom > flick.contentY + scroller.height) flick.contentY = bottom - scroller.height + Style.space(12)
  }

  function openPage(name) {
    root.showPage(name)
    root.cursorActive = false
    root.cursorRow = -1
    if (root.g14) { root.g14.refresh(); root.g14.refreshTelemetry() }
    root.controller.show()
    heroMark.restartSweep()
  }

  function open() { openPage(root.page) }
  function close() { root.controller.hide() }
  function toggle() { root.opened ? close() : open() }

  function switchPanel(direction) {
    if (root.hostWidget && root.hostWidget.bar && typeof root.hostWidget.bar.switchPanelFrom === "function")
      return root.hostWidget.bar.switchPanelFrom(root.hostWidget, direction)
    return false
  }

  onOpenedChanged: if (root.g14) root.g14.telemetryActive = root.opened

  KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root.hostWidget || root
    bar: root.bar
    open: root.opened
    centerOnBar: false
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(440))
    contentHeight: panel.fittedContentHeight(root.chromeHeight + pageColumn.implicitHeight, Style.space(760))

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      blocked: !!(lightingPage.slashDropdownOpen)
      onMoveRequested: function(dx, dy) { root.moveCursor(dx, dy) }
      onActivateRequested: root.activateCursor()
      onCloseRequested: {
        var item = root.cursorItem
        if (item && item.editing) item.editing = false
        else root.close()
      }
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Column {
        id: layout
        width: parent.width
        height: parent.height
        spacing: Style.space(14)

        // ------------------------------------------------------- hero
        Item {
          id: hero
          width: parent.width
          implicitHeight: Math.max(heroMark.height, heroText.implicitHeight)

          SlashMark {
            id: heroMark
            width: Style.space(46)
            height: Style.space(30)
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            segments: 7
            sweep: true
            level: root.g14 ? Model.profileLevel(root.g14.profile) / 3 : 0
            color: root.fg
            litColor: Color.accent
            dimOpacity: 0.18
          }

          Column {
            id: heroText
            anchors.left: heroMark.right
            anchors.leftMargin: Style.space(14)
            anchors.right: heroSource.left
            anchors.rightMargin: Style.space(10)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: Model.machineTitle(root.status.model)
              color: root.fg
              font.family: root.fontFamily
              font.pixelSize: Style.font.title
              font.bold: true
              font.letterSpacing: 2.2
              elide: Text.ElideRight
            }

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: [
                root.status.board || "",
                root.g14 ? root.t("profile." + String(root.g14.profile).toLowerCase()) + (root.g14.autoProfile ? " · " + root.t("power.autoShort") : "") : "",
                root.g14 ? root.t("gpu." + root.g14.gpuMode) + (root.g14.gpuPending ? " → " + root.t("gpu." + root.g14.gpuPending) : "") : ""
              ].filter(function(s) { return s !== "" }).join("  ·  ").toUpperCase()
              color: root.fg
              opacity: 0.55
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
              font.letterSpacing: 1.2
              elide: Text.ElideRight
            }
          }

          Text {
            id: heroSource
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: root.telemetry.on_battery === false ? "\u{f06a5}" : "\u{f0084}"
            visible: root.telemetry.on_battery !== undefined
            color: root.fg
            opacity: 0.6
            font.family: root.fontFamily
            font.pixelSize: Style.font.iconLarge

            PanelToolTip {
              visible: sourceHover.hovered
              text: root.telemetry.on_battery ? root.t("hero.onBattery") : root.t("hero.onAc")
            }
            HoverHandler { id: sourceHover }
          }
        }

        // ------------------------------------------------------- telemetry
        Row {
          id: strip
          width: parent.width
          spacing: 0
          readonly property real cell: width / 4

          Readout {
            width: strip.cell
            caption: root.t("tele.cpu")
            value: Model.formatTemp(root.telemetry.cpu_temp)
            foreground: root.fg
            fontFamily: root.fontFamily
          }
          Readout {
            width: strip.cell
            caption: root.dgpuAwake ? root.t("tele.dgpu") : root.t("tele.igpu")
            value: Model.formatTemp(root.dgpuAwake ? root.telemetry.dgpu_temp : root.telemetry.igpu_temp)
            foreground: root.fg
            fontFamily: root.fontFamily
          }
          Readout {
            width: strip.cell
            caption: root.t("tele.fans")
            value: Model.formatRpm(Math.max(Number(root.telemetry.cpu_fan) || 0, Number(root.telemetry.gpu_fan) || 0))
            detail: root.t("tele.rpm")
            foreground: root.fg
            fontFamily: root.fontFamily
          }
          Readout {
            width: strip.cell
            caption: root.telemetry.battery_status === "Charging" ? root.t("tele.charge") : root.t("tele.draw")
            value: Model.formatWatts(root.telemetry.battery_power)
            foreground: root.fg
            fontFamily: root.fontFamily
          }
        }

        // ------------------------------------------------------- tabs
        Item {
          width: parent.width
          height: tabRow.height + Style.space(2)

          Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: root.fg
            opacity: 0.12
          }

          Row {
            id: tabRow
            width: parent.width

            Repeater {
              model: root.pages

              Item {
                id: tab
                required property string modelData
                readonly property bool current: root.page === modelData
                readonly property bool cursor: root.cursorActive && root.cursorRow < 0 && current
                width: tabRow.width / root.pages.length
                height: tabLabel.implicitHeight + Style.space(14)

                Text {
                  id: tabLabel
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: root.t("tab." + tab.modelData).toUpperCase()
                  color: root.fg
                  opacity: tab.current ? 1 : (tabMouse.containsMouse ? 0.8 : 0.45)
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  font.bold: true
                  font.letterSpacing: 1.3
                  Behavior on opacity { NumberAnimation { duration: Style.duration(120) } }
                }

                Rectangle {
                  anchors.horizontalCenter: parent.horizontalCenter
                  anchors.bottom: parent.bottom
                  anchors.bottomMargin: -Style.space(2)
                  width: tab.current ? tabLabel.implicitWidth + Style.space(8) : 0
                  height: Math.max(2, Style.space(2))
                  radius: Style.cornerRadius > 0 ? height / 2 : 0
                  color: Color.accent
                  Behavior on width { NumberAnimation { duration: Style.duration(180); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }
                }

                Rectangle {
                  anchors.fill: parent
                  anchors.margins: Style.space(2)
                  visible: tab.cursor
                  color: "transparent"
                  radius: Style.cornerRadius > 0 ? Style.space(4) : 0
                  border.width: Math.max(1, Style.hoverBorderWidth)
                  border.color: Style.hoverBorderFor(root.fg, Color.accent)
                }

                MouseArea {
                  id: tabMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.showPage(tab.modelData)
                }
              }
            }
          }
        }

        // ------------------------------------------------------- pages
        ScrollView {
          id: scroller
          width: parent.width
          height: Math.max(0, layout.height - root.chromeHeight)
          clip: true
          ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
          ScrollBar.vertical.policy: pageColumn.implicitHeight > height ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff

          Column {
            id: pageColumn
            width: scroller.availableWidth - (pageColumn.implicitHeight > scroller.height ? Style.space(10) : 0)
            // Room for focus rings drawn just outside controls.
            topPadding: Style.space(4)
            bottomPadding: Style.space(4)

            PowerPage {
              id: powerPage
              visible: root.page === "power"
              width: parent.width
              g14: root.g14; strings: strings; bar: root.bar; host: root.hostWidget
              cursorItem: root.cursorItem; foreground: root.fg; fontFamily: root.fontFamily
            }
            GraphicsPage {
              id: graphicsPage
              visible: root.page === "graphics"
              width: parent.width
              g14: root.g14; strings: strings; bar: root.bar; host: root.hostWidget
              cursorItem: root.cursorItem; foreground: root.fg; fontFamily: root.fontFamily
            }
            LightingPage {
              id: lightingPage
              visible: root.page === "lighting"
              width: parent.width
              g14: root.g14; strings: strings; bar: root.bar; host: root.hostWidget
              cursorItem: root.cursorItem; foreground: root.fg; fontFamily: root.fontFamily
            }
            BatteryPage {
              id: batteryPage
              visible: root.page === "battery"
              width: parent.width
              g14: root.g14; strings: strings; bar: root.bar; host: root.hostWidget
              cursorItem: root.cursorItem; foreground: root.fg; fontFamily: root.fontFamily
            }
            SystemPage {
              id: systemPage
              visible: root.page === "system"
              width: parent.width
              g14: root.g14; strings: strings; bar: root.bar; host: root.hostWidget
              cursorItem: root.cursorItem; foreground: root.fg; fontFamily: root.fontFamily
            }
          }
        }

        // ------------------------------------------------------- status line
        Text {
          id: messageLine
          width: parent.width
          visible: text !== ""
          textFormat: Text.PlainText
          text: root.g14 ? (root.g14.lastError || (root.g14.busyAction ? root.t("status.applying") : "")) : ""
          color: root.g14 && root.g14.lastError ? Color.urgent : root.fg
          opacity: root.g14 && root.g14.lastError ? 1 : 0.55
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }
      }
    }
  }

  // Everything in the panel except the scrolling page.
  readonly property real chromeHeight: hero.height + strip.height + tabRow.height + Style.space(2)
    + (messageLine.visible ? messageLine.height + layout.spacing : 0) + layout.spacing * 3

  readonly property bool dgpuAwake: root.telemetry.dgpu_runtime === "active"
    && root.telemetry.dgpu_temp !== null && root.telemetry.dgpu_temp !== undefined
}
