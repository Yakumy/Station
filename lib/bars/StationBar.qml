import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Ui as Ui
import qs.Commons
import qs.Commons as Commons
import "../panel" as PanelUi
import "../stations/Grid.js" as Grid

Item {
  id: root
  property var bar: null
  property int stationNumber: 1
  property var stationApps: ({})
  // Compact "off" lists every available number, "hover" shows the current one and
  // reveals the rest on hover, "on" shows the current one only. Open apps appear
  // next to the numbers in "off" and "hover".
  property string compactMode: "hover"
  property bool showOpenApps: true
  // Repetitive and Non-repetitive show this bar's output: its own numbers, the one
  // it shows, and its apps. Station mode shows the station, the same on every bar.
  property var workspaceMap: null
  property var workspaceApps: ({})
  property string indicatorStyle: "prefixed"
  // The numerals bjarneo's kanji-workspaces widget paints, in workspace order.
  readonly property var kanjiNumerals: ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
  // A screen can outlive its Hyprland monitor during a dock change. Keep
  // output ownership independent of the monitor used for the active marker.
  readonly property string screenName: {
    if (bar && "targetScreenName" in bar && bar.targetScreenName) return bar.targetScreenName
    var window = root.QsWindow.window
    return window && window.screen ? String(window.screen.name || "") : ""
  }
  readonly property var hyprMonitor: {
    if (!screenName) return null
    var monitors = Hyprland.monitors.values
    for (var i = 0; i < monitors.length; i++)
      if (monitors[i].name === screenName) return monitors[i]
    return null
  }
  readonly property int outputIndex: workspaceMap && Array.isArray(workspaceMap.outputs)
    ? workspaceMap.outputs.indexOf(screenName) : -1
  readonly property bool perOutput: Grid.mode(workspaceMap) !== "station" && outputIndex !== -1
  readonly property var ownNumbers: perOutput ? Grid.numbers(workspaceMap, outputIndex) : []
  readonly property int activeWorkspaceId: hyprMonitor && hyprMonitor.activeWorkspace ? hyprMonitor.activeWorkspace.id : -1
  // Station mode shows the focused output, so every bar agrees while the station
  // focuses its outputs. A native workspace change then updates the number with
  // the compositor event instead of waiting for follow focus and the station
  // batch to confirm it. An unmanaged output or an out-of-map workspace keeps the
  // confirmed station.
  readonly property var focusedHyprMonitor: Hyprland.focusedMonitor || null
  readonly property int focusedOutputIndex: workspaceMap && Array.isArray(workspaceMap.outputs)
    && focusedHyprMonitor ? workspaceMap.outputs.indexOf(String(focusedHyprMonitor.name || "")) : -1
  readonly property int liveWorkspaceId: perOutput ? activeWorkspaceId
    : (focusedOutputIndex !== -1 && focusedHyprMonitor.activeWorkspace
      ? focusedHyprMonitor.activeWorkspace.id : -1)
  readonly property int shownNumber: Grid.shownStation(liveWorkspaceId, workspaceMap,
    perOutput ? (ownNumbers[0] || 1) : stationNumber)
  readonly property var groupApps: perOutput ? (workspaceApps[screenName] || ({})) : stationApps
  function labelFor(number) {
    if (indicatorStyle === "number") return String(number)
    if (indicatorStyle === "roman") return ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][number - 1] || String(number)
    if (indicatorStyle === "kanji") return kanjiNumerals[number - 1] || String(number)
    return (perOutput ? "W" : "S") + number
  }
  // Nothing else refreshes per-monitor workspaces while Omarchy's indicator is
  // hidden. Quickshell credits a switch to the focused monitor only.
  Connections {
    target: Hyprland
    enabled: root.perOutput
    function onRawEvent(event) {
      var name = event ? String(event.name) : ""
      if (name === "workspacev2" || name === "moveworkspacev2" || name === "focusedmon"
          || name === "changeworkspaceid" || name === "monitoraddedv2" || name === "monitorremovedv2")
        Hyprland.refreshMonitors()
    }
  }
  // "both" on Omarchy's bar, where a plugin has one widget. Station's bar draws the
  // logo and the indicator as two.
  property string part: "both"
  readonly property bool showLogo: part !== "indicator"
  readonly property bool showIndicator: part !== "logo"
  property bool expanded: false
  property bool opened: false
  property alias anchorItem: logoButton
  signal pressed()
  signal stationSelected(int number)
  readonly property bool vertical: bar ? bar.vertical : false
  readonly property bool listed: compactMode !== "on"
  readonly property bool showApps: showOpenApps && listed
  readonly property bool alwaysOpen: compactMode === "off"
  // Every number is visible when Off lists them or On hover opens the drawer.
  readonly property bool allShown: alwaysOpen || expanded
  readonly property bool showExpander: compactMode === "hover"
  readonly property real barSize: bar ? bar.barSize : Style.bar.sizeHorizontal
  readonly property real contentFontSize: Style.font.body
  readonly property real rasterZoom: bar && "effectiveContentSize" in bar
    ? Math.max(1, Number(bar.effectiveContentSize) / Math.max(1, Math.ceil(Style.font.body))) : 1
  // Match Omarchy's status controls structurally: one iconSlot per control,
  // with zero spacing between slots in both orientations.
  readonly property real primarySlot: Style.bar.iconSlot
  readonly property real mainGap: 0
  // With open apps off, only numbers remain, so use Omarchy's own workspace gap:
  // one step between columns and two between rows.
  readonly property real stationGap: showApps ? Style.spacing.xl
    : (vertical ? Style.space(2) : Style.space(1))
  readonly property real labelGap: Style.spacing.xxs
  readonly property real appGap: Style.spacing.sm
  readonly property rect menuInk: menuTextMetrics.tightBoundingRect
  readonly property real logoSize: menuInk.height
  readonly property real inkCenter: menuReference.y + menuReference.baselineOffset + menuInk.y + logoSize / 2
  // Follow the painted station-label guide: its height limits horizontal bars,
  // and its width limits vertical bars. Kanji ink varies by numeral (一 is one
  // stroke, 十 fills the figure box), so a fixed full-height numeral keeps app
  // icons and the label baseline steady as the station changes.
  readonly property rect kanjiInk: indicatorMetrics.tightBoundingRect(kanjiNumerals[9])
  readonly property rect indicatorInk: indicatorStyle === "kanji"
    ? kanjiInk : indicatorMetrics.tightBoundingRect("S" + stationNumber)
  readonly property real appSize: vertical ? indicatorInk.width : indicatorInk.height
  readonly property var stations: {
    var numbers = Object.keys(groupApps || {}).map(Number)
    ownNumbers.forEach(function(number) { if (numbers.indexOf(number) === -1) numbers.push(number) })
    if (numbers.indexOf(shownNumber) === -1) numbers.push(shownNumber)
    return numbers.sort(function(a, b) { return a - b })
  }
  property int groupsRevision: 0
  readonly property var currentGroup: {
    var revision = groupsRevision
    return stationGroups.itemAt(stations.indexOf(shownNumber))
  }
  readonly property real currentOffset: currentGroup ? (vertical ? currentGroup.y : currentGroup.x) : 0
  property real revealProgress: listed && (alwaysOpen || expanded) ? 1 : 0
  readonly property real collapsedExtent: primarySlot
  readonly property real fullExtent: vertical ? groups.implicitHeight : groups.implicitWidth
  readonly property real revealExtent: collapsedExtent + Math.max(0, fullExtent - collapsedExtent) * revealProgress
  readonly property real logoExtent: showLogo ? primarySlot : 0
  readonly property real arrowExtent: primarySlot
  readonly property real leadingInset: 0
  readonly property real indicatorExtent: showIndicator ? mainGap + revealExtent + (showExpander ? mainGap + arrowExtent : 0) : 0
  readonly property real length: leadingInset + logoExtent + indicatorExtent
  implicitWidth: vertical ? barSize : length
  implicitHeight: vertical ? length : barSize
  onCompactModeChanged: if (compactMode !== "hover") expanded = false
  Behavior on revealProgress {
    // Exact stock tray drawer timing, including closing and interrupted motion.
    NumberAnimation { duration: 600; easing.type: Easing.OutCubic }
  }
  FontMetrics { id: menuMetrics; font.family: "omarchy"; font.pixelSize: root.contentFontSize }
  TextMetrics { id: menuTextMetrics; font: menuMetrics.font; text: "\ue900" }
  FontMetrics { id: indicatorMetrics; font.family: root.bar ? root.bar.fontFamily : Style.font.family; font.pixelSize: root.contentFontSize }
  TextMetrics { id: arrowMetrics; font.family: indicatorMetrics.font.family; font.pixelSize: root.contentFontSize; text: "\uf054" }

  // Where the menu's glyph is inked in a slot, which both parts line up with.
  Item {
    width: root.vertical ? root.barSize : root.primarySlot
    height: root.vertical ? root.primarySlot : root.barSize
    Text { id: menuReference; anchors.centerIn: parent; visible: false; text: "\ue900"; font: menuMetrics.font }
  }

  Ui.WidgetButton {
    id: logoButton
    visible: root.showLogo
    x: root.vertical ? 0 : root.leadingInset
    y: root.vertical ? root.leadingInset : 0
    bar: root.bar
    text: "Station"
    tooltipText: "Station"
    labelVisible: false
    hasVisualContent: true
    fixedWidth: root.vertical ? root.barSize : root.primarySlot
    fixedHeight: root.vertical ? root.primarySlot : root.barSize
    onPressed: root.pressed()
    PanelUi.StationMark {
      width: root.logoSize; height: width
      x: (parent.width - width) / 2
      y: root.inkCenter - height / 2
      tint: logoButton.foreground
    }
    Rectangle {
      visible: root.opened
      width: root.vertical ? Math.max(1, Style.space(2)) : parent.width
      height: root.vertical ? parent.height : Math.max(1, Style.space(2))
      x: root.vertical && root.bar.position === "right" ? 0 : parent.width - width
      y: root.vertical ? 0 : parent.height - height
      color: Commons.Color.accent
      radius: Style.cornerRadius
    }
  }

  Item {
    id: drawer
    objectName: "stationDrawer"
    visible: root.showIndicator
    x: root.vertical ? 0 : root.leadingInset + root.logoExtent + root.mainGap
    y: root.vertical ? root.leadingInset + root.logoExtent + root.mainGap : 0
    width: root.vertical ? root.barSize : root.revealExtent + (root.showExpander ? root.mainGap + root.arrowExtent : 0)
    height: root.vertical ? root.revealExtent + (root.showExpander ? root.mainGap + root.arrowExtent : 0) : root.barSize
    HoverHandler { onHoveredChanged: root.expanded = hovered && root.compactMode === "hover" }
    Item {
      id: viewport
      width: root.vertical ? root.barSize : root.revealExtent
      height: root.vertical ? root.revealExtent : root.barSize
      clip: true
      Grid {
        id: groups
        columns: root.vertical ? 1 : Math.max(1, root.stations.length)
        spacing: root.stationGap
        // Keep the current label mounted and opaque. Its natural position is
        // revealed as the preceding station groups slide out from behind it.
        x: root.vertical ? 0 : -root.currentOffset * (1 - root.revealProgress)
        y: root.vertical ? -root.currentOffset * (1 - root.revealProgress) : 0
        Repeater {
          id: stationGroups
          onItemAdded: root.groupsRevision++
          onItemRemoved: root.groupsRevision++
          model: root.stations
          delegate: Grid {
            id: group
            objectName: "stationGroup-" + modelData
            required property int modelData
            readonly property var apps: root.groupApps[modelData] || []
            columns: root.vertical ? 1 : 2
            // The hidden apps column must not leave its label gap behind.
            spacing: root.showApps ? root.labelGap : 0
            Ui.WidgetButton {
              id: stationButton
              objectName: "stationLabel-" + group.modelData
              bar: root.bar
              // Whenever every number is visible, Omarchy's tiling square stands
              // for the current one, whatever the indicator style, drawn by the
              // button at Omarchy's icon size.
              readonly property bool square: root.allShown && group.modelData === root.shownNumber
              readonly property bool current: group.modelData === root.shownNumber
              text: square ? "\udb85\udcfb" : root.labelFor(group.modelData)
              // As in Omarchy's indicator, an empty workspace that is not shown is
              // dimmed, so the current one reads as active.
              opacity: (current ? 1 : root.revealProgress) * (current || group.apps.length > 0 ? 1 : 0.5)
              Behavior on opacity { enabled: false }
              // MonitorBar routes module clicks through its own registered-target
              // hit test, which cannot see this drawer viewport's clip. A hidden
              // preceding station may otherwise extend left over the logo while
              // the current station is translated into the collapsed position.
              interactive: group.modelData === root.shownNumber || root.revealProgress > 0.99
              tooltipText: (root.perOutput ? "Workspace " : "Station ") + group.modelData
              labelVisible: square; hasVisualContent: true
              fixedWidth: root.vertical ? root.barSize : root.primarySlot
              fixedHeight: root.vertical ? root.primarySlot : root.barSize
              onPressed: root.stationSelected(group.modelData)
              Text {
                id: stationLabel
                objectName: "stationNumeral-" + group.modelData
                visible: !stationButton.square
                text: stationButton.text; font: indicatorMetrics.font; color: stationButton.foreground
                readonly property rect ink: indicatorMetrics.tightBoundingRect(text)
                // Kanji numerals keep a common baseline and vertical center;
                // their own ink (一 especially) is not a stable vertical guide.
                readonly property rect guide: root.indicatorStyle === "kanji" ? root.kanjiInk : ink
                x: (parent.width - ink.width) / 2 - ink.x
                // The CJK fallback font is taller than the bar font, so use the
                // rendered line's baseline rather than the bar font's ascent.
                y: root.inkCenter - guide.height / 2 - stationLabel.baselineOffset - guide.y
              }
            }
            Grid {
              visible: root.showApps && group.apps.length > 0
              opacity: root.revealProgress
              columns: root.vertical ? 1 : Math.max(1, group.apps.length)
              spacing: root.appGap
              Repeater {
                model: group.apps
                delegate: Ui.WidgetButton {
                  id: appButton
                  objectName: "stationApp-" + modelData.address
                  required property var modelData
                  bar: root.bar
                  text: modelData.title
                  tooltipText: (root.perOutput ? "Workspace " : "Station ") + group.modelData + ": " + modelData.title
                  // App targets are meaningful only after the drawer has reached
                  // its open geometry. This also keeps clipped targets from
                  // intercepting the logo during opening and closing.
                  interactive: root.revealProgress > 0.99
                  labelVisible: false; hasVisualContent: true
                  fixedWidth: root.vertical ? root.barSize : root.appSize
                  fixedHeight: root.vertical ? root.appSize : root.barSize
                  onPressed: root.stationSelected(group.modelData)
                  readonly property var entry: {
                    var entries = DesktopEntries.applications.values
                    return DesktopEntries.heuristicLookup(modelData.appId) || DesktopEntries.heuristicLookup(modelData.initialAppId)
                  }
                  Image {
                    id: appImage
                    width: root.appSize; height: width
                    x: (parent.width - width) / 2
                    y: root.vertical ? 0 : root.inkCenter - height / 2
                    readonly property bool stationRasterManaged: true
                    readonly property int rasterPixels: Math.max(1,
                      Math.ceil(width * Screen.devicePixelRatio * root.rasterZoom))
                    // Decode above the final physical size and mipmap down;
                    // render directly, without an intermediate effect texture.
                    sourceSize: Qt.size(Math.max(64, rasterPixels * 2), Math.max(64, rasterPixels * 2))
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    mipmap: true
                    source: (appButton.entry && appButton.entry.icon ? Quickshell.iconPath(appButton.entry.icon, true) : "")
                      || Quickshell.iconPath("application-x-executable", true)
                  }
                  Text {
                    anchors.centerIn: appImage
                    visible: appImage.status === Image.Error || appImage.source.toString() === ""
                    text: "□"; font: indicatorMetrics.font; color: appButton.foreground
                  }
                }
              }
            }
          }
        }
      }
    }
    Ui.WidgetButton {
      bar: root.bar
      visible: root.showExpander
      text: "\uf054"
      labelVisible: false; hasVisualContent: true
      objectName: "stationExpander"
      tooltipText: "Stations and open apps"
      x: root.vertical ? 0 : root.revealExtent + root.mainGap
      y: root.vertical ? root.revealExtent + root.mainGap : 0
      fixedWidth: root.vertical ? root.barSize : root.primarySlot
      fixedHeight: root.vertical ? root.primarySlot : root.barSize
      onPressed: root.expanded = !root.expanded
      Text {
        text: parent.text; font: indicatorMetrics.font; color: parent.foreground
        x: (parent.width - arrowMetrics.tightBoundingRect.width) / 2 - arrowMetrics.tightBoundingRect.x
        y: root.inkCenter - arrowMetrics.tightBoundingRect.height / 2 - indicatorMetrics.ascent - arrowMetrics.tightBoundingRect.y
        rotation: root.vertical ? 90 : 0
      }
    }
  }
}
