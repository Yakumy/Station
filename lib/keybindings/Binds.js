var MOD_ORDER = ["SUPER", "CTRL", "ALT", "SHIFT"]
var MOD_ALIASES = { CONTROL: "CTRL", MOD4: "SUPER", WIN: "SUPER" }

function keyName(value) {
  var key = String(value || "").trim().toUpperCase()
  return ({ "←": "LEFT", "→": "RIGHT", "↑": "UP", "↓": "DOWN" })[key] || key
}

function normalize(combo) {
  var parts = String(combo || "").split(/[+\s]+/).filter(Boolean).map(keyName)
  var mods = {}
  var key = ""
  for (var i = 0; i < parts.length; i++) {
    var part = MOD_ALIASES[parts[i]] || parts[i]
    if (MOD_ORDER.indexOf(part) !== -1) mods[part] = true
    else key = part
  }
  var ordered = MOD_ORDER.filter(function(mod) { return mods[mod] })
  if (key) ordered.push(key)
  return ordered.join("+")
}

// The listing translates Omarchy's own names into the user's language, and stockOwner
// knows them in English. omarchy-language answers "en" when its file is not a regular one.
function menuCommand() {
  return ["env", "OMARCHY_LANGUAGE_FILE=/dev/null", "omarchy", "menu", "keybindings", "--print"]
}

function parseMenu(text) {
  var rows = []
  String(text || "").split(/\r?\n/).forEach(function(line) {
    var split = line.split(/\s+(?:→|->)\s+/)
    if (split.length < 2) return
    var combo = normalize(split.shift())
    var description = split.join(" → ").trim()
    if (combo) rows.push({ combo: combo, description: description, source: "menu" })
  })
  return rows
}

function intentional(combo) {
  var value = normalize(combo)
  if (/^SUPER\+(?:[0-9]|CODE:1[0-9])$/.test(value)) return true
  if (/^SUPER\+ALT\+SHIFT\+(?:[0-9]|CODE:1[0-9])$/.test(value)) return true
  if (/^SUPER\+SHIFT\+(?:[0-9]|CODE:1[0-9])$/.test(value)) return true
  return ["SUPER+CTRL+LEFT", "SUPER+CTRL+RIGHT",
    "SUPER+ALT+SHIFT+LEFT", "SUPER+ALT+SHIFT+RIGHT",
    "SUPER+ALT+SHIFT+UP", "SUPER+ALT+SHIFT+DOWN",
    "SUPER+CTRL+SHIFT+LEFT", "SUPER+CTRL+SHIFT+RIGHT",
    "SUPER+CTRL+SHIFT+UP", "SUPER+CTRL+SHIFT+DOWN"].indexOf(value) !== -1
}

function identity(combo) {
  return normalize(combo).replace(/CODE:(1[0-9])$/, function(_, code) { return String((Number(code) - 9) % 10) })
}

// A number key is bound by its keycode, as Omarchy binds it. hl.unbind and the user's
// keyboard layout both tell "1" and "code:10" apart, although they are one key.
function canonical(combo) {
  var parts = normalize(combo).split("+")
  var key = parts.pop()
  if (/^[0-9]$/.test(key)) key = "code:" + (key === "0" ? 19 : Number(key) + 9)
  else key = key.replace(/^CODE:/, "code:")
  return parts.concat([key]).join(" + ")
}

function keyOf(combo) { return identity(combo).split("+").pop() }

var DISPLAY_ORDER = ["SUPER", "SHIFT", "CTRL", "ALT"]
var ARROWS = { LEFT: "←", RIGHT: "→", UP: "↑", DOWN: "↓" }

function modifiersOf(combo) {
  var parts = identity(combo).split("+")
  return DISPLAY_ORDER.filter(function(mod) { return parts.indexOf(mod) !== -1 })
}

// The combo as the panel writes it: "SUPER + 4", not "SUPER + code:13".
function display(combo) {
  var key = keyOf(combo)
  return modifiersOf(combo).concat([ARROWS[key] || key]).join(" + ")
}

