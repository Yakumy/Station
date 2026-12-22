// Station manages up to four outputs. Grid.MAX_OUTPUTS and MonitorsLua.MAX_LANE match it.
var MAX_MONITORS = 4

// Hyprland 0.57 leaves the ID out for a special workspace, where 0.56 gave a negative one.
// Without one, `id < 0` and `id < 1` are both false, so such a workspace reads as -1.
function normalizeClients(clients, monitors) {
  return (clients || []).map(function(client) {
    var copy = Object.assign({}, client)
    if (typeof client.monitor === "number") {
      var monitor = (monitors || []).find(function(m) { return m.id === client.monitor })
      copy.monitor = monitor ? monitor.name : ""
    }
    if (client.workspace && typeof client.workspace.id !== "number")
      copy.workspace = Object.assign({}, client.workspace, { id: -1 })
    return copy
  })
}

function connectedIdentity(monitor) {
  if (!monitor) return ""
  var connector = String(monitor.name || "")
  var description = String(monitor.description || "").trim()
  var serial = String(monitor.serial || "").trim()
  var model = String(monitor.model || "").trim()
  if (serial) return description || [monitor.make, model, serial].filter(Boolean).join(" ")
  return (model || description || "display") + "@" + connector
}

function identities(monitors) {
  var base = []
  var counts = {}
  for (var i = 0; i < (monitors || []).length; i++) {
    var value = connectedIdentity(monitors[i])
    base.push(value)
    counts[value] = (counts[value] || 0) + 1
  }
  return base.map(function(value, index) {
    return counts[value] > 1 ? value + "@" + String(monitors[index].name || "") : value
  })
}

function assignLanes(monitors, preferences, effective) {
  var ids = identities(monitors)
  var used = {}
  var lanes = {}
  var unmanaged = []
  var nextPreferences = Object.assign({}, preferences || {})
  var i
  // A still-present monitor keeps its effective lane.
  for (i = 0; i < monitors.length; i++) {
    var connector = monitors[i].name
    var old = effective && Number(effective[connector])
    if (old >= 1 && old <= MAX_MONITORS && !used[old]) {
      lanes[connector] = old
      used[old] = true
    }
  }
  for (i = 0; i < monitors.length; i++) {
    var name = monitors[i].name
    if (lanes[name]) continue
    var preferred = Number(nextPreferences[ids[i]])
    var lane = preferred >= 1 && preferred <= MAX_MONITORS && !used[preferred] ? preferred : 0
    if (!lane) for (var candidate = 1; candidate <= MAX_MONITORS; candidate++) {
      if (!used[candidate]) { lane = candidate; break }
    }
    if (!lane) { unmanaged.push(name); continue }
    lanes[name] = lane
    used[lane] = true
    nextPreferences[ids[i]] = lane
  }
  return { lanes: lanes, preferences: nextPreferences, identities: ids, unmanaged: unmanaged }
}

function enabledNames(monitors, enabled) {
  var wanted = Array.isArray(enabled) ? enabled : []
  var connected = (monitors || []).map(function(m) { return m.name })
  var out = wanted.filter(function(name) { return connected.indexOf(name) !== -1 })
  return out.length ? out : connected
}

var AXIS = {
  ltr: { axis: "x", next: 1 }, rtl: { axis: "x", next: -1 },
  ttb: { axis: "y", next: 1 }, btt: { axis: "y", next: -1 }
}

function step(directionKey, direction) {
  var axis = AXIS[direction]
  if (!axis) return null
  var value = axis.axis === "x"
    ? { left: -1, right: 1 }[directionKey]
    : { up: -1, down: 1 }[directionKey]
  return value === undefined ? null : value * axis.next
}

function nextExisting(current, delta, existing) {
  if (delta !== 1 && delta !== -1) return null
  var sorted = (existing || []).slice().sort(function(a, b) { return a - b })
  if (delta > 0) for (var i = 0; i < sorted.length; i++) if (sorted[i] > current) return sorted[i]
  if (delta < 0) for (var j = sorted.length - 1; j >= 0; j--) if (sorted[j] < current) return sorted[j]
  return null
}

