import QtQuick
import "Binds.js" as Binds
import qs.Ui as Ui
import qs.Commons
import qs.Commons as Commons
import "." as Keys
import "../panel" as PanelUi

Column {
  id: keybindingsTab
  required property var tokens
  required property var service
  property bool active: false
  property var capturingEditors: []
  readonly property bool capturing: capturingEditors.length > 0
  function setEditorCapturing(editor, active) {
    var next = capturingEditors.filter(function(item) { return item && item !== editor })
    if (active) next.push(editor)
    capturingEditors = next
  }
  // Bar portrait: the combo and a pencil sit on the right of the label's row, and every
  // button row is centered.
  property bool narrow: false
  // One draft at a time: a whole row (its index), or one shortcut (its id).
  property int editingGroup: -1
  property string editingBindingId: ""
  property var editingModifiers: ({ SUPER: false, CTRL: false, ALT: false, SHIFT: false })
  property string editingKey: ""
  property string editingNotice: ""
  readonly property var editingIds: editingGroup >= 0 ? bindingGroups[editingGroup].ids
    : editingBindingId ? [editingBindingId] : []
  readonly property bool editingCustom: rowsFor(editingIds).some(function(row) {
    return Binds.identity(row.combo) !== Binds.identity(row.defaultCombo)
  })
  readonly property var bindingGroups: [
    { label: "Switch to station", ids: keybindingsTab.bindingIds("switch-", 10) },
    { label: "Move window to station", ids: keybindingsTab.bindingIds("send-", 10) },
    { label: "Move silently (no follow)", narrowLabel: "Move silently", ids: keybindingsTab.bindingIds("silent-", 10) },
    { label: "Station to the left", ids: ["go-left"] },
    { label: "Station to the right", ids: ["go-right"] },
    { label: "Station above", ids: ["go-up"] },
    { label: "Station below", ids: ["go-down"] },
    { label: "Move across monitors and stations", narrowLabel: "Move across monitors",
      ids: ["shift-left", "shift-right", "shift-up", "shift-down"] }
  ]

  function bindingIds(prefix, count) {
    var ids = []
    for (var i = 1; i <= count; i++) ids.push(prefix + i)
    return ids
  }

  // The current shortcut of each id, or its default until the first check has finished.
  function rowsFor(ids) {
    var statuses = service ? service.bindStatuses : []
    return Binds.definitions().filter(function(row) { return ids.indexOf(row.id) !== -1 }).map(function(row) {
      var status = statuses.find(function(item) { return item.id === row.id })
      return { id: row.id, label: row.label, defaultCombo: row.combo, combo: status ? status.combo : row.combo }
    })
  }

  function conflictsFor(ids) {
    return (service ? service.bindStatuses : []).filter(function(row) {
      return row.status === "conflict" && ids.indexOf(row.id) !== -1
    })
  }

  function setEditingModifiers(names) {
    var next = { SUPER: false, CTRL: false, ALT: false, SHIFT: false }
    names.forEach(function(name) { next[name] = true })
    editingModifiers = next
  }

  function stopEditing() {
    editingGroup = -1
    editingBindingId = ""
    editingNotice = ""
  }

  function beginBindingEdit(binding) {
    stopEditing()
    setEditingModifiers(Binds.modifiersOf(binding.combo))
    editingKey = Binds.keyOf(binding.combo)
    editingBindingId = binding.id
  }

  function beginGroupEdit(index) {
    var rows = rowsFor(bindingGroups[index].ids)
    if (rows.length === 1) return beginBindingEdit(rows[0])
    stopEditing()
    setEditingModifiers(Binds.group(rows).modifiers)
    editingKey = ""
    editingGroup = index
  }

  function toggleEditingModifier(name) {
    var next = Object.assign({}, editingModifiers)
    next[name] = !next[name]
    editingModifiers = next
    editingNotice = ""
  }

  function applyChanges(changes) {
    if (!service) return
    var result = service.setBindings(changes)
    if (result === "ok") stopEditing()
    else if (result === "duplicate") editingNotice = "Another Station shortcut already uses this key."
    else if (result === "invalid") editingNotice = "Choose a key and at least one modifier."
  }

  function applyBindingEdit() {
    var modifiers = ["SUPER", "CTRL", "ALT", "SHIFT"].filter(function(name) { return editingModifiers[name] })
    function combo(key) { return modifiers.concat([key]).join(" + ") }
    var changes = {}
    if (editingGroup >= 0) Binds.group(rowsFor(editingIds)).members.forEach(function(row) {
      changes[row.id] = combo(Binds.keyOf(row.defaultCombo))
    })
    else if (editingBindingId) changes[editingBindingId] = combo(editingKey)
    else return
    applyChanges(changes)
  }

  function restoreDefault() {
    var changes = {}
    editingIds.forEach(function(id) { changes[id] = "" })
    applyChanges(changes)
  }

  readonly property real inset: tokens.regionPadH
  spacing: 0

  Item { width: 1; height: keybindingsTab.inset }

  Repeater {
    model: keybindingsTab.bindingGroups
    delegate: Column {
      id: bindingGroup
      required property var modelData
      required property int index
      width: keybindingsTab.width - keybindingsTab.inset * 2
      x: keybindingsTab.inset
      readonly property var conflicts: keybindingsTab.conflictsFor(modelData.ids)
      readonly property var shortcuts: Binds.group(keybindingsTab.rowsFor(modelData.ids))
      readonly property bool single: modelData.ids.length === 1
      // A single shortcut in conflict is edited in its conflict card.
      readonly property bool editing: keybindingsTab.editingGroup === index
        || (single && !conflicts.length && keybindingsTab.editingBindingId === modelData.ids[0])
      readonly property bool hasSeparator: index < keybindingsTab.bindingGroups.length - 1

      Item {
        id: bindingRow
        width: parent.width
        height: Style.space(44)
        readonly property bool conflicted: bindingGroup.conflicts.length > 0
        readonly property real sideInset: keybindingsTab.tokens.space3
        Text {
          objectName: "bindingLabel"
          anchors.left: parent.left
          anchors.leftMargin: parent.sideInset
          anchors.verticalCenter: parent.verticalCenter
          width: keybindingsTab.narrow
            ? Math.max(0, comboText.x - parent.sideInset - keybindingsTab.tokens.space3)
            : parent.width * 0.36
          text: keybindingsTab.narrow && bindingGroup.modelData.narrowLabel || bindingGroup.modelData.label
          wrapMode: keybindingsTab.narrow ? Text.WordWrap : Text.NoWrap
          maximumLineCount: keybindingsTab.narrow ? 2 : 1
          elide: Text.ElideRight
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }
        readonly property string comboLabel: {
          var row = bindingGroup.shortcuts
          var others = row.others.length ? " (" + row.others.length + " changed)" : ""
          if (bindingGroup.single) return Binds.display(row.members[0].combo)
          // Keys after three modifiers leave no room for the label on a narrow line.
          var gap = keybindingsTab.narrow && row.modifiers.length > 2 ? " +\n" : " + "
          return row.modifiers.join(" + ") + gap + row.keys + others
        }
        TextMetrics {
          id: comboMetrics
          // The widest line sets the width.
          text: bindingRow.comboLabel.split("\n").reduce(function(a, b) { return a.length >= b.length ? a : b })
          font: comboText.font
        }
        Text {
          id: comboText
          objectName: "bindingCombo"
          // Narrow rows put the combo on the right and give the label what is
          // left; wide rows keep the centered value column.
          width: keybindingsTab.narrow
            ? Math.min(Math.ceil(comboMetrics.advanceWidth), parent.width * 0.62)
            : parent.width * 0.39
          x: keybindingsTab.narrow ? changeButton.x - keybindingsTab.tokens.space2 - width
            : Math.round((parent.width - width) / 2)
          anchors.verticalCenter: parent.verticalCenter
          horizontalAlignment: keybindingsTab.narrow ? Text.AlignRight : Text.AlignHCenter
          text: parent.comboLabel
          // A combo too long for its share wraps onto a second right-aligned line.
          wrapMode: keybindingsTab.narrow ? Text.WordWrap : Text.NoWrap
          maximumLineCount: keybindingsTab.narrow ? 2 : 1
          elide: Text.ElideRight
          // The combo is this row's value, so it carries the emphasis weight.
          color: keybindingsTab.narrow && parent.conflicted ? Commons.Color.urgent : Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.weight: Font.DemiBold
        }
        PanelUi.ActionButton {
          id: changeButton
          objectName: "bindingChange"
          anchors.right: parent.right
          anchors.rightMargin: parent.sideInset
          anchors.verticalCenter: parent.verticalCenter
          widthFactor: 0.5
          // Bar portrait has no room for the word next to a long combo.
          Binding on width { when: keybindingsTab.narrow; value: changeButton.height }
          text: keybindingsTab.narrow ? "" : "Change"
          iconText: keybindingsTab.narrow ? "󰏫" : ""
          tooltipText: keybindingsTab.narrow ? "Change this shortcut" : ""
          focusable: true
          accent: parent.conflicted ? Commons.Color.urgent : Commons.Color.accent
          foreground: parent.conflicted ? Commons.Color.urgent : Commons.Color.popups.text
          onClicked: {
            var open = bindingGroup.editing || (bindingGroup.single && keybindingsTab.editingBindingId === bindingGroup.modelData.ids[0])
            if (open) keybindingsTab.stopEditing()
            else keybindingsTab.beginGroupEdit(bindingGroup.index)
          }
        }
      }

      Loader {
        active: bindingGroup.editing
        visible: active
        x: keybindingsTab.tokens.space3
        width: parent.width - keybindingsTab.tokens.space3 * 2
        sourceComponent: Keys.BindingEditor {
          tab: keybindingsTab
          fixedKeys: bindingGroup.single ? "" : bindingGroup.shortcuts.keys
          others: bindingGroup.shortcuts.others.map(function(row) { return row.label + " keeps " + Binds.display(row.combo) + "." }).join(" ")
        }
      }
      Item {
        visible: bindingGroup.editing
        width: 1
        height: keybindingsTab.tokens.space2
      }

      Repeater {
        model: bindingGroup.conflicts
        delegate: Ui.BorderSurface {
          id: conflictRow
          required property var modelData
          width: bindingGroup.width
          height: conflictContent.implicitHeight + keybindingsTab.tokens.space3 * 2
          color: Commons.Color.menu.selectedBackground
          borderSpec: Border.flat(Commons.Color.urgent, Style.normalBorderWidth)
          radius: Style.cornerRadius
          Column {
            id: conflictContent
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: keybindingsTab.tokens.space3
            anchors.rightMargin: keybindingsTab.tokens.space3
            spacing: keybindingsTab.tokens.space2
            Text {
              width: parent.width
              text: Binds.display(conflictRow.modelData.combo) + " is used by " + conflictRow.modelData.owners.join(", ")
              wrapMode: Text.WordWrap
              color: Commons.Color.urgent
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
            // Two full-width choices do not fit side by side in Bar portrait,
            // so they stack, centered.
            Grid {
              objectName: "conflictChoices"
              columns: keybindingsTab.narrow ? 1 : 2
              spacing: keybindingsTab.tokens.space2
              x: keybindingsTab.narrow ? Math.round((parent.width - width) / 2) : 0
              PanelUi.ActionButton {
                text: "Pick another key"
                bordered: true
                foreground: Commons.Color.popups.text
                onClicked: keybindingsTab.beginBindingEdit(conflictRow.modelData)
              }
              PanelUi.ActionButton {
                text: "Replace and unbind it"
                accent: Commons.Color.urgent
                background: Commons.Color.urgent
                foreground: Commons.Color.popups.background
                onClicked: keybindingsTab.service.approveBinding(conflictRow.modelData.combo)
              }
            }
            Loader {
              active: keybindingsTab.editingBindingId === conflictRow.modelData.id
              visible: active
              width: parent.width
              sourceComponent: Keys.BindingEditor { tab: keybindingsTab }
            }
          }
        }
      }

      Item {
        visible: bindingGroup.hasSeparator
        width: parent.width
        height: keybindingsTab.tokens.space2
      }
      Ui.PanelSeparator {
        visible: bindingGroup.hasSeparator
        width: parent.width
        foreground: Commons.Color.popups.text
      }
    }
  }

  Item { width: 1; height: keybindingsTab.inset }
}
