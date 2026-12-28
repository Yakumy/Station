import QtQuick
import qs.Ui as Ui
import qs.Commons
import "Vim.js" as Vim

Ui.PanelSlider {
  id: root
  property bool vimFocusable: true
  // The shared row inset, so sliders, dropdowns and buttons line up: Style.space(8),
  // plus 0.5% of the rest, at each end. It is rounded up to a whole pixel, so both
  // ends match and the inset never shrinks. That keeps the knob inside the row,
  // including its hover enlargement, even at a small font size, where Omarchy holds
  // the knob at 14 px while the spacing shrinks.
  readonly property real rowInset: Style.space(8) + Math.ceil((parent.width - Style.space(8) * 2) * 0.005)
  x: rowInset
  width: parent.width - rowInset * 2
  height: implicitHeight
  anchors.verticalCenter: parent.verticalCenter
  function vimStep(delta, coarse) {
    if (!enabled || !(delta < 0 || delta > 0)) return
    var amount = Math.abs(Number(step)) || 0
    if (integer) {
      if (amount < 1) amount = 1
      if (coarse) amount = Math.max(amount, Vim.coarseStep(value, minimum, maximum, true))
    } else {
      if (amount <= 0) amount = 0.05
      if (coarse) amount = Vim.coarseStep(value, minimum, maximum, false)
    }
    applyVimValue(Vim.steppedValue(liveValue, delta, amount, false, minimum, maximum, integer))
  }
  function vimSetExtreme(which) {
    if (!enabled) return
    applyVimValue(Vim.extremeValue(which, minimum, maximum, integer))
  }
  function applyVimValue(next) {
    next = Math.max(minimum, Math.min(maximum, integer ? Math.round(next) : next))
    if (next === Number(liveValue)) return
    root.liveValue = next
    root.moved(next)
    root.released(next)
    root.liveValue = next
  }
}