function logicalSize(monitor) {
  var scale = Number(monitor.scale) || 1
  var mode = parseMode(monitor.mode)
  var width = (mode ? mode.width : Number(monitor.width)) / scale
  var height = (mode ? mode.height : Number(monitor.height)) / scale
  if ([1, 3, 5, 7].indexOf(Number(monitor.transform)) !== -1) {
    var swap = width; width = height; height = swap
  }
  return { width: width, height: height }
}

function rectanglesOverlap(a, b) {
  return a.x < b.x + b.width && a.x + a.width > b.x
    && a.y < b.y + b.height && a.y + a.height > b.y
}

function layoutOverlaps(monitors) {
  var rects = (monitors || []).map(function(m) {
    var size = logicalSize(m)
    return { name: m.name, x: Number(m.x) || 0, y: Number(m.y) || 0, width: size.width, height: size.height }
  })
  var pairs = []
  for (var i = 0; i < rects.length; i++) for (var j = i + 1; j < rects.length; j++) {
    if (rectanglesOverlap(rects[i], rects[j])) pairs.push([rects[i].name, rects[j].name])
  }
  return pairs
}

function resizedPosition(before, after, monitors) {
  var oldSize = logicalSize(before), nextSize = logicalSize(after)
  var old = { x: Number(before.x) || 0, y: Number(before.y) || 0,
    width: oldSize.width, height: oldSize.height }
  var next = { x: old.x, y: old.y, width: nextSize.width, height: nextSize.height }
  var xAnchors = [], yAnchors = [], contacts = [], epsilon = 0.01
  var others = (monitors || []).filter(function(monitor) { return monitor.name !== before.name })
  others.forEach(function(monitor) {
    var size = logicalSize(monitor)
    var other = { x: Number(monitor.x) || 0, y: Number(monitor.y) || 0,
      width: size.width, height: size.height }
    var verticalSpan = Math.min(old.y + old.height, other.y + other.height) - Math.max(old.y, other.y)
    var horizontalSpan = Math.min(old.x + old.width, other.x + other.width) - Math.max(old.x, other.x)
    if (verticalSpan > 0) {
      if (Math.abs(old.x + old.width - other.x) <= epsilon) {
        xAnchors.push({ value: other.x - next.width, span: verticalSpan })
        contacts.push({ side: "left", other: other })
      }
      if (Math.abs(old.x - other.x - other.width) <= epsilon) {
        xAnchors.push({ value: other.x + other.width, span: verticalSpan })
        contacts.push({ side: "right", other: other })
      }
    }
    if (horizontalSpan > 0) {
      if (Math.abs(old.y + old.height - other.y) <= epsilon) {
        yAnchors.push({ value: other.y - next.height, span: horizontalSpan })
        contacts.push({ side: "above", other: other })
      }
      if (Math.abs(old.y - other.y - other.height) <= epsilon) {
        yAnchors.push({ value: other.y + other.height, span: horizontalSpan })
        contacts.push({ side: "below", other: other })
      }
    }
  })
  function strongest(anchors, current) {
    anchors.sort(function(a, b) { return b.span - a.span || Math.abs(a.value - current) - Math.abs(b.value - current) })
    return anchors.length ? anchors[0].value : current
  }
  next.x = strongest(xAnchors, next.x)
  next.y = strongest(yAnchors, next.y)

  var rects = others.map(function(monitor) {
    var size = logicalSize(monitor)
    return { x: Number(monitor.x) || 0, y: Number(monitor.y) || 0,
      width: size.width, height: size.height }
  })
  function integerPosition(candidate) {
    var xs = [Math.floor(candidate.x) - 1, Math.floor(candidate.x), Math.ceil(candidate.x), Math.ceil(candidate.x) + 1]
    var ys = [Math.floor(candidate.y) - 1, Math.floor(candidate.y), Math.ceil(candidate.y), Math.ceil(candidate.y) + 1]
    var best = null, score = Infinity
    xs.forEach(function(x) { ys.forEach(function(y) {
      var integer = { x: x, y: y, width: candidate.width, height: candidate.height }
      if (rects.some(function(other) { return rectanglesOverlap(integer, other) })) return
      var distance = Math.pow(x - candidate.x, 2) + Math.pow(y - candidate.y, 2)
      if (distance < score) { score = distance; best = integer }
    }) })
    return best ? { x: best.x, y: best.y }
      : { x: Math.round(candidate.x), y: Math.round(candidate.y) }
  }
  if (!rects.some(function(other) { return rectanglesOverlap(next, other) }))
    return integerPosition(next)

  // A display can be enclosed by two neighbors, so resolving one collision at
  // a time may oscillate. Search the bounded set of neighbor edges instead and
  // prefer a collision-free placement that retains the most old attachments.
  var xs = [old.x, next.x], ys = [old.y, next.y]
  rects.forEach(function(other) {
    xs.push(other.x - next.width, other.x, other.x + other.width - next.width, other.x + other.width)
    ys.push(other.y - next.height, other.y, other.y + other.height - next.height, other.y + other.height)
  })
  function unique(values) {
    return values.filter(function(value, index) { return values.indexOf(value) === index })
  }
  function span(a1, a2, b1, b2) { return Math.min(a2, b2) - Math.max(a1, b1) }
  // True when `other` lies against that side: "left" means the candidate is left of it.
  function meets(candidate, other, side) {
    if (side === "left" || side === "right") {
      var gapX = side === "left" ? candidate.x + candidate.width - other.x : candidate.x - other.x - other.width
      return Math.abs(gapX) <= epsilon
        && span(candidate.y, candidate.y + candidate.height, other.y, other.y + other.height) > 0
    }
    var gapY = side === "above" ? candidate.y + candidate.height - other.y : candidate.y - other.y - other.height
    return Math.abs(gapY) <= epsilon
      && span(candidate.x, candidate.x + candidate.width, other.x, other.x + other.width) > 0
  }
  function touches(candidate, sides) {
    return rects.some(function(other) {
      return sides.some(function(side) { return meets(candidate, other, side) })
    })
  }
  var besides = ["left", "right"], stacked = ["above", "below"]
  function contactOn(sides) {
    return contacts.some(function(contact) { return sides.indexOf(contact.side) !== -1 })
  }
  var wantsX = contactOn(besides), wantsY = contactOn(stacked)
  var best = null, bestScore = Infinity
  unique(xs).forEach(function(x) { unique(ys).forEach(function(y) {
    var candidate = { x: x, y: y, width: next.width, height: next.height }
    if (rects.some(function(other) { return rectanglesOverlap(candidate, other) })) return
    var retained = contacts.filter(function(contact) { return meets(candidate, contact.other, contact.side) }).length
    var touchesX = touches(candidate, besides), touchesY = touches(candidate, stacked)
    var attached = touchesX || touchesY
    var sameAxis = (!wantsX || touchesX) && (!wantsY || touchesY)
    var score = (contacts.length - retained) * 1000000000 + (attached ? 0 : 100000000)
      + (sameAxis ? 0 : 50000000)
      + Math.pow(x - old.x, 2) + Math.pow(y - old.y, 2)
    if (score < bestScore) { bestScore = score; best = candidate }
  }) })
  if (best) {
    next.x = best.x
    next.y = best.y
  }
  return integerPosition(next)
}

