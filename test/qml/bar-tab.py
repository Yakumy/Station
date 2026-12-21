"""Render the production Bar tab with real Omarchy UI tokens in isolation."""
from pathlib import Path
import os
import subprocess
import sys
import tempfile

repo = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(repo / "test/helpers"))
import wayland  # noqa: E402

wayland.require("Bar-tab render check")

output = Path(sys.argv[1] if len(sys.argv) > 1 else tempfile.mkdtemp(prefix="station-bar-tab-render-"))
output.mkdir(parents=True, exist_ok=True)
with tempfile.TemporaryDirectory(prefix="station-bar-tab-probe-") as directory:
    root = Path(directory)
    for name in ("Commons", "Ui"):
        (root / name).symlink_to(Path("/usr/share/omarchy/shell") / name, target_is_directory=True)
    (root / "Station").symlink_to(repo / "lib", target_is_directory=True)
    qml = r'''import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "Station/bars" as Bars
ShellRoot {
  Item {
    id: fakeService
    property var displayDraft: [
      {name: "eDP-1", width: 1920, height: 1080, x: 0, y: 1080, scale: 1, transform: 0, enabled: true},
      {name: "HDMI-A-2", width: 1920, height: 1200, x: 0, y: -120, scale: 1, transform: 0, enabled: true},
      {name: "DP-3", width: 2560, height: 1440, x: 1920, y: 0, scale: 1, transform: 0, enabled: false}]
    function displayEnabled(name) { return name !== "DP-3" }
    function monitorBar(name) {
      if (name === "eDP-1") return {enabled: true, position: "bottom", width: 48, height: 72, background: "blur", style: "pill", contentSize: 18}
      if (name === "HDMI-A-2") return {enabled: true, position: "left", width: 100, height: 0, background: "solid", style: "default", contentSize: 0}
      return {enabled: false, position: "right", width: 100, height: 0, background: "transparent", style: "default", contentSize: 0}
    }
    function monitorBarMinimum(name) { return name === "eDP-1" ? 58 : 1 }
    function monitorBarMaximumHeight(name) { return name === "HDMI-A-2" ? 60 : 54 }
    function monitorBarMaximumContent(name) { return 24 }
    property bool refuseBar: false
    property string hostBar: ""
    property string hostedBarPosition: "right"
    property bool barChoicePending: true
    property var barOptions: [{id: "", name: "Station", enabled: true}, {id: "omarchy.bar", name: "Omarchy", enabled: true},
      {id: "me.bar", name: "Me", enabled: true}, {id: "big.bar", name: "Big (has a service)", enabled: false}]
    property var picks: []
    property var hostedPicks: []
    function setHostBar(id) { picks = picks.concat([id]); barChoicePending = false; return "ok" }
    function setHostedBarPosition(position) { hostedPicks = hostedPicks.concat([position]); return "ok" }
    function setMonitorBarEnabled() { return refuseBar ? "last-bar" : "ok" }
    function setMonitorBarPosition() { return "ok" }
    function setMonitorBarWidth() { return "ok" }
    function setMonitorBarHeight() { return "ok" }
    function setMonitorBarBackground() { return "ok" }
    function setMonitorBarStyle() { return "ok" }
    function setMonitorBarContentSize() { return "ok" }
  }
  Item {
    id: panel
    property var service: fakeService
    property var selectedDisplay: fakeService.displayDraft[0]
    property var bar: null
    property real regionPadH: Style.space(24)
    property real space1: Style.space(4)
    property real space2: Style.space(8)
    property real space3: Style.space(12)
    property real space4: Style.space(16)
    property real space6: Style.space(24)
    property real disabledOpacity: 0.6
    property color textPrimary: Commons.Color.popups.text
    property color textDim: Qt.darker(Commons.Color.popups.text, 1.4)
    function selectDisplay(name) {
      for (var i = 0; i < fakeService.displayDraft.length; i++)
        if (fakeService.displayDraft[i].name === name) selectedDisplay = fakeService.displayDraft[i]
    }
  }
  FloatingWindow {
    implicitWidth: Style.space(996)
    implicitHeight: tab.implicitHeight
    color: Commons.Color.popups.background
    visible: true
    Rectangle {
      id: capture
      anchors.fill: parent
      color: Commons.Color.popups.background
      Bars.BarTab { id: tab; width: Style.space(996); tokens: panel; service: panel.service; selectedDisplay: panel.selectedDisplay; bar: panel.bar; selectDisplay: function(name) { panel.selectDisplay(name) } }
    }
  }
  function findObject(node, name) {
    if (!node) return null
    if (node.objectName === name) return node
    var children = node.children || []
    for (var i = 0; i < children.length; i++) {
      var found = findObject(children[i], name)
      if (found) return found
    }
    return null
  }
  Timer {
    interval: 100; running: true
    onTriggered: {
      var dropdown = findObject(tab, "barHostDropdown")
      var prompt = findObject(tab, "barLayoutPrompt")
      var labels = dropdown ? dropdown.options.map(function(option) { return option.value + "=" + option.enabled }).join(",") : ""
      if (dropdown && dropdown.popupOpen && prompt.text === "WHICH BAR WERE YOU USING?"
          && labels === "=true,omarchy.bar=true,me.bar=true,big.bar=false" && dropdown.value === "")
        console.log("BAR_HOST_QUESTION_OK")
      else console.log("BAR_HOST_QUESTION_BAD:" + (dropdown && dropdown.popupOpen) + ":" + (prompt && prompt.text) + ":" + labels)
      // Picking the bar already shown still answers.
      dropdown.picked("")
      Qt.callLater(function() {
        var heading = findObject(tab, "barControlsHeading")
        var answered = fakeService.picks.join(",") === "" && fakeService.picks.length === 1
          && prompt.text === "SELECT A SIDE" && !tab.askBar && heading.text.indexOf("Selected: ") === 0
        fakeService.hostBar = "omarchy.bar"
        Qt.callLater(function() {
          var slider = null, toggle = null, layout = null
          function scan(node) {
            if (!slider && node.onReleased !== undefined && node.integer !== undefined) slider = node
            if (!toggle && node.objectName === "barEnabledSwitch") toggle = node
            if (!layout && typeof node.requestBarPosition === "function") layout = node
            var children = node.children || []
            for (var i = 0; i < children.length; i++) scan(children[i])
          }
          scan(tab)
          function barSides() {
            return ["eDP-1", "HDMI-A-2"].map(function(name) {
              var preview = findObject(tab, "barPreview-" + name)
              return preview && preview.parent.barSetting.position
            }).join(",")
          }
          var dimmed = slider && !slider.enabled && slider.opacity < 1 && toggle && toggle.interactive
            && findObject(tab, "barStyleDropdown").enabled === false
          var arrow = findObject(tab, "barPositionArrowArea-HDMI-A-2-bottom")
          // The prompt stays clear of LAYOUT on its row, in the landscape and the portrait panel.
          function promptClear() {
            var header = prompt.parent.children[0]
            return prompt.x >= header.x + header.width + Style.space(8)
          }
          var clearWide = promptClear()
          var wideWidth = tab.width
          tab.narrow = true; tab.width = Style.space(380)
          var clearNarrow = promptClear()
          tab.narrow = false; tab.width = wideWidth
          if (!clearWide || !clearNarrow) console.log("BAR_HOSTED_CONTROLS_BAD:prompt overlaps LAYOUT:" + clearWide + ":" + clearNarrow)
          else if (answered && dimmed && arrow && prompt.text === "SIDE APPLIES WHEN THE PANEL CLOSES"
              && barSides() === "right,right" && heading.text === "Only works for Station bar")
            console.log("BAR_HOSTED_CONTROLS_OK")
          else console.log("BAR_HOSTED_CONTROLS_BAD:" + answered + ":" + dimmed + ":" + prompt.text + ":" + barSides() + ":" + heading.text)
          // One arrow turns both monitors at once. A hosted bar has one edge.
          layout.requestBarPosition("HDMI-A-2", "bottom")
          Qt.callLater(function() {
            var sides = barSides()
            var error = findObject(tab, "barToggleError")
            toggle.toggled()
            Qt.callLater(function() {
              if (fakeService.hostedPicks.join(",") === "bottom" && sides === "bottom,bottom"
                  && error.text === "This option is not available in Omarchy bar."
                  && error.color === Commons.Color.urgent && error.visible)
                console.log("BAR_HOSTED_SIDE_AND_NOTICE_OK")
              else console.log("BAR_HOSTED_SIDE_AND_NOTICE_BAD:" + fakeService.hostedPicks.join(",") + ":"
                + sides + ":" + (error && error.text) + ":" + (error && error.visible))
              fakeService.hostBar = ""
            })
          })
        })
      })
    }
  }
  Timer {
    interval: 300; running: true
    onTriggered: {
      var dropdown = findObject(tab, "barBackgroundDropdown")
      var styleDropdown = findObject(tab, "barStyleDropdown")
      if (!dropdown || !styleDropdown) { console.log("BAR_DROPDOWN_BINDING_MISSING"); return }
      // Ui.Dropdown imperatively assigns value when selected. Simulate that,
      // then switch monitors and require the external Binding to win again.
      dropdown.value = "transparent"
      styleDropdown.value = "pill"
      panel.selectDisplay("HDMI-A-2")
      Qt.callLater(function() {
        if (dropdown.value === "solid" && styleDropdown.value === "default") console.log("BAR_DROPDOWN_BINDING_OK")
        else console.log("BAR_DROPDOWN_BINDING_BAD:" + dropdown.value + ":" + styleDropdown.value)
      })
    }
  }
  Timer {
    interval: 500; running: true
    onTriggered: {
      var layout = null
      function findLayout(node) {
        if (typeof node.requestBarEnabled === "function") layout = node
        var children = node.children || []
        for (var i = 0; i < children.length; i++) findLayout(children[i])
      }
      findLayout(tab)
      fakeService.refuseBar = true
      layout.requestBarEnabled("HDMI-A-2", false)
      layout.applyPendingBar()
      var message = findObject(tab, "barToggleError")
      if (message.text === "At least one bar must stay on. Turn on another bar first." && message.color === Commons.Color.urgent)
        console.log("BAR_LAST_BAR_NOTICE_OK")
      else console.log("BAR_LAST_BAR_NOTICE_BAD")
    }
  }
  Timer {
    interval: 700; running: true
    onTriggered: capture.grabToImage(function(result) {
      result.saveToFile("OUTPUT/bar-tab.png")
      console.log("BAR_TAB_RENDER_OK")
      Qt.quit()
    })
  }
}
'''.replace("OUTPUT", str(output))
    # Optional documentation capture: animate isolated preview data only.
    # The production BarTab and host theme/components are still used.
    tour = os.environ.get("STATION_README_TOUR") == "1"
    if tour:
        qml = qml.replace('      anchors.fill: parent', '      width: Style.space(996); height: tab.implicitHeight')
        qml = qml.replace('id: fakeService', 'id: fakeService; property int step: 0')
        begin = qml.index('    function monitorBar(name) {')
        end = qml.index('    function monitorBarMinimum', begin)
        qml = qml[:begin] + '''    function monitorBar(name) {
      var phase = step % 4
      return {enabled: name !== "DP-3", position: name === "HDMI-A-2" ? "top" : ["top", "right", "bottom", "left"][phase],
        width: [100, 100, 72, 100][phase], height: [30, 42, 48, 36][phase],
        contentSize: [14, 18, 24, 18][phase], background: ["solid", "blur", "transparent", "solid"][phase],
        style: phase === 0 ? "default" : "pill"}
    }
''' + qml[end:]
        begin = qml.index('  Timer {\n    interval: 300')
        qml = qml[:begin] + '''  Timer {
    property int frame: 0
    interval: 200; running: true; repeat: true
    onTriggered: capture.grabToImage(function(result) {
      result.saveToFile("OUTPUT/frame-" + String(frame).padStart(3, "0") + ".png")
      frame++
      if (frame >= 40) { console.log("BAR_TAB_RENDER_OK"); Qt.quit(); return }
      fakeService.step = Math.floor(frame / 10)
    })
  }
}
'''.replace("OUTPUT", str(output))
    (root / "shell.qml").write_text(qml)
    result = subprocess.run(["quickshell", "--no-color", "-p", str(root)],
                            env=dict(os.environ, QT_QPA_PLATFORM="wayland"), text=True,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=20)
    print(result.stdout)
    print(output)
    if "BAR_TAB_RENDER_OK" not in result.stdout or (not tour and any(token not in result.stdout for token in
            ("BAR_DROPDOWN_BINDING_OK", "BAR_LAST_BAR_NOTICE_OK", "BAR_HOST_QUESTION_OK", "BAR_HOSTED_CONTROLS_OK",
             "BAR_HOSTED_SIDE_AND_NOTICE_OK"))) or any(token in result.stdout for token in
            ("ERROR", "ReferenceError", "TypeError", "Binding loop", "Unable to assign", "grabToImage:")):
        raise SystemExit(1)
