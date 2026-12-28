import QtQuick
import qs.Ui as Ui
import qs.Commons
import qs.Commons as Commons

Ui.Button {
  property bool vimFocusable: true
  function vimActivate() { if (enabled) clicked() }
  bordered: true
  foreground: Commons.Color.popups.text
  height: Style.spacing.controlHeight
}