function nearestSnap(value, candidates, threshold) {
  var best = value, distance = Number(threshold)
  for (var i = 0; i < candidates.length; i++) {
    var nextDistance = Math.abs(value - candidates[i])
    if (nextDistance <= distance) { distance = nextDistance; best = candidates[i] }
  }
  return best
}

function snapPosition(display, x, y, displays, threshold) {
  var size = logicalSize(display)
  var xEdges = [], yEdges = [], xAlignments = [], yAlignments = []
  for (var i = 0; i < (displays || []).length; i++) {
    var other = displays[i]
    if (other.name === display.name) continue
    var otherSize = logicalSize(other)
    var ox = Number(other.x) || 0, oy = Number(other.y) || 0
    xEdges.push(ox + otherSize.width, ox - size.width)
    yEdges.push(oy + otherSize.height, oy - size.height)
    xAlignments.push(ox, ox + otherSize.width - size.width)
    yAlignments.push(oy, oy + otherSize.height - size.height)
  }
  var gridX = Math.round(Number(x) / 10) * 10
  var gridY = Math.round(Number(y) / 10) * 10
  var distance = threshold === undefined ? 20 : threshold
  var alignmentDistance = Math.min(20, distance)
  var edgeX = nearestSnap(gridX, xEdges, distance)
  var edgeY = nearestSnap(gridY, yEdges, distance)
  return { x: nearestSnap(edgeX, xAlignments, alignmentDistance),
    y: nearestSnap(edgeY, yAlignments, alignmentDistance) }
}

