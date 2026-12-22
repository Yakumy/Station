import QtQuick
import Quickshell
import Quickshell.Io
import "Binds.js" as Binds

// Owns the keybinding conflict check and runtime application, once per
// configuration generation. `omarchy menu keybindings --print` is the conflict
// identity; `hyprctl binds -j` cannot identify Lua `code:` keys.
Item {
  id: root
  property bool started: false
  property int configGeneration: 0
  property var config: ({})
  property var persisted: ({})
  property var updateConfig: null
  property var saveState: null
  property var evalLua: null

  property int appliedGeneration: -1
  property var bindStatuses: []
  property int bindProbeGeneration: -1
  property string menuBindingsText: ""
  property bool menuBindingsOk: false
  property string hyprBindingsText: ""
  property string personalBindingsText: ""

  function invalidate() { appliedGeneration = -1 }

  function applyBinds() {
    if (!started || appliedGeneration === configGeneration || keybindings.running || hyprBindSnapshot.running) return
    bindProbeGeneration = configGeneration
    keybindings.running = true
  }

  function finishBindCheck() {
    if (bindProbeGeneration !== configGeneration) { Qt.callLater(applyBinds); return }
    var definitions = Binds.effectiveDefinitions(config.keybindings)
    var fallback = Binds.parseHypr(hyprBindingsText).concat(Binds.parseLua(personalBindingsText))
    var accepted = []
    var statuses = []
    for (var i = 0; i < definitions.length; i++) {
      var definition = definitions[i]
      var status = Binds.classify(definition.combo, { ok: menuBindingsOk, text: menuBindingsText }, fallback)
      var approved = config.approvedReplacements.indexOf(Binds.normalize(definition.combo)) !== -1
      if (status.status === "conflict" && approved) status = { status: "replacement", owners: status.owners }
      statuses.push({ combo: definition.combo, label: definition.label,
        id: definition.id, status: status.status, owners: status.owners })
      if (status.status !== "conflict") {
        var copy = Object.assign({ approved: approved }, definition)
        // Also for a shortcut moved onto one of Omarchy's defaults, or both would fire.
        if (approved || status.status === "replacement") copy.replacement = true
        accepted.push(copy)
      }
    }
    bindStatuses = statuses
    // A personal bind on one of these combos stays: classify reports it as a conflict.
    var removals = Binds.unbindOnly().filter(function(combo) {
      return Binds.classify(combo, { ok: menuBindingsOk, text: menuBindingsText }, fallback).status === "replacement"
    })
    var lua = Binds.applyLua(accepted, persisted.appliedBinds.filter(function(combo) {
      return !statuses.some(function(row) { return Binds.normalize(row.combo) === Binds.normalize(combo) && row.status === "conflict" })
    }), removals)
    evalLua(lua, function(code) {
      if (code === 0) {
        root.persisted.appliedBinds = accepted.map(function(item) { return item.combo })
        root.appliedGeneration = root.configGeneration
        root.saveState()
      }
    })
  }

  function approveBinding(combo) {
    var normalized = Binds.normalize(combo)
    if (!Binds.validCombo(normalized)) return "invalid"
    updateConfig({ approvedReplacements: config.approvedReplacements.indexOf(normalized) === -1
      ? config.approvedReplacements.concat([normalized]) : config.approvedReplacements })
    appliedGeneration = -1
    applyBinds()
    return "ok"
  }

  // { id: combo }, applied as one change; an empty combo restores the default.
  function setBindings(changes) {
    var result = Binds.edit(config.keybindings, changes)
    if (result.error) return result.error
    if (!result.changed.length) return "ok"
    updateConfig({ keybindings: result.keybindings,
      approvedReplacements: config.approvedReplacements.filter(function(value) { return result.changed.indexOf(value) === -1 }) })
    appliedGeneration = -1
    applyBinds()
    return "ok"
  }

  FileView {
    id: personalBindings
    path: Quickshell.env("HOME") + "/.config/hypr/bindings.lua"
    watchChanges: true
    printErrors: false
    onLoaded: { root.personalBindingsText = text(); root.appliedGeneration = -1; root.applyBinds() }
    onLoadFailed: root.personalBindingsText = ""
    onFileChanged: reload()
  }

  Process {
    id: keybindings
    command: Binds.menuCommand()
    property string captured: ""
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: keybindings.captured = text }
    onRunningChanged: if (running) captured = ""
    onExited: function(code) {
      root.menuBindingsText = captured
      root.menuBindingsOk = code === 0 && captured.trim() !== ""
      hyprBindSnapshot.running = true
    }
  }

  Process {
    id: hyprBindSnapshot
    command: ["hyprctl", "binds", "-j"]
    property string captured: ""
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: hyprBindSnapshot.captured = text }
    onRunningChanged: if (running) captured = ""
    onExited: { root.hyprBindingsText = captured; root.finishBindCheck() }
  }
}
