import QtQuick
import Quickshell
import qs.Commons
import "Station/panel" as PanelUi
import "Station/platform/Store.js" as Store
import "Station/wallpaper/Wallpaper.js" as Wallpaper
ShellRoot {
  id: root
  property var state: ({})
  property var calls: []
  readonly property var station: panelLoader.item
  property var api: ({
    snapshot: function() { return JSON.parse(JSON.stringify(root.state)) },
    station: function() { return root.state.currentStation },
    call: function(name, args) {
      root.calls.push([name, args])
      if (name === "monitorBar") return {enabled: true, position: "top", width: 100, height: 26, contentSize: 12, style: "default", background: "solid"}
      if (name === "monitorBarMinimum") return 1
      if (name === "monitorBarMaximumHeight") return 108
      if (name === "monitorBarMaximumContent") return 24
      if (name === "displayEnabled") return true
      if (name === "roleOf") return 0
      if (name === "setSetting") {
        var config = Object.assign({}, root.state.config)
        config[args[0]] = args[1]
        root.state = Object.assign({}, root.state, {config: config})
        return "ok"
      }
      var field = {setPanelWanted:"panelWanted", setPanelScreenName:"panelScreenName", setPanelTransferUntil:"panelTransferUntil", setRememberedTab:"rememberedTab", setRememberedDisplayName:"rememberedDisplayName"}[name]
      if (field) { var next = Object.assign({}, root.state); next[field] = args[0]; root.state = next }
      return "ok"
    }
  })
  QtObject {
    id: host
    property QtObject shell: QtObject {
      function serviceFor(name) { return observed }
    }
    property string position: "top"
    property int barSize: 26
    property color foreground: "white"
    property color barForeground: "white"
    property color background: "black"
    property color urgent: "red"
    property string fontFamily: Style.font.family
    property bool vertical: false
    property bool foregroundAnimationEnabled: false
    function hideTooltip(owner) {}
    function showTooltip(owner, text) {}
    property var activePopout: null
    property var clickTargets: []
    function moduleWidgets(name) { return [] }
    function requestPopout(owner) {}
    function releasePopout(owner) {}
    function targetBelongsToWindow(target, window) { return false }
  }
  PanelUi.BarServiceProxy { id: observed; snapshot: root.state.config ? root.state : null; api: root.api }
  Component.onCompleted: {
    var config = Store.loadConfig({})
    var screen = Quickshell.screens[0]
    root.state = {config: config, currentStation: 1, state:"idle",
      displayDraft: [{name:screen.name, identity:"test", enabled:true, width:1920, height:1080, x:0, y:0, scale:1, transform:0, lane:1, availableModes:["1920x1080@60.00Hz"], mode:"1920x1080@60.00Hz"}],
      bindStatuses:[{id:"switch-1", combo:"SUPER + 1", status:"free", owners:[]}],
      draftMode:"extend", draftSingleTarget:"", draftEditable:true, panelWanted:false, panelScreenName:screen.name,
      panelTransferUntil:0, panelEvacuationWaiting:0, panelEvacuationSerial:0, panelEvacuationFrom:"",
      rememberedTab:0, rememberedDisplayName:screen.name, pluginVersion:"test", previewBusy:false,
      previewSeconds:12, layoutError:"", windowSettingsBusy:false, monitorBarMinimums:{}, monitorBarMaximumContents:{},
      openApps:{}, workspaceApps:{}, workspaceMap:{outputs:[screen.name]}, workspaceTarget:{outputs:[screen.name]},
      workspaceWidgetEnabled:true, displayWidgetEnabled:true, hostBar:"", hostedBarPosition:"top",
      barOptions:[], barChoicePending:false,
      wallpaper:{notice:"", noticeError:"", themePath:"", draft:Wallpaper.resolve({},"",""), layout:{displays:[], width:1920, height:1080},
        busy:false, importBusy:false, pickerBusy:false, themeName:"", themes:[], themesLoading:false,
        pendingTheme:"", pendingBackground:"", dirty:false}}
  }
  FloatingWindow {
    implicitWidth: 200; implicitHeight: 80; visible: true
    Loader {
      id: panelLoader
      active: root.state.config !== undefined
      sourceComponent: PanelUi.StationPanel { bar: host }
    }
  }
  function find(node, name, visited) {
    if (!node || visited.indexOf(node) >= 0) return null
    visited.push(node)
    if (node.objectName === name) return node
    var lists = [node.data || [], node.children || [], node.contentItem ? [node.contentItem] : []]
    for (var j = 0; j < lists.length; j++) for (var i = 0; i < lists[j].length; i++) {
      var found = find(lists[j][i], name, visited)
      if (found) return found
    }
    return null
  }
  Timer {
    interval: 100; running: true; repeat: true
    property int step: 0
    property var oldTarget: null
    property var vimRow: null
    function require(value, message) {
      if (!value) { console.log("VIM_MODE_FAIL " + message); stop(); Qt.quit() }
      return !!value
    }
    onTriggered: {
      if (step === 0) {
        if (!require(!!station && !!station.service, "panel service")) return
        station.open()
      } else if (step === 1) {
        if (!require(station.opened, "panel opened")) return
        station.selectedTab = 7
      } else if (step === 2) {
        vimRow = find(station, "vimModeToggle", [])
        if (!require(!!vimRow && vimRow.label === "Vim mode", "Vim mode row")) return
        if (!require(vimRow.checked === false && station.vimMode === false, "Vim mode starts off")) return
        vimRow.vimActivate()
      } else if (step === 3) {
        if (!require(station.vimMode === true && root.state.config.vimMode === true, "Vim mode toggles on")) return
        if (!require(station.vimTargets.length >= 4, "Settings targets: " + station.vimTargets.length)) return
        if (!require(station.vimTarget.label === "Show Omarchy default workspace indicator", "first Settings target")) return
        station.vimMoveBy(1)
        if (!require(station.vimIndex === 1 && station.vimTarget.label === "Show Omarchy Display Icon", "j moves Settings row")) return
        station.vimMoveBy(1)
        if (!require(station.vimIndex === 2 && station.vimTarget.objectName === "vimModeToggle", "third Settings row is reachable")) return
        oldTarget = station.vimTarget
        station.selectedTab = 0
      } else if (step === 4) {
        if (!require(station.selectedTab === 0, "Displays tab selected")) return
        if (!require(station.vimTargets.length >= 5, "Displays targets: " + station.vimTargets.length)) return
        if (!require(station.vimTargets.indexOf(oldTarget) === -1, "old page target is gone")) return
        if (!require(station.vimTarget && station.vimTarget !== oldTarget && station.vimTargets.indexOf(station.vimTarget) !== -1,
            "selection reset to Displays page")) return
        var before = station.vimTarget
        station.vimMoveBy(1)
        if (!require(station.vimTarget !== before && station.vimTargets.indexOf(station.vimTarget) !== -1,
            "j moves on the new page")) return
        if (!require(station.selectedTab === 0 && station.vimTargets.indexOf(oldTarget) === -1,
            "still on Displays page")) return
        var cardIndex = -1
        for (var i = 0; i < station.vimTargets.length; i++)
          if (station.vimTargets[i].isSelected !== undefined) { cardIndex = i; break }
        if (!require(cardIndex >= 0, "monitor card is a Vim target")) return
        root.calls = []
        station.vimSelect(cardIndex)
        station.vimActivateCurrent()
        if (!require(root.calls.some(function(row) { return row[0] === "setRememberedDisplayName" }),
            "monitor card activates its display")) return
        station.selectedTab = 3
        root.calls = []
      } else if (step === 5) {
        if (!require(station.vimTargets.length === 5, "Windows has five slider targets: " + station.vimTargets.length)) return
        station.vimSelect(2)
        station.vimStepCurrent(1, false)
      } else if (step === 6) {
        var found = root.calls.filter(function(row) { return row[0] === "setWindowSetting" })
        if (!require(found.length > 0 && found[found.length - 1][1][0] === "split" && found[found.length - 1][1][1] === 51,
            "l steps Windows split slider: " + JSON.stringify(root.calls))) return
        station.selectedTab = 1
      } else if (step === 7) {
        if (!require(station.vimTargets.length >= 5, "Workspaces dropdown targets: " + station.vimTargets.length)) return
        if (!require(station.vimTargets[0].objectName === "indicatorStyleDropdown", "first Workspaces target is Indicator style")) return
        var beforeStyle = station.vimTargets[0].value
        station.vimStepCurrent(1, false)
        if (!require(station.vimTargets[0].value !== beforeStyle && station.vimTargets[0].value === "number",
            "dropdown l steps the next option")) return
        station.vimTextKey("G", 0)
        if (!require(station.vimIndex === station.vimTargets.length - 1, "G goes to last target")) return
        var lastIndex = station.vimIndex
        station.vimPage(-1, false)
        if (!require(station.vimIndex >= 0 && station.vimIndex <= lastIndex, "Ctrl+u pages inside the tab")) return
        station.vimTextKey("G", 0)
        station.vimTextKey("g", 0); station.vimTextKey("g", 0)
        if (!require(station.vimIndex === 0 && station.vimTarget === station.vimTargets[0], "gg goes to first target")) return
        station.vimTextKey("g", 0); station.vimTextKey("t", 0)
      } else if (step === 8) {
        if (!require(station.selectedTab === 2, "gt opens the next page")) return
        if (!require(station.vimTargets.length >= 4, "Bar page has controls: " + station.vimTargets.length)) return
        if (!require(station.vimTargets.every(function(t) { return t.objectName !== "indicatorStyleDropdown" }),
            "Bar selection is on Bar page")) return
        var overlay = find(station, "vimFocusOverlay", [])
        var ring = find(station, "vimFocusRing", [])
        if (!require(!!overlay && overlay.visible && !!ring && ring.visible, "focus ring visible")) return
        if (!require(ring.width > 0 && ring.height > 0, "focus ring has size")) return
        if (!require(ring.x >= -1 && ring.y >= -1, "focus ring is inside the viewport")) return
        station.selectedTab = 6
      } else if (step === 9) {
        // Open a single-key shortcut editor, then capture a key; Vim keys pause.
        station.vimSyncTargets(false)
        var changes = station.vimTargets.filter(function(t) { return t.objectName === "bindingChange" })
        if (!require(changes.length === 8, "Keybindings Change targets: " + changes.length)) return
        station.vimSelect(station.vimTargets.indexOf(changes[3]))
        station.vimActivateCurrent()
      } else if (step === 10) {
        var trigger = find(station, "captureKey", [])
        if (!require(!!trigger && trigger.visible, "shortcut capture button")) return
        station.vimSyncTargets(false)
        var index = station.vimTargets.indexOf(trigger)
        if (!require(index >= 0, "capture button is a Vim target")) return
        station.vimSelect(index)
        station.vimActivateCurrent()
      } else if (step === 11) {
        var keys = find(station, "captureKey", [])
        var scope = keys ? keys.parent.parent : null
        if (!require(!!scope && scope.capturing === true, "capture started")) return
        if (!require(station.vimInputBlocked === true, "capture blocks Vim keys")) return
        scope.stopCapture()
      } else if (step === 12) {
        if (!require(station.vimInputBlocked === false, "capture release unblocks Vim keys")) return
        console.log("VIM_MODE_PASS settings toggle, per-page j, sliders, dropdowns, gg/G, gt and capture blocking")
        stop(); Qt.quit(); return
      }
      step++
    }
  }
}