function monitorCenter(monitor) {
  var size = logicalSize(monitor)
  return { x: Number(monitor.x) + size.width / 2, y: Number(monitor.y) + size.height / 2 }
}

function neighborMonitor(currentName, direction, monitors, managedNames) {
  var allowed = managedNames || (monitors || []).map(function(m) { return m.name })
  var current = (monitors || []).find(function(m) { return m.name === currentName })
  if (!current) return null
  var origin = monitorCenter(current)
  var originSize = logicalSize(current)
  var horizontal = direction === "left" || direction === "right"
  var best = null
  var bestScore = Infinity
  for (var i = 0; i < monitors.length; i++) {
    var candidate = monitors[i]
    if (candidate.name === currentName || allowed.indexOf(candidate.name) === -1) continue
    // Different heights or rotations do not make side-by-side outputs up/down
    // neighbors. Require a shared span perpendicular to the requested move.
    var size = logicalSize(candidate)
    var overlap = horizontal
      ? Math.min(current.y + originSize.height, candidate.y + size.height) - Math.max(current.y, candidate.y)
      : Math.min(current.x + originSize.width, candidate.x + size.width) - Math.max(current.x, candidate.x)
    if (overlap <= 0) continue
    var center = monitorCenter(candidate)
    var dx = center.x - origin.x
    var dy = center.y - origin.y
    var forward = direction === "left" ? -dx : direction === "right" ? dx
      : direction === "up" ? -dy : dy
    if (forward <= 0) continue
    var cross = direction === "left" || direction === "right" ? Math.abs(dy) : Math.abs(dx)
    var score = forward + cross * 2
    if (score < bestScore) { bestScore = score; best = candidate.name }
  }
  return best
}

function edgeMonitor(direction, monitors, managedNames) {
  var allowed = managedNames || (monitors || []).map(function(m) { return m.name })
  var candidates = (monitors || []).filter(function(m) { return allowed.indexOf(m.name) !== -1 })
  if (!candidates.length) return null
  var axis = direction === "left" || direction === "right" ? "x" : "y"
  var ascending = direction === "left" || direction === "up"
  candidates.sort(function(a, b) {
    var av = monitorCenter(a)[axis], bv = monitorCenter(b)[axis]
    return ascending ? av - bv : bv - av
  })
  return candidates[0].name
}