function stockOwner(description) {
  return /^(Switch to workspace |Move window to workspace |Move window silently to workspace )\d+$/.test(description)
    || /^Move grouped window focus (left|right)$/.test(description)
    // Omarchy 4.5.0 binds Super+Ctrl+Shift+arrow itself. Station's version also
    // crosses stations, so it replaces the default.
    // TODO(Station 5.0.0): drop Station's shiftWindow binds and rely on Omarchy's.
    || /^Move window to (left|right|up|down) monitor$/.test(description)
    || /^Move workspace to (left|right|up|down) monitor$/.test(description)
}
function classify(combo, menuResult, fallbackConflicts) {
  var value = identity(combo)
  var rows = menuResult && menuResult.ok ? parseMenu(menuResult.text) : []
  var owners = rows.filter(function(row) {
    return identity(row.combo) === value && row.description.indexOf("Station:") !== 0
  }).map(function(row) { return row.description })
  var fallback = (fallbackConflicts || []).filter(function(row) {
    return identity(row.combo) === value && String(row.description || "").indexOf("Station:") !== 0
  })
  owners = owners.concat(fallback.map(function(row) { return row.description || "Personal binding" }))
  if (intentional(combo) && !fallback.some(function(row) { return row.source === "lua" })
      && owners.every(stockOwner)) return { status: "replacement", owners: owners }
  if (owners.length) return { status: "conflict", owners: owners }
  if (!menuResult || !menuResult.ok || !String(menuResult.text || "").trim()) return { status: "unverified", owners: [] }
  return { status: "free", owners: [] }
}

function definitions() {
  var out = []
  for (var n = 1; n <= 10; n++) {
    var key = n === 10 ? "0" : String(n)
    var code = n === 10 ? 19 : n + 9
    out.push({ id: "switch-" + n, combo: "SUPER + code:" + code, label: "Switch to station " + key,
      method: "switchStation", argument: String(n), replacement: true })
    out.push({ id: "send-" + n, combo: "SUPER + SHIFT + code:" + code, label: "Move window to station " + key,
      method: "sendToStation", argument: String(n), replacement: true })
    out.push({ id: "silent-" + n, combo: "SUPER + SHIFT + ALT + code:" + code, label: "Move window silently to station " + key,
      method: "sendSilent", argument: String(n), replacement: true })
  }
  ;["LEFT", "RIGHT", "UP", "DOWN"].forEach(function(key) {
    out.push({ id: "go-" + key.toLowerCase(), combo: "SUPER + CTRL + " + key, label: "Station " + key.toLowerCase(),
      method: "goDirection", argument: key.toLowerCase(), replacement: key === "LEFT" || key === "RIGHT" })
  })
  ;["LEFT", "RIGHT", "UP", "DOWN"].forEach(function(key) {
    out.push({ id: "shift-" + key.toLowerCase(), combo: "SUPER + SHIFT + CTRL + " + key, label: "Move window " + key.toLowerCase(),
      method: "shiftWindow", argument: key.toLowerCase(), replacement: true })
  })
  return out
}

// Omarchy binds that Station removes without replacing. Moving a whole workspace
// renumbers it into Omarchy's per-monitor block, which breaks the station map.
function unbindOnly() {
  return ["LEFT", "RIGHT", "UP", "DOWN"].map(function(key) { return "SUPER + SHIFT + ALT + " + key })
}

function effectiveDefinitions(custom) {
  custom = custom && typeof custom === "object" ? custom : {}
  return definitions().map(function(definition) {
    var copy = Object.assign({}, definition)
    if (custom[copy.id] && validCombo(custom[copy.id])) copy.combo = canonical(custom[copy.id])
    copy.defaultCombo = definition.combo
    copy.replacement = normalize(copy.combo) === normalize(copy.defaultCombo) && copy.replacement
    return copy
  })
}

// The saved shortcuts after `changes` ({ id: combo }, an empty combo for the default).
// Two Station actions on one key would both fire, so that change is refused.
// `changed` lists the combos that moved, for the caller to ask about conflicts again.
function edit(custom, changes) {
  var before = effectiveDefinitions(custom)
  var next = Object.assign({}, custom)
  var ids = Object.keys(changes || {})
  for (var i = 0; i < ids.length; i++) {
    var definition = before.find(function(row) { return row.id === ids[i] })
    var combo = String(changes[ids[i]] || "")
    if (!definition || (combo && !validCombo(combo))) return { error: "invalid" }
    if (!combo || identity(combo) === identity(definition.defaultCombo)) delete next[ids[i]]
    else next[ids[i]] = canonical(combo)
  }
  var after = effectiveDefinitions(next)
  var changed = []
  for (var j = 0; j < after.length; j++) {
    var value = identity(after[j].combo)
    if (value === identity(before[j].combo)) continue
    if (after.some(function(row, index) { return index !== j && identity(row.combo) === value })) return { error: "duplicate" }
    changed.push(normalize(after[j].combo))
  }
  return { error: "", keybindings: next, changed: changed }
}

