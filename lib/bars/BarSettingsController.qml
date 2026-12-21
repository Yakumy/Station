import QtQuick
import qs.Commons
import "../platform/Store.js" as Store
import "../displays/MonitorsLua.js" as MonitorsLua
import "omarchy/BarModel.js" as BarModel

// One persistent feature owner. Inputs are data and finite effect ports, never
// the Service QObject. Preferences remain a projection of the root config file.
Item {
  id: root
  property var preferences: ({})
  property var hostConfig: null
  property var displays: []
  property bool configLoaded: false
  property bool panelWanted: false
  property string focusedBarScreenName: ""
  property var persistPreferences: null
  property var publishHost: null
  property var retainPanel: null
  property var requestLayerSync: null

  // The bar Station runs in place of its own per-monitor bars: the user's own, or
  // Omarchy's ([A hosted bar](docs/contracts/hosted-bar.md)). Saved as
  // shell.json's `bar.stationHost`, which Bar.qml reads at once: null when the key is
  // missing, which means Station's bars, "" for Station's bars chosen, else a plugin id.
  readonly property var hostBar: {
    var shellBar = hostConfig ? (hostConfig.bar || hostConfig) : null
    return shellBar && typeof shellBar.stationHost === "string" ? shellBar.stationHost : null
  }
  // The bar Bar.qml shows, as it reports it: "" when the chosen bar failed to load and
  // Station's bars stand in. null until the first report.
  property var shownBar: null
  readonly property string activeHostBar: shownBar !== null ? String(shownBar) : (hostBar || "")
  readonly property bool ownBar: activeHostBar === ""
  onHostBarChanged: scheduleReconcile()
  readonly property bool stationRowSaved: {
    var shellBar = hostConfig ? (hostConfig.bar || hostConfig) : null
    var layout = shellBar && shellBar.layout && typeof shellBar.layout === "object" ? shellBar.layout : null
    return !!layout && BarModel.sections.some(function(section) {
      return Array.isArray(layout[section]) && layout[section].some(function(entry) {
        return BarModel.entryId(entry) === BarModel.stationId
      })
    })
  }
  onStationRowSavedChanged: scheduleReconcile()
  // `hostConfig` is the shell's copy of the bar config for this plugin, which the shell
  // refreshes before its own config, so it shows each change one write late. The check
  // follows Bar.qml's report instead (reportShownBar), decides again on the shell's own
  // config inside the edit, and runs once more after the echo window (ownWrites below).
  // Otherwise the logo row could stay missing until the next restart.
  Timer {
    id: reconcileSettle
    interval: root.echoWindow + 100
    onTriggered: root.reconcileActiveBarLayout()
  }
  function scheduleReconcile() {
    Qt.callLater(reconcileActiveBarLayout)
    reconcileSettle.restart()
  }

  // The Bar tab's "Bar:" choices, from the shell's plugin list: Station, Omarchy, then
  // every other installed bar plugin. A bar with its own service cannot be hosted:
  // Omarchy runs that service only while the bar is the selected one.
  property var barOptions: [{ id: "", name: "Station", enabled: true }, { id: "omarchy.bar", name: "Omarchy", enabled: true }]
  // Reads the shell's plugin list again, which ends in pluginsListed. Omarchy tells a
  // third-party service nothing when a plugin is added or removed, so each panel open
  // reads it, and a bar installed while the shell runs is a choice the next time.
  property var listPlugins: null
  onPanelWantedChanged: if (panelWanted && typeof listPlugins === "function") listPlugins()
  // A first start that found another bar installed asks once which bar the user was on.
  // Saved in Station's state as `barChoicePending`; any pick answers it.
  property bool fresh: false
  property bool choicePending: false
  property bool savedChoicePending: false
  onSavedChoicePendingChanged: choicePending = savedChoicePending
  property bool firstStartChecked: false
  property var persistChoicePending: null
  // Switching to a hosted bar reloads Hyprland, which would cancel a display preview.
  property var operationBusy: null

  property string lastGlobalBarPosition: ""
  property var observedHostBars: ({})
  property var pendingMonitorBars: ({})
  property var monitorBarMinimums: ({})
  property var monitorBarMaximumContents: ({})
  readonly property string hostBarsSignature: JSON.stringify(hostConfig
    ? ((hostConfig.bar || hostConfig).monitors || {}) : {})
  readonly property string globalBarPosition: {
    var value = hostConfig ? (hostConfig.bar || hostConfig).position : ""
    return ["top", "bottom", "left", "right"].indexOf(value) !== -1 ? value : ""
  }
  // A hosted bar is one bar on every monitor, so one arrow moves it everywhere. The
  // write waits for the panel to close like every other bar control; this keeps the
  // layout on the edge the user picked meanwhile.
  property string pendingHostedPosition: ""
  readonly property string hostedBarPosition: {
    if (["top", "bottom", "left", "right"].indexOf(pendingHostedPosition) !== -1)
      return pendingHostedPosition
    var value = globalBarPosition
    return ["top", "bottom", "left", "right"].indexOf(value) !== -1 ? value : "top"
  }
  onHostBarsSignatureChanged: Qt.callLater(adoptHostBars)
  onGlobalBarPositionChanged: {
    // The shell config caught up with the edge the layout already shows.
    if (pendingHostedPosition && pendingHostedPosition === globalBarPosition) pendingHostedPosition = ""
    Qt.callLater(syncGlobalBarPosition)
  }
  onFocusedBarScreenNameChanged: Qt.callLater(syncFocusedBarMenu)
  onPreferencesChanged: Qt.callLater(syncFocusedBarMenu)
  onConfigLoadedChanged: { Qt.callLater(syncFocusedBarMenu); Qt.callLater(adoptHostBars) }

  Timer {
    id: publishDelay
    interval: 250
    onTriggered: { root.flushPendingMonitorBars(); root.flushPendingHostedPosition(); root.syncFocusedBarMenu() }
  }
  function panelClosed() { publishDelay.restart() }

  // Omarchy's shell re-reads shell.json after each write, and can show the file as it
  // was before the newest one for a moment. A value Station has just replaced is then
  // its own echo, not a request from elsewhere: adopting it moves the bar back, and
  // writing that starts the two echoing each other. Per connector, and "" for the menu's
  // position: the values Station replaced lately, oldest first, then the one it wrote.
  property var ownWrites: ({})
  readonly property int echoWindow: 1500
  Timer {
    id: echoSettle
    interval: root.echoWindow + 100
    onTriggered: root.settleOwnWrites()
  }
  function rowText(name, row) {
    var input = ({})
    input[name] = row
    return JSON.stringify(Store.loadConfig({ bars: input }).bars[name] || null)
  }
  function recordOwnWrite(name, before, after, now) {
    var writes = Object.assign({}, ownWrites)
    var log = writes[name] && now - writes[name].at <= echoWindow ? writes[name].values.slice() : [before]
    if (log[log.length - 1] !== after) log.push(after)
    writes[name] = { at: now, values: log.slice(-8) }
    ownWrites = writes
    echoSettle.restart()
  }
  function ownEcho(name, value, now) {
    var log = ownWrites[name]
    return !!log && now - log.at <= echoWindow && log.values[log.values.length - 1] !== value
      && log.values.indexOf(value) !== -1
  }
  // An edit made while the old file was showing can have saved an echo. Once nothing is
  // on its way any more, what Station last wrote stands.
  function settleOwnWrites() {
    var rows = parseJson(hostBarsSignature, {})
    var changes = ({})
    Object.keys(ownWrites).forEach(function(name) {
      var log = ownWrites[name].values
      if (!name || !preferences || !preferences[name] || pendingMonitorBars[name]) return
      var shown = rowText(name, rows[name])
      if (shown !== log[log.length - 1] && log.indexOf(shown) !== -1) changes[name] = monitorBar(name)
    })
    var menu = ownWrites[""] ? ownWrites[""].values : []
    var wrote = menu[menu.length - 1]
    var menuEcho = wrote !== undefined && globalBarPosition !== wrote && menu.indexOf(globalBarPosition) !== -1
    ownWrites = ({})
    if (activeStationBar() && (menuEcho || Object.keys(changes).length))
      publishMonitorBars(changes, menuEcho ? wrote : "")
  }
  function parseJson(raw, fallback) {
    try { return JSON.parse(String(raw || "")) } catch (error) { return fallback }
  }
  function validConnector(value) {
    try { MonitorsLua.connector(value); return true } catch (error) { return false }
  }

  // Always written: this owner's copy of shell.json can be a write behind, so comparing
  // with it could skip a real change. `position` only rides along for a bar that owns one
  // edge for every monitor, so the switch and its first edge land in one reload.
  function writeHostBar(id, position) {
    if (typeof publishHost !== "function") return
    publishHost(function(scoped) {
      if (!scoped.bar || typeof scoped.bar !== "object") scoped.bar = {}
      scoped.bar.stationHost = id
      if (["top", "bottom", "left", "right"].indexOf(position) !== -1)
        scoped.bar.position = position
    })
  }

  function setChoicePending(value) {
    if (choicePending === value) return
    choicePending = value
    if (typeof persistChoicePending === "function") persistChoicePending(value)
  }

  // `plugins` is the shell's listPlugins, read each time the service reads it.
  function pluginsListed(plugins) {
    var others = (Array.isArray(plugins) ? plugins : []).filter(function(plugin) {
      return plugin && !plugin.firstParty && plugin.id !== BarModel.stationId
        && Array.isArray(plugin.kinds) && plugin.kinds.indexOf("bar") !== -1
        && BarModel.validPluginId(plugin.id)
    })
    var options = [{ id: "", name: "Station", enabled: true }, { id: "omarchy.bar", name: "Omarchy", enabled: true }]
    barOptions = options.concat(others.map(function(plugin) {
      var hostable = plugin.kinds.indexOf("service") === -1
      var name = String(plugin.name || plugin.id)
      return { id: String(plugin.id), name: hostable ? name : name + " (has a service)", enabled: hostable }
    }))
    if (!activeShellBar()) return
    // A saved bar that is gone, or can no longer be hosted, gives way to Station's.
    if (hostBar && !hostable(hostBar)) writeHostBar("")
    if (!firstStartChecked) {
      firstStartChecked = true
      firstStart(others.length > 0)
    }
  }

  function hostable(id) {
    return barOptions.some(function(option) { return option.id === id && option.enabled })
  }

  // Omarchy has already replaced `bar.id` when Station first runs, so Station does not
  // guess the bar the user had. An existing install, or one with no other bar, keeps
  // Station's bars and writes nothing; a fresh one with another bar asks once.
  function firstStart(otherBars) {
    if (!fresh || hostBar !== null || !otherBars) return
    var shellBar = hostConfig ? (hostConfig.bar || hostConfig) : null
    // Omarchy records the bar it replaced, once omacom/omarchy#21433 is in.
    var previous = shellBar && typeof shellBar.previousId === "string" ? shellBar.previousId : ""
    if (previous && previous !== "omarchy.bar" && previous !== BarModel.stationId && hostable(previous)) {
      writeHostBar(previous)
      return
    }
    setChoicePending(true)
  }

  function setHostBar(id) {
    var value = typeof id === "string" ? id : ""
    if (typeof publishHost !== "function" || !activeShellBar()) return "unsupported"
    if (value !== "" && !hostable(value)) return "invalid"
    if (value !== activeHostBar && typeof operationBusy === "function" && operationBusy()) return "busy"
    setChoicePending(false)
    pendingHostedPosition = ""
    // A hosted bar is one bar on every monitor. Omarchy's bar enters on its top edge,
    // so a side saved for one of Station's monitors is not carried into all of them.
    writeHostBar(value, value === "omarchy.bar" && value !== activeHostBar ? "top" : "")
    return "ok"
  }

  // Bar.qml's report of the bar it shows, and of the choice and Station's row as it
  // reads them. Bar.qml's config is current; `hostConfig` here, the shell's copy for this
  // plugin, is refreshed before the shell's own and so lags one write.
  property var reportedLayout: null
  function reportShownBar(id, chosen, rowSaved) {
    var value = typeof id === "string" ? id : ""
    if (value !== "" && !BarModel.validPluginId(value)) return "invalid"
    if (shownBar !== value) shownBar = value
    if (typeof chosen === "string" && (chosen === "" || BarModel.validPluginId(chosen))
        && typeof rowSaved === "boolean"
        && (!reportedLayout || reportedLayout.chosen !== chosen || reportedLayout.row !== rowSaved)) {
      reportedLayout = { chosen: chosen, row: rowSaved }
      scheduleReconcile()
    }
    return "ok"
  }

  function adoptHostBars() {
    if (!configLoaded || !hostConfig || !activeStationBar()) return
    var rows = parseJson(hostBarsSignature, {}), now = Date.now()
    var bars = Object.assign({}, preferences || {}), pending = Object.assign({}, pendingMonitorBars), changed = false
    Object.keys(Object.assign({}, observedHostBars, rows)).forEach(function(name) {
      if (!validConnector(name) || JSON.stringify(rows[name]) === JSON.stringify(observedHostBars[name])) return
      if (!Object.prototype.hasOwnProperty.call(rows, name)) {
        delete bars[name]; delete pending[name]; changed = true; return
      }
      var input = {}; input[name] = rows[name]
      var clean = Store.loadConfig({ bars: input }).bars[name]
      if (ownEcho(name, JSON.stringify(clean), now)) return
      if (JSON.stringify(bars[name]) !== JSON.stringify(clean)) { bars[name] = clean; changed = true }
      delete pending[name]
    })
    observedHostBars = JSON.parse(JSON.stringify(rows))
    pendingMonitorBars = pending
    if (changed) { persistPreferences(bars) }
  }

  function monitorBar(name) {
    var shellBar = hostConfig ? (hostConfig.bar || hostConfig) : null
    var fallback = shellBar ? String(shellBar.position || "top") : "top"
    if (["top", "bottom", "left", "right"].indexOf(fallback) === -1) fallback = "top"
    var row = preferences && preferences[name]
    var width = row && isFinite(Number(row.width))
      ? Math.max(1, Math.min(100, Math.round(Number(row.width)))) : 100
    var height = row && isFinite(Number(row.height))
      ? Math.max(0, Math.min(1000, Math.round(Number(row.height)))) : 0
    var background = row && ["solid", "transparent", "blur"].indexOf(row.background) !== -1
      ? row.background : "solid"
    var style = row && ["default", "pill"].indexOf(row.style) !== -1 ? row.style : "default"
    var contentSize = row && isFinite(Number(row.contentSize))
      ? Math.max(0, Math.min(1000, Math.round(Number(row.contentSize)))) : 0
    return row && typeof row === "object"
      ? { enabled: row.enabled !== false,
          position: ["top", "bottom", "left", "right"].indexOf(row.position) !== -1 ? row.position : fallback,
          width: width, height: height, background: background, style: style, contentSize: contentSize }
      : { enabled: true, position: fallback, width: 100, height: 0,
          background: BarModel.hostBackground(shellBar), style: "default", contentSize: 0 }
  }

  function monitorBarMaximumHeight(name) {
    var display = displays.find(function(item) { return item.name === name })
    if (!display) return 1
    var shorterSide = Math.min(Number(display.width) || 0, Number(display.height) || 0)
    return Math.max(1, Math.floor(shorterSide * 0.05))
  }

  function monitorBarRenderedHeight(name) {
    var bar = monitorBar(name)
    var minimum = bar.position === "left" || bar.position === "right"
      ? Style.bar.sizeVertical : Style.bar.sizeHorizontal
    var maximum = Math.max(minimum, monitorBarMaximumHeight(name))
    return Math.max(minimum, Math.min(maximum, bar.height > 0 ? bar.height : minimum))
  }

  function monitorBarMinimum(name) {
    var value = Number(monitorBarMinimums && monitorBarMinimums[name])
    return isFinite(value) ? Math.max(1, Math.min(100, Math.round(value))) : 1
  }

  function reportMonitorBarMinimum(name, value) {
    if (!validConnector(name) || !displays.some(function(display) { return display.name === name })) return "invalid"
    var number = Number(value)
    if (!isFinite(number) || number < 1 || number > 100) return "invalid"
    number = Math.round(number)
    if (monitorBarMinimum(name) === number && monitorBarMinimums[name] !== undefined) return "ok"
    var next = Object.assign({}, monitorBarMinimums)
    next[name] = number
    monitorBarMinimums = next
    return "ok"
  }

  function monitorBarMaximumContent(name) {
    var minimum = Math.max(1, Math.ceil(Style.font.body))
    var fallback = Math.max(minimum,
      monitorBarRenderedHeight(name) - Math.ceil(Style.spacing.sm) * 2)
    var value = Number(monitorBarMaximumContents && monitorBarMaximumContents[name])
    return isFinite(value) ? Math.max(minimum, Math.min(fallback, Math.round(value))) : fallback
  }

  function reportMonitorBarMaximumContent(name, value) {
    if (!validConnector(name) || !displays.some(function(display) { return display.name === name })) return "invalid"
    var number = Number(value)
    if (!isFinite(number) || number < 1 || number > 1000) return "invalid"
    number = Math.round(number)
    if (monitorBarMaximumContent(name) === number && monitorBarMaximumContents[name] !== undefined) return "ok"
    var next = Object.assign({}, monitorBarMaximumContents)
    next[name] = number
    monitorBarMaximumContents = next
    return "ok"
  }

  // Station's own bar draws its logo without a saved row, so that disabling the plugin
  // unloads it. A hosted bar draws only saved rows, so there the logo needs one.
  function reconcileActiveBarLayout() {
    var shellBar = hostConfig ? (hostConfig.bar || hostConfig) : null
    if (!activeShellBar()
        || !shellBar.layout || typeof shellBar.layout !== "object"
        || typeof publishHost !== "function") return false
    function isStation(entry) { return BarModel.entryId(entry) === "yakumy.station" }
    function rowIn(layout) {
      return BarModel.sections.some(function(section) {
        return Array.isArray(layout[section]) && layout[section].some(isStation)
      })
    }
    // Bar.qml's report is current where this owner's copy can be a write behind.
    var found = reportedLayout ? reportedLayout.row : rowIn(shellBar.layout)
    var hosted = reportedLayout ? reportedLayout.chosen !== "" : !!hostBar
    if (found === hosted) return false
    publishHost(function(scoped) {
      if (!scoped.bar || typeof scoped.bar !== "object"
          || !scoped.bar.layout || typeof scoped.bar.layout !== "object") return
      // The edit is made on the shell's current config, so decide again on it.
      var hosted = typeof scoped.bar.stationHost === "string" && scoped.bar.stationHost !== ""
      if (rowIn(scoped.bar.layout) === hosted) return
      if (hosted) {
        if (!Array.isArray(scoped.bar.layout.left)) scoped.bar.layout.left = []
        var left = scoped.bar.layout.left
        left.splice(left.findIndex(function(entry) { return BarModel.entryId(entry) === "omarchy.menu" }) + 1,
          0, { id: "yakumy.station" })
        return
      }
      ;BarModel.sections.forEach(function(section) {
        if (!Array.isArray(scoped.bar.layout[section])) return
        scoped.bar.layout[section] = scoped.bar.layout[section].filter(function(entry) { return !isStation(entry) })
      })
    })
    return true
  }

  function publishMonitorBar(name, next) {
    var changes = ({})
    changes[name] = next
    return publishMonitorBars(changes)
  }

  function publishMonitorBars(changes, menuPosition) {
    if (typeof publishHost !== "function" || !ownBar) return false
    var rows = parseJson(hostBarsSignature, {}), now = Date.now()
    Object.keys(changes || {}).forEach(function(name) {
      recordOwnWrite(name, rowText(name, rows[name]), rowText(name, changes[name]), now)
    })
    if (["top", "bottom", "left", "right"].indexOf(menuPosition) !== -1)
      recordOwnWrite("", globalBarPosition, menuPosition, now)
    return publishHost(function(scoped) {
      if (!scoped.bar || typeof scoped.bar !== "object") scoped.bar = {}
      scoped.bar.id = "yakumy.station"
      if (["top", "bottom", "left", "right"].indexOf(menuPosition) !== -1)
        scoped.bar.position = menuPosition
      if (!scoped.bar.monitors || typeof scoped.bar.monitors !== "object") scoped.bar.monitors = {}
      Object.keys(changes || {}).forEach(function(name) {
        var next = changes[name]
        scoped.bar.monitors[name] = {
          enabled: next.enabled, position: next.position, width: next.width, height: next.height,
          background: next.background, style: next.style, contentSize: next.contentSize
        }
      })
      if (scoped.bar.layout && typeof scoped.bar.layout === "object") {
        ;BarModel.sections.forEach(function(section) {
          if (!Array.isArray(scoped.bar.layout[section])) return
          scoped.bar.layout[section] = scoped.bar.layout[section].filter(function(entry) {
            return !entry || String(entry.id || "") !== "yakumy.station"
          })
        })
      }
    }) === true
  }

  function activeShellBar() {
    var shellBar = hostConfig ? (hostConfig.bar || hostConfig) : null
    return !!shellBar && String(shellBar.id || "") === "yakumy.station"
  }

  // Station's per-monitor bars are what the shell shows, not a hosted bar.
  function activeStationBar() { return ownBar && activeShellBar() }

  function deferMonitorBarPublish(name, next) {
    var pending = Object.assign({}, pendingMonitorBars)
    pending[name] = {
      enabled: next.enabled, position: next.position, width: next.width, height: next.height,
      background: next.background, style: next.style, contentSize: next.contentSize
    }
    pendingMonitorBars = pending
  }

  function flushPendingMonitorBars() {
    if (panelWanted || !Object.keys(pendingMonitorBars).length) return false
    var pending = pendingMonitorBars
    if (!publishMonitorBars(pending)) return false
    pendingMonitorBars = ({})
    return true
  }

  function syncFocusedBarMenu() {
    if (!configLoaded || panelWanted || !activeStationBar()) return
    // Do not overwrite an external menu request awaiting its deferred handler.
    if (!lastGlobalBarPosition || globalBarPosition !== lastGlobalBarPosition) return
    var name = focusedBarScreenName
    if (!validConnector(name) || !displays.some(function(display) { return display.name === name })) return
    var position = monitorBar(name).position
    if (position === globalBarPosition) return
    var bars = Object.assign({}, preferences || {})
    var changed = false
    displays.forEach(function(display) {
      if (!validConnector(display.name) || bars[display.name]) return
      bars[display.name] = monitorBar(display.name)
      changed = true
    })
    if (changed) {
      persistPreferences(bars)
    }
    // Keep the stock menu's current edge aligned with focus, without treating
    // our own mirror as a request to move another monitor.
    lastGlobalBarPosition = position
    if (!publishMonitorBars(bars, position)) lastGlobalBarPosition = globalBarPosition
  }

  function syncGlobalBarPosition() {
    var next = globalBarPosition
    if (!next) return
    if (ownEcho("", next, Date.now())) return
    var previous = lastGlobalBarPosition
    lastGlobalBarPosition = next
    // Initial attachment must preserve independently saved monitor positions.
    if (!previous) { syncFocusedBarMenu(); return }
    if (previous === next || !configLoaded || !activeStationBar()) return
    applyBarMenuPosition(focusedBarScreenName, next, previous)
  }

  function applyBarMenuPosition(name, position, previous) {
    if (!validConnector(name) || !displays.some(function(display) { return display.name === name })) return "invalid"
    if (["top", "bottom", "left", "right"].indexOf(position) === -1) return "invalid"
    if (!configLoaded || !activeStationBar()) return "unavailable"
    lastGlobalBarPosition = position
    var names = Object.keys(preferences || {})
    displays.forEach(function(display) {
      if (names.indexOf(display.name) === -1) names.push(display.name)
    })
    var bars = Object.assign({}, preferences || {})
    names.forEach(function(connector) {
      if (!validConnector(connector)) return
      var next = monitorBar(connector)
      // Omarchy has already changed the fallback. Materialize inherited edges
      // from the previous value so an unconfigured peer does not move with it.
      if (!bars[connector]) next.position = previous
      if (connector === name) next.position = position
      bars[connector] = next
      // Replace any older deferred position so closing a panel cannot undo it.
      deferMonitorBarPublish(connector, next)
    })
    persistPreferences(bars)
    if (panelWanted) retainPanel("")
    if (typeof publishHost !== "function") return "unsupported"
    flushPendingMonitorBars()
    return "ok"
  }

  // A hosted bar draws one edge on every monitor, so an arrow moves all of them and
  // writes the shell's one `bar.position`. Like Station's own controls, the write waits
  // for the panel to close: a shell.json write rebuilds the bar and could take the panel
  // with it.
  function setHostedBarPosition(position) {
    if (["top", "bottom", "left", "right"].indexOf(position) === -1) return "invalid"
    if (ownBar) return "unavailable"
    if (position === hostedBarPosition) { pendingHostedPosition = ""; return "ok" }
    pendingHostedPosition = position
    if (!panelWanted) flushPendingHostedPosition()
    return "ok"
  }

  function flushPendingHostedPosition() {
    if (!pendingHostedPosition || ownBar || typeof publishHost !== "function") return false
    var position = pendingHostedPosition
    return publishHost(function(scoped) {
      if (!scoped.bar || typeof scoped.bar !== "object") scoped.bar = {}
      scoped.bar.position = position
    }) === true
  }

  // Every setter ends here: save the row, then publish it to the host or defer that.
  function commitMonitorBar(name, next, syncLayers) {
    if (!ownBar) return "hosted"
    if (panelWanted) retainPanel("bar")
    var bars = Object.assign({}, preferences || {})
    bars[name] = next
    persistPreferences(bars)
    if (syncLayers) requestLayerSync()
    // Once Station's full bar is active, Bar.qml consumes the detached config
    // snapshot above. Do not feed the same edit through shell.json while the
    // panel is open: the write rebuilds every widget on every monitor, and can
    // recreate the full bar and the panel with it. Keep shell.json as a durable
    // mirror, but update it after an ordinary close. The first edit still
    // publishes immediately because it must select Station's full-bar entry and
    // retire the old widget row atomically.
    if (activeStationBar() && panelWanted) {
      if (typeof publishHost !== "function") return "unsupported"
      deferMonitorBarPublish(name, next)
      return "ok"
    }
    return publishMonitorBar(name, next) ? "ok" : "unsupported"
  }

  function setMonitorBarPosition(name, position) {
    if (!validConnector(name) || ["top", "bottom", "left", "right"].indexOf(position) === -1) return "invalid"
    if (!displays.some(function(display) { return display.name === name })) return "invalid"
    var next = monitorBar(name)
    next.position = position
    return commitMonitorBar(name, next, false)
  }

  function setMonitorBarEnabled(name, enabled) {
    if (!validConnector(name) || typeof enabled !== "boolean") return "invalid"
    var display = displays.find(function(item) { return item.name === name })
    if (!display) return "invalid"
    if (!enabled && display.enabled) {
      var survivor = displays.some(function(item) {
        return item.name !== name && item.enabled && monitorBar(item.name).enabled
      })
      if (!survivor) return "last-bar"
    }
    var next = monitorBar(name)
    next.enabled = enabled
    return commitMonitorBar(name, next, true)
  }

  function setMonitorBarWidth(name, width) {
    if (!validConnector(name) || !displays.some(function(display) { return display.name === name })) return "invalid"
    var number = Number(width)
    if (!isFinite(number) || number < 1 || number > 100) return "invalid"
    var next = monitorBar(name)
    next.width = Math.round(number)
    return commitMonitorBar(name, next, false)
  }

  function setMonitorBarHeight(name, height) {
    if (!validConnector(name) || !displays.some(function(display) { return display.name === name })) return "invalid"
    var number = Number(height)
    if (!isFinite(number) || number < 1 || number > monitorBarMaximumHeight(name)) return "invalid"
    var next = monitorBar(name)
    next.height = Math.round(number)
    return commitMonitorBar(name, next, false)
  }

  function setMonitorBarBackground(name, background) {
    if (!validConnector(name) || !displays.some(function(display) { return display.name === name })) return "invalid"
    if (["solid", "transparent", "blur"].indexOf(background) === -1) return "invalid"
    var next = monitorBar(name)
    next.background = background
    return commitMonitorBar(name, next, true)
  }

  function setMonitorBarStyle(name, style) {
    if (!validConnector(name) || !displays.some(function(display) { return display.name === name })) return "invalid"
    if (["default", "pill"].indexOf(style) === -1) return "invalid"
    var next = monitorBar(name)
    next.style = style
    return commitMonitorBar(name, next, false)
  }

  function setMonitorBarContentSize(name, contentSize) {
    if (!validConnector(name) || !displays.some(function(display) { return display.name === name })) return "invalid"
    var number = Number(contentSize)
    var minimum = Math.max(1, Math.ceil(Style.font.body))
    if (!isFinite(number) || number < minimum || number > monitorBarMaximumContent(name)) return "invalid"
    var next = monitorBar(name)
    next.contentSize = Math.round(number)
    return commitMonitorBar(name, next, false)
  }
}