// v1: preserve the physical display when crossing stations perpendicular to
// the display arrangement; wrap to the opposite edge when moving along it.
function boundaryMonitor(currentName, direction, monitors, managedNames) {
  var centers = monitors.filter(function(m) { return managedNames.indexOf(m.name) !== -1 }).map(monitorCenter)
  if (centers.length < 2) return currentName
  var xs = centers.map(function(c) { return c.x })
  var ys = centers.map(function(c) { return c.y })
  var horizontal = Math.max.apply(null, xs) - Math.min.apply(null, xs)
    > Math.max.apply(null, ys) - Math.min.apply(null, ys)
  var movingHorizontally = direction === "left" || direction === "right"
  if (horizontal !== movingHorizontally) return currentName
  return edgeMonitor({ left: "right", right: "left", up: "down", down: "up" }[direction], monitors, managedNames)
}

function windowChanged(before, after) {
  if (!before || !after) return false
  if (Number(before.workspace.id) !== Number(after.workspace.id) || before.monitor !== after.monitor) return true
  return ["at", "size"].some(function(key) {
    return Array.isArray(before[key]) && Array.isArray(after[key])
      && (before[key][0] !== after[key][0] || before[key][1] !== after[key][1])
  })
}

function parseMode(mode) {
  var match = String(mode || "").match(/^(\d+)x(\d+)@(\d+(?:\.\d+)?)Hz$/)
  return match ? { width: Number(match[1]), height: Number(match[2]), refresh: Number(match[3]), exact: String(mode) } : null
}

function currentMode(monitor) {
  var modes = (monitor.availableModes || []).map(parseMode).filter(Boolean)
  var best = null, distance = Infinity
  for (var i = 0; i < modes.length; i++) {
    var mode = modes[i]
    if (mode.width !== Number(monitor.width) || mode.height !== Number(monitor.height)) continue
    var candidateDistance = Math.abs(mode.refresh - Number(monitor.refreshRate))
    if (candidateDistance < distance) { distance = candidateDistance; best = mode.exact }
  }
  return best || String((monitor.availableModes || [])[0] || "")
}

// Omarchy's display panel choices: a line per physical monitor, its mode first and its
// identity last. The identity is the monitor's description.
function panelModes(text) {
  var modes = {}
  String(text || "").split("\n").forEach(function(line) {
    var fields = line.split("\t")
    if (fields.length >= 4 && fields[0]) modes[fields[fields.length - 1]] = fields[0]
  })
  return modes
}

// A mode setting of the user's own that can explain a monitor running at `mode`: the same
// resolution, or a word like "highrr" that lets Hyprland pick one.
function personalMode(source, mode) {
  var size = mode.width + "x" + mode.height
  var pattern = /\bmode\s*=\s*["']([^"']+)["']/g, match
  var lua = String(source || "").replace(/--.*$/gm, "")
  while ((match = pattern.exec(lua)) !== null)
    if (match[1].split("@")[0] === size || (!/^\d/.test(match[1]) && match[1] !== "preferred")) return true
  return false
}

// The mode to save for a display whose mode the user did not edit. Hyprland can drop a
// monitor to a smaller mode for a moment, as when a dock is plugged in. Saving that would
// make it permanent, so a smaller mode than the configured one counts only when a setting
// names it. `sources`: { panel, saved, personal } are Omarchy's choice, Station's block
// and the user's own Lua. An internal panel with no setting belongs at its native mode.
function configuredMode(display, sources) {
  var live = parseMode(display.mode)
  var available = display.availableModes || []
  if (!live) return display.mode
  var known = [sources.panel, sources.saved].map(function(value) {
    var exact = String(value || "").replace(/(?:Hz)?$/, "Hz")
    if (available.indexOf(exact) !== -1) return parseMode(exact)
    return parseMode(modeForResolution(available, String(value || "").split("@")[0], display.mode))
  }).filter(Boolean)
  if (!known.length && /^(eDP|LVDS|DSI)-/.test(display.name)) known = [parseMode(available[0])].filter(Boolean)
  function sameSize(mode) { return mode.width === live.width && mode.height === live.height }
  if (!known.length || known.some(sameSize) || personalMode(sources.personal, live)
      || live.width * live.height >= known[0].width * known[0].height) return display.mode
  return known[0].exact
}

