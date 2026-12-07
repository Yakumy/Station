import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons
import "lib/bars/omarchy" as OmarchyBar
import "lib/bars/omarchy/BarModel.js" as BarModel
import "lib/BarBridge.js" as BarBridge

// Station's full-bar entry. Each connected output owns an isolated copy of
// Omarchy's bar, so position and presence can differ without patching the
// system shell. The copies still consume the host's shared widget registry,
// layout, theme, and capability-scoped shell facade.
Item {
  id: root

  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property var barWidgetRegistry: null
  property var pluginRegistry: null
  property var barConfig: ({})
  property var shell: null
  property var manifest: null
  property var instances: []
  // The persistent service owns per-monitor policy. Read its detached snapshot
  // directly from this top-level entry point (the same .pragma-library context
  // as Panel.qml and Service.qml) so an open panel can move its bar without
  // making the host reload shell.json. The service mirrors the choice there
  // after the panel closes.
  property var stationBars: ({})
  property var stationBarMaximumHeights: ({})
  property string stationBarsKey: ""

  // The user's own bar, or Omarchy's, run whole in place of Station's bars. Station must
  // stay the selected bar for Omarchy to load its service, so it hosts that bar here and
  // passes on what the shell gives and asks. `bar.stationHost` names it; the service
  // writes it from the Bar tab (BarSettingsController.setHostBar). A bar that is not
  // installed, has its own service, or fails to load gives way to Station's bars, and
  // the bar actually shown is reported back to the service.
  readonly property string hostBar: barConfig && BarModel.validPluginId(barConfig.stationHost)
    ? barConfig.stationHost : ""
  property string failedHostBar: ""
  onHostBarChanged: failedHostBar = ""
  // The entry read from a third-party bar's manifest, and the bar it was read for.
  property var hostEntry: ({ bar: "", url: "" })
  readonly property string hostBarUrl: !hosting ? ""
    : hostBar === "omarchy.bar" ? "file://" + omarchyPath + "/shell/plugins/bar/Bar.qml"
    : hostEntry.bar === hostBar ? hostEntry.url : ""
  // A chosen bar holds Station's bars back while its manifest is read, so a switch does
  // not flash them.
  readonly property bool hosting: hostBar !== "" && hostBar !== failedHostBar
  readonly property var hosted: hostLoader.item

  FileView {
    id: hostManifest
    // Plugins are installed side by side, so the hosted bar is a sibling folder.
    path: root.hostBar && root.hostBar !== "omarchy.bar" ? Qt.resolvedUrl("../" + root.hostBar + "/manifest.json") : ""
    printErrors: false
    onLoaded: root.readHostManifest(path, text())
    onLoadFailed: root.hostManifestFailed(path)
  }

  // A FileView keeps the text of the path it last loaded, so the entry is taken here,
  // for the bar this path names, and never read again in a binding.
  function manifestBar(path) {
    var parts = String(path || "").split("/")
    return parts.length >= 2 && parts[parts.length - 1] === "manifest.json" ? parts[parts.length - 2] : ""
  }

  function readHostManifest(path, text) {
    var bar = manifestBar(path)
    if (!bar || bar !== hostBar) return
    var manifest = null
    try { manifest = JSON.parse(String(text || "")) } catch (error) {}
    var kinds = manifest && Array.isArray(manifest.kinds) ? manifest.kinds : []
    var entry = manifest && manifest.entryPoints ? String(manifest.entryPoints.bar || "") : ""
    var valid = manifest && String(manifest.id || "") === bar && kinds.indexOf("bar") !== -1
      // Omarchy runs a bar's service only while that bar is selected, never here.
      && kinds.indexOf("service") === -1
      && /^[A-Za-z0-9_-][A-Za-z0-9._\/-]*\.qml$/.test(entry) && entry.indexOf("..") === -1
    if (!valid) {
      console.warn("Station: bar " + bar + " cannot be hosted, showing Station's bars")
      failedHostBar = bar
      return
    }
    hostEntry = { bar: bar, url: String(Qt.resolvedUrl("../" + bar + "/" + entry)) }
  }

  function hostManifestFailed(path) {
    var bar = manifestBar(path)
    if (bar && bar === hostBar) failedHostBar = bar
  }

  // The hosted bar's shell: Station's, without its service. Only Station's own widget
  // reaches Station's service, through the bridge ("One service").
  QtObject {
    id: hostedShell
    readonly property var appLibrary: root.shell ? root.shell.appLibrary : null
    readonly property var bar: root.shell ? root.shell.bar : null
    readonly property var barConfig: root.shell ? root.shell.barConfig : ({})
    readonly property var idleConfig: root.shell ? root.shell.idleConfig : ({})
    readonly property bool sessionLocked: !!root.shell && root.shell.sessionLocked === true
    readonly property var bootIntro: root.shell ? root.shell.bootIntro : null
    function forward(name, args, fallback) {
      return root.shell && typeof root.shell[name] === "function" ? root.shell[name].apply(root.shell, args) : fallback
    }
    function serviceFor(id) { return null }
    function firstPartyServiceFor(id) {
      var key = String(id || "")
      return key === BarModel.stationId || key.indexOf(BarModel.stationId + ".") === 0
        ? null : forward("firstPartyServiceFor", [key], null)
    }
    function pluginShellForBarEntry(ownerId, moduleName) { return forward("pluginShellForBarEntry", [ownerId, moduleName], null) }
    function summon(id, payloadJson) { return forward("summon", [id, payloadJson], false) }
    function hide(id) { return forward("hide", [id], false) }
    function toggle(id, payloadJson) { return forward("toggle", [id, payloadJson], false) }
    function isPluginOpen(id) { return forward("isPluginOpen", [id], false) }
    function updateEntryInline(id, settings) { return forward("updateEntryInline", [id, settings], false) }
    function mutateShellConfig(mutator) { return forward("mutateShellConfig", [mutator], false) }
  }

  // The hosted bar's widget registry: the shell's, with Station's own widget filled in.
  // Omarchy compiles a plugin's widget only while it is placed, and counts the selected
  // bar's plugin as the bar, never as placed, so Station's entry has no component while
  // Station is selected. Station's own bars use the component compiled above
  // (MonitorBar's stationWidgetComponent); a hosted bar draws the same one.
  QtObject {
    id: hostedRegistry
    readonly property var source: root.barWidgetRegistry
    readonly property int revision: source && source.revision !== undefined ? Number(source.revision) : 0
    readonly property var widgets: {
      var upstream = source && source.widgets ? source.widgets : ({})
      var entry = upstream[BarModel.stationId]
      if ((entry && entry.component) || !root.stationWidgetComponent) return upstream
      var copy = Object.assign({}, upstream)
      copy[BarModel.stationId] = { component: root.stationWidgetComponent, metadata: entry ? entry.metadata : ({}) }
      return copy
    }
    function metadataFor(id) {
      var entry = widgets[String(id || "")]
      return entry ? entry.metadata : null
    }
    function availableIds() { return Object.keys(widgets) }
    function has(id) { return widgets[String(id || "")] !== undefined }
  }

  Loader {
    id: hostLoader
    active: root.hostBarUrl !== ""
    source: root.hostBarUrl
    asynchronous: true
    onLoaded: {
      ["omarchyPath", "manifest", "pluginRegistry", "barConfig"].forEach(function(name) {
        if (name in item) item[name] = Qt.binding(function() { return root[name] })
      })
      if ("shell" in item) item.shell = hostedShell
      if ("barWidgetRegistry" in item) item.barWidgetRegistry = hostedRegistry
    }
    onStatusChanged: if (status === Loader.Error) {
      console.warn("Station: bar " + root.hostBar + " failed to load, showing Station's bars")
      root.failedHostBar = root.hostBar
    }
  }

  function hostCall(name, args, fallback) {
    return typeof hosted[name] === "function" ? hosted[name].apply(hosted, args) : fallback
  }

  // The service keeps its controls, edits and layer rules to the bar on screen. It is
  // also told the choice and whether Station's row is saved, as this bar reads them: the
  // shell refreshes a plugin service's copy of the bar config before the config itself,
  // so the service sees each change of shell.json one write late (BarSettingsController).
  readonly property string shownBar: hosting ? hostBar : ""
  readonly property bool stationRowSaved: {
    var layout = barConfig && barConfig.layout && typeof barConfig.layout === "object" ? barConfig.layout : null
    return !!layout && BarModel.sections.some(function(section) {
      return Array.isArray(layout[section]) && layout[section].some(function(entry) {
        return BarModel.entryId(entry) === BarModel.stationId
      })
    })
  }
  readonly property string barReport: JSON.stringify([shownBar, hostBar, stationRowSaved])
  property string reportedBar: ""
  property var reportedTo: null
  function reportShownBar() {
    var api = BarBridge.current()
    if (!api || typeof api.call !== "function") return
    if (api === reportedTo && barReport === reportedBar) return
    if (api.call("reportShownBar", [shownBar, hostBar, stationRowSaved]) === undefined) return
    reportedTo = api
    reportedBar = barReport
  }
  onBarReportChanged: reportShownBar()

  readonly property string focusedScreenName: Hyprland.focusedMonitor
    ? String(Hyprland.focusedMonitor.name || "") : ""
  readonly property string position: validPosition(hosted ? hosted.position
    : monitorEntry(focusedScreenName).position || defaultPosition())
  readonly property bool vertical: position === "left" || position === "right"
  readonly property int barSize: hosted && hosted.barSize !== undefined ? hosted.barSize : preferredInstance()
    ? preferredInstance().barSize : (vertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal)
  readonly property string fontFamily: Style.font.family
  readonly property bool barHidden: hosted ? hosted.barHidden === true
    : instances.length ? instances[0].barHidden === true : false

  function validPosition(value) {
    var text = String(value || "")
    return ["top", "bottom", "left", "right"].indexOf(text) !== -1 ? text : "top"
  }

  function defaultPosition() {
    return validPosition(barConfig && barConfig.position)
  }

  function monitorEntry(name) {
    var live = stationBars && typeof stationBars === "object"
      ? stationBars[String(name || "")] : null
    if (live && typeof live === "object") return live
    var rows = barConfig && barConfig.monitors
    var row = rows && typeof rows === "object" ? rows[String(name || "")] : null
    return row && typeof row === "object" ? row : ({})
  }

  function configuredEnabledCount() {
    var count = 0
    for (var i = 0; i < Quickshell.screens.length; i++)
      if (monitorEntry(Quickshell.screens[i].name).enabled !== false) count++
    return count
  }

  function enabledFor(screen) {
    if (!screen) return false
    if (configuredEnabledCount() > 0) return monitorEntry(screen.name).enabled !== false
    // A malformed external edit must not make every recovery control vanish.
    return Quickshell.screens.length > 0 && screen === Quickshell.screens[0]
  }

  function configFor(screen) {
    var copy = JSON.parse(JSON.stringify(barConfig || {}))
    var entry = monitorEntry(screen ? screen.name : "")
    copy.position = validPosition(entry.position || copy.position)
    copy.widthPercent = Number(entry.width) > 0 ? Number(entry.width) : 100
    copy.height = Number(entry.height) > 0 ? Number(entry.height) : 0
    copy.background = ["solid", "transparent", "blur"].indexOf(entry.background) !== -1
      ? entry.background : BarModel.hostBackground(copy)
    copy.style = ["default", "pill"].indexOf(entry.style) !== -1 ? entry.style : "default"
    copy.contentSize = Number(entry.contentSize) > 0 ? Math.round(Number(entry.contentSize)) : 0
    copy.transparent = copy.background === "transparent"
    copy.maximumHeight = Number(stationBarMaximumHeights[screen ? screen.name : ""]) || 0
    return copy
  }

  function reportMinimumWidth(instance) {
    if (!instance || !instance.targetScreenName) return
    var api = BarBridge.current()
    if (api && typeof api.call === "function")
      api.call("reportMonitorBarMinimum", [instance.targetScreenName, instance.minimumWidthPercent])
  }

  function reportMaximumContent(instance) {
    if (!instance || !instance.targetScreenName) return
    var api = BarBridge.current()
    if (api && typeof api.call === "function")
      api.call("reportMonitorBarMaximumContent", [instance.targetScreenName, instance.maximumContentSize])
  }

  function refreshStationBars() {
    var api = BarBridge.current()
    var snapshot = api && typeof api.snapshot === "function" ? api.snapshot() : null
    var bars = snapshot && snapshot.config && snapshot.config.bars
    if (!bars || typeof bars !== "object") bars = ({})
    var maximumHeights = ({})
    var displays = snapshot && Array.isArray(snapshot.displayDraft) ? snapshot.displayDraft : []
    for (var i = 0; i < displays.length; i++) {
      var display = displays[i]
      maximumHeights[String(display.name || "")] = Math.max(1,
        Math.floor(Math.min(Number(display.width) || 0, Number(display.height) || 0) * 0.05))
    }
    var key = JSON.stringify({ bars: bars, maximumHeights: maximumHeights })
    if (key === stationBarsKey) return
    stationBarsKey = key
    stationBars = JSON.parse(JSON.stringify(bars))
    stationBarMaximumHeights = JSON.parse(JSON.stringify(maximumHeights))
  }

  Timer {
    interval: 100
    repeat: true
    running: true
    onTriggered: { root.refreshStationBars(); root.reportShownBar() }
  }

  Component.onCompleted: {
    refreshStationBars()
    compileStationWidget()
  }

  // Omarchy 4.6 compiles a plugin's bar widget only while the saved layout
  // holds it, and registers an unplaced one with no component. Station's logo
  // is never saved there (BarModel.stationLayout), so the bar compiles it from
  // the same Panel.qml the shell would load. The shell's own component wins
  // whenever it has one, as on older Omarchy.
  readonly property bool stationWidgetUncompiled: {
    var widgets = barWidgetRegistry ? barWidgetRegistry.widgets : null
    var entry = widgets ? widgets[BarModel.stationId] : null
    return !!entry && !entry.component
  }
  property var stationWidgetComponent: null
  property bool stationWidgetCompiling: false
  onStationWidgetUncompiledChanged: compileStationWidget()

  function compileStationWidget() {
    if (!stationWidgetUncompiled || stationWidgetComponent || stationWidgetCompiling) return
    stationWidgetCompiling = true
    var component = Qt.createComponent(Qt.resolvedUrl("Panel.qml"), Component.Asynchronous)
    function finish() {
      if (component.status === Component.Loading) return
      root.stationWidgetCompiling = false
      if (component.status === Component.Ready) {
        root.stationWidgetComponent = component
      } else {
        console.warn("Station's bar widget failed: " + component.errorString())
        component.destroy()
      }
    }
    if (component.status === Component.Loading) component.statusChanged.connect(finish)
    else finish()
  }

  function registerInstance(instance) {
    if (!instance || instances.indexOf(instance) !== -1) return
    instances = instances.concat([instance])
  }

  function unregisterInstance(instance) {
    instances = instances.filter(function(candidate) { return candidate && candidate !== instance })
  }

  // A shell restart holds its cover until the bar is drawn (shell.qml
  // desktopReady). Each monitor's bar is drawn as Omarchy's is; a monitor whose
  // bar is turned off has nothing to draw, so it never holds the cover.
  function drawn() {
    if (hosting) return !!hosted && hostCall("drawn", [], true)
    return instances.every(function(instance) {
      return !instance || !instance.targetScreen || instance.drawn()
    })
  }

  function closePeerPopouts(source) {
    for (var i = 0; i < instances.length; i++)
      if (instances[i] && instances[i] !== source) instances[i].closeActivePopout()
  }

  function requestMonitorPosition(instance, position) {
    if (!instance || !instance.targetScreenName) return "invalid"
    var api = BarBridge.current()
    if (api && typeof api.call === "function")
      return api.call("setMonitorBarPosition", [String(instance.targetScreenName), position])
    return "unavailable"
  }

  function requestMonitorBackground(instance, background) {
    if (!instance || !instance.targetScreenName) return
    var api = BarBridge.current()
    var result = api && typeof api.call === "function"
      ? api.call("setMonitorBarBackground", [instance.targetScreenName, background]) : undefined
    if (result !== undefined) return
    if (root.shell && typeof root.shell.mutateShellConfig === "function") {
      root.shell.mutateShellConfig(function(config) {
        if (!config.bar || typeof config.bar !== "object") config.bar = {}
        if (!config.bar.monitors || typeof config.bar.monitors !== "object") config.bar.monitors = {}
        var current = config.bar.monitors[instance.targetScreenName]
        if (!current || typeof current !== "object") current = {}
        current.background = background
        config.bar.monitors[instance.targetScreenName] = current
      })
    }
  }

  function moduleWidgets(pluginId) {
    if (hosted) return hostCall("moduleWidgets", [pluginId], [])
    var result = []
    for (var i = 0; i < instances.length; i++)
      if (instances[i]) result = result.concat(instances[i].ownWidgets(pluginId))
    return result
  }

  function preferredInstance() {
    var focused = Hyprland.focusedMonitor ? String(Hyprland.focusedMonitor.name || "") : ""
    for (var i = 0; i < instances.length; i++)
      if (instances[i].targetScreenName === focused) return instances[i]
    for (var j = 0; j < instances.length; j++)
      if (instances[j].targetScreen) return instances[j]
    return null
  }

  function summonBarWidget(pluginId) {
    if (hosted) return hostCall("summonBarWidget", [pluginId], false)
    var instance = preferredInstance()
    return instance ? instance.summonBarWidget(pluginId) : false
  }

  // Omarchy's `togglePanelAt` hotkeys (SUPER + CTRL + 1 to 9) ask the active bar
  // for the Nth panel in a section. Count it on the focused monitor's bar, which
  // is the one the user is looking at.
  function panelWidgetIdAt(region, index) {
    if (hosted) return hostCall("panelWidgetIdAt", [region, index], "")
    var instance = preferredInstance()
    return instance ? instance.panelWidgetIdAt(region, index) : ""
  }

  // The rest of what Omarchy's shell asks of its bar.
  function cycleBackground() {
    if (hosted) return hostCall("cycleBackground", [])
    var instance = preferredInstance()
    if (instance) instance.cycleBackground()
  }

  function debugBarGeometry() {
    if (hosted) return hostCall("debugBarGeometry", [], [])
    var out = []
    for (var i = 0; i < instances.length; i++) out = out.concat(instances[i].debugBarGeometry())
    return out
  }

  // The stretches that hold widgets, as a clear bar's text color check is
  // handed them. Each monitor's bar asks with its own; this is the focused one's.
  function widgetSpans() {
    if (hosted) return hostCall("widgetSpans", [], "")
    var instance = preferredInstance()
    return instance ? instance.widgetSpans() : ""
  }

  // Each screen's reserved thickness. Toasts and other plugins clear the bar by it.
  readonly property var screenBarSizes: {
    if (hosted) return hosted.screenBarSizes || ({})
    var sizes = ({})
    for (var i = 0; i < instances.length; i++)
      if (instances[i]) Object.assign(sizes, instances[i].screenBarSizes)
    return sizes
  }

  function barSizeFor(screenName) {
    if (hosted && typeof hosted.barSizeFor === "function") return hosted.barSizeFor(screenName)
    return BarModel.barSizeFor(screenBarSizes, screenName, barSize)
  }

  function hideBarWidget(pluginId) {
    if (hosted) return hostCall("hideBarWidget", [pluginId], false)
    var hidden = false
    for (var i = 0; i < instances.length; i++)
      hidden = instances[i].hideBarWidget(pluginId) || hidden
    return hidden
  }

  function isBarWidgetOpen(pluginId) {
    if (hosted) return hostCall("isBarWidgetOpen", [pluginId], false)
    for (var i = 0; i < instances.length; i++)
      if (instances[i].isBarWidgetOpen(pluginId)) return true
    return false
  }

  // One handler for the full bar, independent of output count and lifetime.
  ShellIpc {
    // A hosted bar answers for itself.
    target: root.hosting ? "" : "omarchy.bar"
    function syncHidden(): void {
      for (var i = 0; i < root.instances.length; i++) root.instances[i].syncHidden()
    }
  }

  Variants {
    model: root.hosting ? [] : Quickshell.screens

    delegate: Component {
      OmarchyBar.MonitorBar {
        id: monitorBar
        required property var modelData
        targetScreen: root.enabledFor(modelData) ? modelData : null
        omarchyPath: root.omarchyPath
        barWidgetRegistry: root.barWidgetRegistry
        stationWidgetComponent: root.stationWidgetComponent
        pluginRegistry: root.pluginRegistry
        shell: root.shell
        manifest: root.manifest
        barConfig: root.configFor(modelData)
        joinedWidgets: function(pluginId) { return root.moduleWidgets(pluginId) }
        onPositionRequested: function(position) { root.requestMonitorPosition(monitorBar, position) }
        onPopoutRequested: root.closePeerPopouts(monitorBar)
        onBackgroundModeRequested: function(mode) { root.requestMonitorBackground(monitorBar, mode) }
        onMinimumWidthPercentChanged: root.reportMinimumWidth(monitorBar)
        onMaximumContentSizeChanged: root.reportMaximumContent(monitorBar)
        Component.onCompleted: {
          root.registerInstance(monitorBar)
          Qt.callLater(function() { root.reportMinimumWidth(monitorBar) })
          Qt.callLater(function() { root.reportMaximumContent(monitorBar) })
        }
        Component.onDestruction: root.unregisterInstance(monitorBar)
      }
    }
  }
}
