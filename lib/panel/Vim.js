// Pure helpers for Vim mode's cursor and slider math. QML state stays in the
// panel and its controls; these functions only answer arithmetic questions so
// Node tests can exercise the edge cases directly.

function clampIndex(index, length) {
  if (!(length > 0)) return -1
  var value = Math.round(Number(index))
  if (!isFinite(value)) value = 0
  return Math.max(0, Math.min(length - 1, value))
}

function moveIndex(index, delta, length) {
  if (!(length > 0)) return -1
  var start = index < 0 ? 0 : clampIndex(index, length)
  return clampIndex(start + Math.round(Number(delta) || 0), length)
}

function coarseStep(value, minimum, maximum, integer) {
  var span = Math.abs(Number(maximum) - Number(minimum))
  if (!(span > 0)) return integer ? 1 : 0.05
  return integer ? Math.max(1, Math.round(span / 10)) : Math.max(0.0001, span / 10)
}

function steppedValue(value, delta, step, coarse, minimum, maximum, integer) {
  var amount = coarse
    ? coarseStep(value, minimum, maximum, integer)
    : Math.abs(Number(step)) || (integer ? 1 : 0.05)
  var next = Number(value) + Math.round(Number(delta) || 0) * amount
  next = Math.max(Number(minimum), Math.min(Number(maximum), next))
  return integer ? Math.round(next) : next
}

function extremeValue(which, minimum, maximum, integer) {
  var next = which === "min" ? Number(minimum) : Number(maximum)
  return integer ? Math.round(next) : next
}

if (typeof module !== "undefined") module.exports = {
  clampIndex: clampIndex,
  moveIndex: moveIndex,
  coarseStep: coarseStep,
  steppedValue: steppedValue,
  extremeValue: extremeValue
}
