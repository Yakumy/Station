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
  // Omarchy's. Saved as shell.json's `bar.stationHost`, which Bar.qml reads at once.
  // null until the first start has seen which bars are installed, "" for Station's.
  // Until then Station's bars show, as they did before there was a choice.
  readonly property var hostBar: {
    var shellBar = hostConfig ? (hostConfig.bar || hostConfig) : null
    return shellBar && typeof shellBar.stationHost === "string" ? shellBar.stationHost : null
  }
  readonly property bool ownBar: !hostBar
  property string userBar: ""
  onHostBarChanged: Qt.callLater(reconcileActiveBarLayout)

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
  onHostBarsSignatureChanged: Qt.callLater(adoptHostBars)
  onGlobalBarPositionChanged: Qt.callLater(syncGlobalBarPosition)
  onFocusedBarScreenNameChanged: Qt.callLater(syncFocusedBarMenu)
  onPreferencesChanged: Qt.callLater(syncFocusedBarMenu)
  onConfigLoadedChanged: { Qt.callLater(syncFocusedBarMenu); Qt.callLater(adoptHostBars) }

  Timer {
    id: publishDelay
    interval: 250
    onTriggered: { root.flushPendingMonitorBars(); root.syncFocusedBarMenu() }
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

  function writeHostBar(id) {
    if (hostBar === id || typeof publishHost !== "function") return
    publishHost(function(scoped) {
      if (!scoped.bar || typeof scoped.bar !== "object") scoped.bar = {}
      scoped.bar.stationHost = id
    })
  }

  // `plugins` is the shell's listPlugins. Enabling Station has already replaced the
  // selected bar, so the only trace of the user's own bar is that it is installed.
  function chooseHostBar(plugins) {
    var own = (Array.isArray(plugins) ? plugins : []).filter(function(plugin) {
      return plugin && !plugin.firstParty && plugin.id !== "yakumy.station"
        && Array.isArray(plugin.kinds) && plugin.kinds.indexOf("bar") !== -1
        && BarModel.validPluginId(plugin.id)
    }).map(function(plugin) { return String(plugin.id) })
    // shortcut: with several bars installed Station cannot tell which was in use and
    // hosts none; set `bar.stationHost` by hand, and add a picker when someone has two.
    userBar = own.length === 1 ? own[0] : ""
    if (!activeShellBar()) return
    if (hostBar === null) writeHostBar(Object.keys(preferences || {}).length ? "" : userBar)
    else if (hostBar && hostBar !== "omarchy.bar" && own.indexOf(hostBar) === -1) writeHostBar("")
  }

  function setHostBar(hosted) {
    if (typeof publishHost !== "function" || !activeShellBar()) return "unsupported"
    writeHostBar(hosted ? (userBar || "omarchy.bar") : "")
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
    var found = BarModel.sections.some(function(section) {
      return Array.isArray(shellBar.layout[section]) && shellBar.layout[section].some(isStation)
    })
    if (found !== ownBar) return false
    var hosted = !ownBar
    publishHost(function(scoped) {
      if (!scoped.bar || typeof scoped.bar !== "object"
          || !scoped.bar.layout || typeof scoped.bar.layout !== "object") return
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

  // Every setter ends here: save the row, then publish it to the host or defer that.
  function commitMonitorBar(name, next, syncLayers) {
    if (hostBar) return "hosted"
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