// Hyprland reports a 10-bit output's format as XRGB2101010 or one of its siblings.
function bitDepth(monitor) {
  return /2101010$/.test(String(monitor && monitor.currentFormat || "")) ? 10 : 8
}

function modeChoices(availableModes) {
  var seen = {}, choices = []
  for (var i = 0; i < (availableModes || []).length; i++) {
    var parsed = parseMode(availableModes[i])
    if (!parsed) continue
    var label = parsed.width + "x" + parsed.height + " · " + parsed.refresh + " Hz"
    if (seen[label]) continue
    seen[label] = true
    choices.push({ label: label, exact: parsed.exact, width: parsed.width,
      height: parsed.height, refresh: parsed.refresh })
  }
  return choices
}

function resolutionChoices(availableModes) {
  var seen = {}, out = []
  modeChoices(availableModes).forEach(function(mode) {
    var value = mode.width + "x" + mode.height
    if (!seen[value]) { seen[value] = true; out.push({ value: value, label: value }) }
  })
  return out
}

function refreshChoices(availableModes, resolution) {
  var seen = {}, out = []
  modeChoices(availableModes).forEach(function(mode) {
    if (mode.width + "x" + mode.height !== resolution) return
    var label = mode.refresh + " Hz"
    if (!seen[mode.exact]) { seen[mode.exact] = true; out.push({ value: mode.exact, label: label }) }
  })
  return out
}

function modeForResolution(availableModes, resolution, currentModeValue) {
  var current = parseMode(currentModeValue)
  var choices = refreshChoices(availableModes, resolution)
  if (!choices.length) return ""
  if (!current) return choices[0].value
  choices.sort(function(a, b) {
    return Math.abs(parseMode(a.value).refresh - current.refresh) - Math.abs(parseMode(b.value).refresh - current.refresh)
  })
  return choices[0].value
}

if (typeof module !== "undefined") module.exports = {
  MAX_MONITORS: MAX_MONITORS, normalizeClients: normalizeClients,
  connectedIdentity: connectedIdentity,
  identities: identities, assignLanes: assignLanes, enabledNames: enabledNames,
  step: step,
  nextExisting: nextExisting, logicalSize: logicalSize,
  rectanglesOverlap: rectanglesOverlap, layoutOverlaps: layoutOverlaps,
  resizedPosition: resizedPosition, snapPosition: snapPosition,
  neighborMonitor: neighborMonitor, edgeMonitor: edgeMonitor,
  boundaryMonitor: boundaryMonitor, windowChanged: windowChanged,
  parseMode: parseMode, currentMode: currentMode, panelModes: panelModes, configuredMode: configuredMode, bitDepth: bitDepth, modeChoices: modeChoices,
  resolutionChoices: resolutionChoices, refreshChoices: refreshChoices,
  modeForResolution: modeForResolution
}

// Effective compositor state, never a saved request. DPMS off is not disabled.
function observedOptions(monitors) {
  var active = (monitors || []).filter(function(m) { return !m.disabled })
  var sources = active.filter(function(m) { return !isMirror(m) })
  if (!sources.length) return null
  var mirrored = active.length !== sources.length
  return { enabled: active.map(function(m) { return m.name }),
    mode: mirrored && sources.length === 1 ? "mirror" : sources.length === 1 && monitors.length > 1 ? "single" : "extend",
    singleTarget: sources.length === 1 ? sources[0].name : "",
    mirrorSource: mirrored && sources.length === 1 ? sources[0].name : "" }
}
function isMirror(monitor) {
  var value = monitor.mirrorOf
  return value !== undefined && value !== null && value !== "" && value !== "none" && value !== -1 && value !== "-1"
}
if (typeof module !== "undefined") {
  module.exports.observedOptions = observedOptions
  module.exports.isMirror = isMirror
}
