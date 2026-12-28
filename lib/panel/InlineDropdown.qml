import QtQuick
import QtQuick.Controls
import qs.Commons
import qs.Commons as Commons

// Compact, borderless trigger for the layout card and top toolbar. The menu
// itself uses the host's popup/selection tokens, like Ui.Dropdown.
Item {
  id: root
  property bool vimFocusable: true
  property string prefix: ""
  property string value: ""
  property var options: []
  property color foreground: Commons.Color.popups.text
  property int fontSize: Style.font.body
  property real popupMinWidth: Style.space(100)
  property bool popupAlignRight: false
  readonly property bool popupOpen: menu.opened
  signal changed(string value)
  // Every pick, the current value included. `changed` is only for a new value.
  signal picked(string value)

  function open() { if (!menu.opened) menu.open() }
  function vimActivate() { if (enabled) menu.opened ? menu.close() : menu.open() }
  function vimStep(delta, coarse) {
    if (!enabled || !options.length || !(delta < 0 || delta > 0)) return
    var current = -1
    for (var i = 0; i < options.length; i++)
      if (optionValue(options[i]) === value) current = i
    var target = current
    var remaining = coarse ? Math.max(1, Math.round(options.length / 5)) : 1
    if (target < 0) {
      target = delta > 0 ? -1 : options.length
      while (target + (delta > 0 ? 1 : -1) >= 0 && target + (delta > 0 ? 1 : -1) < options.length) {
        target += delta > 0 ? 1 : -1
        if (optionEnabled(options[target])) break
      }
      if (target < 0 || target >= options.length || !optionEnabled(options[target])) return
    } else {
      while (remaining > 0) {
        var candidate = target + (delta > 0 ? 1 : -1)
        while (candidate >= 0 && candidate < options.length && !optionEnabled(options[candidate]))
          candidate += delta > 0 ? 1 : -1
        if (candidate < 0 || candidate >= options.length) break
        target = candidate
        remaining--
      }
    }
    if (target === current) return
    var next = optionValue(options[target])
    var previous = root.value
    root.value = next
    root.picked(next)
    if (next !== previous) root.changed(next)
  }

  function optionValue(option) { return String(option && typeof option === "object" ? option.value : option) }
  function optionLabel(option) { return String(option && typeof option === "object" ? option.label : option) }
  // An option with `enabled: false` is shown dimmed and cannot be picked.
  function optionEnabled(option) { return !(option && typeof option === "object" && option.enabled === false) }
  function currentLabel() {
    for (var i = 0; i < options.length; i++)
      if (optionValue(options[i]) === value) return optionLabel(options[i])
    return value
  }

  implicitWidth: label.implicitWidth + arrow.implicitWidth + Style.spacing.md
  implicitHeight: Math.max(label.implicitHeight, arrow.implicitHeight) + Style.spacing.sm

  Row {
    anchors.centerIn: parent
    spacing: Style.spacing.md
    Text {
      id: label
      text: root.prefix + root.currentLabel()
      color: root.foreground
      font.family: Style.font.family
      font.pixelSize: root.fontSize
      elide: Text.ElideRight
    }
    Text {
      id: arrow
      text: "󰅀"
      color: Qt.darker(root.foreground, 1.4)
      font.family: Style.font.family
      font.pixelSize: root.fontSize
    }
  }

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: menu.opened ? menu.close() : menu.open()
  }

  Popup {
    id: menu
    x: root.popupAlignRight ? root.width - width : 0
    y: root.height + Style.spacing.xxs
    width: Math.max(root.width, root.popupMinWidth)
    implicitHeight: Math.min(root.options.length, 8) * Style.spacing.popupRowHeight
      + Style.spacing.hairline * 2
    padding: Style.spacing.hairline
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    background: Rectangle {
      color: Commons.Color.menu.background
      border.color: Commons.Color.menu.border
      border.width: Style.normalBorderWidth
      radius: Style.cornerRadius
    }
    contentItem: ListView {
      id: choices
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      model: root.options
      currentIndex: -1
      property double pendingGAt: 0
      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) { menu.close(); event.accepted = true }
        else if (event.key === Qt.Key_Down || event.text === "j") {
          currentIndex = Math.min(count - 1, currentIndex + 1); event.accepted = true
        } else if (event.key === Qt.Key_Up || event.text === "k") {
          currentIndex = Math.max(0, currentIndex - 1); event.accepted = true
        } else if (event.text === "g") {
          if (Date.now() - pendingGAt < 500) { currentIndex = 0; pendingGAt = 0 }
          else pendingGAt = Date.now()
          event.accepted = true
        } else if (event.text === "G") {
          currentIndex = Math.max(0, count - 1); event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
          if (currentIndex >= 0) choose(currentIndex)
          event.accepted = true
        }
      }
      function choose(index) {
        if (!root.optionEnabled(root.options[index])) return
        var next = root.optionValue(root.options[index])
        menu.close()
        root.picked(next)
        if (next !== root.value) root.changed(next)
      }
      delegate: Rectangle {
        required property var modelData
        required property int index
        width: choices.width
        height: Style.spacing.popupRowHeight
        color: index === choices.currentIndex ? Commons.Color.menu.selectedBackground : Commons.Color.menu.background
        Text {
          opacity: root.optionEnabled(modelData) ? 1 : 0.6
          anchors.left: parent.left
          anchors.leftMargin: Style.spacing.controlPaddingX
          anchors.right: parent.right
          anchors.rightMargin: Style.spacing.controlPaddingX
          anchors.verticalCenter: parent.verticalCenter
          text: root.optionLabel(modelData)
          color: index === choices.currentIndex ? Commons.Color.menu.selectedText : Commons.Color.menu.text
          font.family: Style.font.family
          font.pixelSize: root.fontSize
          elide: Text.ElideRight
        }
        MouseArea {
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: root.optionEnabled(modelData) ? Qt.PointingHandCursor : Qt.ArrowCursor
          onEntered: choices.currentIndex = index
          onClicked: choices.choose(index)
        }
      }
    }
    onOpened: {
      for (var i = 0; i < root.options.length; i++)
        if (root.optionValue(root.options[i]) === root.value) { choices.currentIndex = i; break }
      choices.forceActiveFocus()
    }
  }
}