// One row stands for several actions that share their modifiers: ten numbers or four
// arrows. `members` still follow the row; `others` were given a key of their own.
function group(rows) {
  function follows(row) { return keyOf(row.combo) === keyOf(row.defaultCombo) }
  var counts = {}, common = ""
  rows.filter(follows).forEach(function(row) {
    var mods = modifiersOf(row.combo).join(" + ")
    counts[mods] = (counts[mods] || 0) + 1
    if (!common || counts[mods] > counts[common]) common = mods
  })
  function member(row) { return follows(row) && modifiersOf(row.combo).join(" + ") === common }
  var members = rows.filter(member)
  if (!members.length) members = rows
  var others = rows.filter(function(row) { return members.indexOf(row) === -1 })
  var keys = members.map(function(row) { return keyOf(row.defaultCombo) })
  return { modifiers: common ? common.split(" + ") : modifiersOf(members[0].combo),
    keys: rows.length === 10 ? "1 … 0" : keys.map(function(key) { return ARROWS[key] || key }).join(" "),
    members: members, others: others }
}

function parseHypr(raw) {
  var parsed
  try { parsed = JSON.parse(String(raw || "")) } catch (error) { return [] }
  if (!Array.isArray(parsed)) return []
  var masks = [[64, "SUPER"], [4, "CTRL"], [8, "ALT"], [1, "SHIFT"]]
  return parsed.filter(function(item) { return item && item.key && !item.keycode }).map(function(item) {
    var parts = []
    var mask = Number(item.modmask) || 0
    masks.forEach(function(pair) { if ((mask & pair[0]) !== 0) parts.push(pair[1]) })
    parts.push(String(item.key))
    return { combo: normalize(parts.join("+")), description: String(item.description || "Hyprland binding"), source: "hyprctl" }
  })
}

// Only a bind takes a key. A lone hl.unbind frees it, so Station may use it.
function parseLua(raw) {
  var rows = []
  var pattern = /\b(?:o|hl)\.bind\s*\(\s*["']([^"']+)["']/g
  var match
  var source = String(raw || "").split(/\r?\n/).map(function(line) {
    return line.replace(/--.*$/, "")
  }).join("\n")
  while ((match = pattern.exec(source)) !== null)
    rows.push({ combo: normalize(match[1]), description: "Personal bindings.lua", source: "lua" })
  return rows
}

function validCombo(combo) {
  var normalized = normalize(combo)
  var parts = normalized.split("+")
  if (parts.length < 2) return false
  var key = parts[parts.length - 1]
  return /^[A-Z0-9_.:-]+$/.test(key) && MOD_ORDER.some(function(mod) { return parts.indexOf(mod) !== -1 })
}

function luaString(value) {
  return '"' + String(value).replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"'
}

// hl.unbind matches the modifier order a bind was registered with, so a replacement
// names every order. Missing one leaves both binds on the key, and both fire.
function spellings(combo) {
  var parts = String(combo || "").split(/\s*\+\s*/).filter(Boolean)
  var key = parts.pop()
  function orders(mods) {
    if (mods.length < 2) return [mods]
    var out = []
    mods.forEach(function(mod, index) {
      orders(mods.slice(0, index).concat(mods.slice(index + 1))).forEach(function(rest) { out.push([mod].concat(rest)) })
    })
    return out
  }
  return orders(parts).map(function(mods) { return mods.concat([key]).join(" + ") })
}

function applyLua(definitionsToApply, previouslyApplied, combosToRemove) {
  var previous = Array.isArray(previouslyApplied) ? previouslyApplied : []
  var statements = []
  var removed = {}
  function unbind(combo) {
    if (!combo || removed[combo]) return
    statements.push("hl.unbind(" + luaString(combo) + ")")
    removed[combo] = true
  }
  previous.forEach(function(combo) { unbind(String(combo || "")) })
  ;(combosToRemove || []).forEach(function(combo) { spellings(combo).forEach(unbind) })
  for (var i = 0; i < definitionsToApply.length; i++) {
    var definition = definitionsToApply[i]
    if (definition.replacement) spellings(definition.combo).forEach(unbind)
    // The user's own bind may name a number key by its digit instead of its keycode.
    if (definition.approved) spellings(definition.combo.replace(/code:1[0-9]$/, keyOf(definition.combo))).forEach(unbind)
    var command = "omarchy-shell yakumy.station " + definition.method
      + (definition.argument ? " " + definition.argument : "")
    // Match v1's direct dispatcher binding, with the plugin IPC replacing its CLI.
    statements.push("hl.bind(" + luaString(definition.combo) + ", hl.dsp.exec_cmd("
      + luaString(command) + "), { description = " + luaString("Station: " + definition.label) + " })")
  }
  return statements.join("; ")
}

if (typeof module !== "undefined") module.exports = {
  normalize: normalize, menuCommand: menuCommand, parseMenu: parseMenu, intentional: intentional,
  classify: classify, definitions: definitions, effectiveDefinitions: effectiveDefinitions,
  parseHypr: parseHypr, parseLua: parseLua, validCombo: validCombo, applyLua: applyLua,
  unbindOnly: unbindOnly, spellings: spellings, identity: identity, canonical: canonical,
  keyOf: keyOf, modifiersOf: modifiersOf, display: display, edit: edit, group: group
}
