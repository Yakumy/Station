import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Binds.js" as Binds
import "." as Keys
import "../panel" as PanelUi

// The one shortcut editor, shown under a row or inside a conflict card. The draft lives
// in the tab, because a status update destroys the delegate this sits in.
Column {
  id: root
  required property var tab
  property bool capturing: false
  onCapturingChanged: if (root.tab && root.tab.setEditorCapturing) root.tab.setEditorCapturing(root, capturing)
  Component.onDestruction: if (root.tab && root.tab.setEditorCapturing) root.tab.setEditorCapturing(root, false)
  // A row of numbers or arrows changes its modifiers together and keeps its keys.
  property string fixedKeys: ""
  // Shortcuts of the row that have a key of their own, which the change leaves alone.
  property string others: ""
  spacing: tab.tokens.space2

  Flow {
    width: parent.width
    spacing: root.tab.tokens.space1
    Repeater {
      model: ["SUPER", "SHIFT", "CTRL", "ALT"]
      delegate: PanelUi.ChoiceChip {
        required property string modelData
        objectName: "modifier" + modelData
        text: modelData
        selected: !!root.tab.editingModifiers[modelData]
        onClicked: root.tab.toggleEditingModifier(modelData)
      }
    }
    Text {
      visible: root.fixedKeys !== ""
      height: Style.spacing.controlHeight
      leftPadding: root.tab.tokens.space1
      verticalAlignment: Text.AlignVCenter
      text: "+ " + root.fixedKeys
      color: Commons.Color.popups.text
      font.family: Style.font.family
      font.pixelSize: Style.font.body
      font.weight: Font.DemiBold
    }
    Keys.BindingKeyPicker {
      id: picker
      visible: root.fixedKeys === ""
      value: Binds.display(root.tab.editingKey)
      available: root.tab.active
      onCapturingChanged: root.capturing = visible && capturing
      onVisibleChanged: root.capturing = visible && capturing
      onPicked: function(key) { root.tab.editingKey = key }
    }
  }
  Text {
    objectName: "bindingEditNote"
    visible: text !== ""
    width: parent.width
    text: root.tab.editingNotice || root.others
    wrapMode: Text.WordWrap
    color: root.tab.editingNotice ? Commons.Color.urgent : Commons.Color.popups.text
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
  }
  Row {
    id: actions
    objectName: "bindingEditActions"
    // Three buttons share a Bar portrait row, so each may take a third of it.
    readonly property real buttonWidth: Math.min(Style.space(123), (root.width - spacing * 2) / 3)
    spacing: root.tab.tokens.space2
    x: root.tab.narrow ? Math.round((parent.width - width) / 2) : 0
    PanelUi.ActionButton {
      width: actions.buttonWidth
      text: "Cancel"
      onClicked: root.tab.stopEditing()
    }
    PanelUi.ActionButton {
      objectName: "bindingDefault"
      visible: root.tab.editingCustom
      width: actions.buttonWidth
      text: "Use default"
      onClicked: root.tab.restoreDefault()
    }
    PanelUi.ActionButton {
      objectName: "bindingApply"
      width: actions.buttonWidth
      text: "Apply"
      accent: Commons.Color.accent
      background: Commons.Color.accent
      foreground: Commons.Color.popups.background
      onClicked: root.tab.applyBindingEdit()
    }
  }
}
