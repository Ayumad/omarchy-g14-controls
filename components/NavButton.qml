import QtQuick
import qs.Commons
import qs.Ui

// The kit's Button, speaking the panel keyboard contract.
Button {
  id: root

  bordered: true
  fontSize: Style.font.caption
  horizontalPadding: Style.space(10)
  verticalPadding: Style.spacing.controlPaddingY
  opacity: enabled ? 1 : 0.45

  function activate() { if (root.enabled) root.clicked() }
}
