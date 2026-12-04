import QtQuick
import qs.Commons
import qs.Ui

// A row of equal-width options, one of them selected. Options are strings or
// { value, label, icon, tooltip, disabled } objects.
//
// Panel keyboard contract (shared by every control in components/):
//   hasCursor     the panel cursor is on this control
//   navLeft/Right move within the control; return true when consumed
//   activate()    Enter / Space
Item {
  id: root

  property var options: []
  property string value: ""
  property color foreground: Color.foreground
  property string fontFamily: Style.font.family
  property real fontSize: Style.font.bodySmall
  property bool iconOnly: false
  property bool hasCursor: false
  property bool enabled: true
  property int cursorIndex: -1
  property real cellHeight: Style.spacing.controlHeight + Style.space(4)

  signal picked(string value)

  implicitWidth: Style.space(300)
  implicitHeight: cellHeight

  function optionValue(o) { return (o && typeof o === "object") ? String(o.value) : String(o) }
  function optionLabel(o) { return (o && typeof o === "object" && o.label !== undefined) ? String(o.label) : String(o) }
  function optionIcon(o) { return (o && typeof o === "object" && o.icon) ? String(o.icon) : "" }
  function optionTooltip(o) { return (o && typeof o === "object" && o.tooltip) ? String(o.tooltip) : "" }
  function optionDisabled(o) { return !!(o && typeof o === "object" && o.disabled) }

  function selectedIndex() {
    for (var i = 0; i < options.length; i++)
      if (optionValue(options[i]) === value) return i
    return -1
  }

  onHasCursorChanged: if (hasCursor) {
    var i = selectedIndex()
    cursorIndex = i >= 0 ? i : 0
  }

  function navLeft() {
    if (cursorIndex <= 0) return false
    cursorIndex -= 1
    return true
  }

  function navRight() {
    if (cursorIndex >= options.length - 1) return false
    cursorIndex += 1
    return true
  }

  function activate() {
    if (!root.enabled || cursorIndex < 0 || cursorIndex >= options.length) return
    if (optionDisabled(options[cursorIndex])) return
    root.picked(optionValue(options[cursorIndex]))
  }

  Row {
    id: row
    anchors.fill: parent
    spacing: Style.space(4)

    Repeater {
      model: root.options

      Button {
        required property var modelData
        required property int index
        width: (row.width - row.spacing * Math.max(0, root.options.length - 1)) / Math.max(1, root.options.length)
        height: row.height
        text: root.iconOnly ? "" : root.optionLabel(modelData)
        iconText: root.optionIcon(modelData)
        iconSize: root.iconOnly ? Style.font.icon : Style.font.bodySmall
        tooltipText: root.optionTooltip(modelData)
        fontSize: root.fontSize
        foreground: root.foreground
        fontFamily: root.fontFamily
        horizontalPadding: Style.space(6)
        verticalPadding: Style.spacing.controlPaddingY
        bordered: true
        enabled: root.enabled && !root.optionDisabled(modelData)
        opacity: enabled ? 1 : 0.4
        selected: root.optionValue(modelData) === root.value
        hasCursor: root.hasCursor && root.cursorIndex === index
        onClicked: root.picked(root.optionValue(modelData))
        onHovered: function(h) { if (h && root.hasCursor) root.cursorIndex = index }
      }
    }
  }
}
