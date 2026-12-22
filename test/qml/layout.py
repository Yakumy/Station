"""Exercise the production layout component with Qt pointer events offscreen.

Only the Omarchy paint tokens/surface and preview compositor call are doubled.
The real QML drag handler, JS geometry, and display-owner setters run unchanged.
No live compositor input, monitor changes, or desktop configuration writes.
"""
from pathlib import Path
import shutil
import os
import subprocess
import tempfile

repo = Path(__file__).resolve().parents[2]
service = (repo / 'lib/displays/DisplayController.qml').read_text()
start = service.index('  function setDisplayPosition(')
end = service.index('\n  function ', start + 1)
setter = service[start:end]
for name in ('setDisplayValue', 'setResizedDisplayValue', 'setDisplayTransform', 'setDisplayEnabled', 'displayEnabled'):
    start = service.index('  function ' + name + '(')
    end = service.index('\n  function ', start + 1)
    # A comment before the next function must not run into the next setter.
    setter += '\n' + service[start:end]
# The setter gates on the same editable flag the display owner declares, so the
# probe has to declare it too or the real function throws.
editable = next(line for line in service.splitlines() if 'property bool draftEditable' in line).strip()
with tempfile.TemporaryDirectory(prefix='station-layout-test-') as directory:
    root = Path(directory)
    probe = root / 'Probe'
    probe.mkdir()
    shutil.copytree(repo / "lib", probe, dirs_exist_ok=True)
    ui = root / 'qs' / 'Ui'
    commons = root / 'qs' / 'Commons'
    ui.mkdir(parents=True)
    commons.mkdir(parents=True)
    (ui / 'qmldir').write_text('module qs.Ui\nBorderSurface 1.0 BorderSurface.qml\n')
    (ui / 'BorderSurface.qml').write_text('import QtQuick\nRectangle { property var borderSpec }\n')
    (commons / 'qmldir').write_text('module qs.Commons\nsingleton Style 1.0 Style.qml\nsingleton Color 1.0 Color.qml\nsingleton Border 1.0 Border.qml\n')
    (commons / 'Style.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
  property var spacing: ({xs: 3, sm: 4, md: 8, xl: 10, xxs: 2, xxl: 12, popupRowHeight: 24, hairline: 1, controlPaddingX: 8})
  property var bar: ({sizeHorizontal: 26, sizeVertical: 26})
  property int cornerRadius: 0
  property int normalBorderWidth: 1
  property var font: ({family: "monospace", caption: 12, body: 12, title: 14, display: 24})
  function space(n) { return n * 5 / 6 }
  function duration(ms) { return ms }
  property color selectedAccentFill: "white"
  function normalFillFor(foreground, accent) { return foreground }
}
''')
    (commons / 'Color.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
  property QtObject popups: QtObject { property color background: "black"; property color border: "white"; property color text: "white" }
  property QtObject menu: QtObject { property color background: "black"; property color text: "white"; property color border: "white"; property color selectedBackground: "grey"; property color selectedText: "white" }
  property string accent: "white"
  property string urgent: "red"
}
''')
    (commons / 'Border.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
  function surfaceSpec() { return {} }
  function controlSpec() { return {} }
  function flat(color, width) { return { color: color, width: width } }
}
''')
    (root / 'tst_layout.qml').write_text('''import QtQuick
import QtTest
import qs.Commons
import "Probe/panel" as PanelUi
import "Probe/bars" as Bars
import "Probe/displays" as Displays
import "Probe/displays/Model.js" as Model
import "Probe/displays/MonitorsLua.js" as MonitorsLua
Item {
  width: 567; height: 240
  QtObject {
    id: service
    property string state: "idle"
    readonly property string operationState: state
    property bool previewBusy: false
    property string draftMode: "extend"
    property string draftSingleTarget: ""
    property string draftMirrorSource: ""
    property string layoutError: ""
    function reportError(message) { layoutError = message }
    ''' + editable + '''
    property var displayDraft: []
    property var bars: ({})
    property int previews: 0
    property int writes: 0
    onDisplayDraftChanged: writes++
    function roleOf(name) {
      for (var i = 0; i < displayDraft.length; i++) if (displayDraft[i].name === name) return i
      return -1
    }
    function monitorBar(name) { return bars[name] || {enabled: true, position: "top", width: 100, height: 0, background: "solid", style: "default", contentSize: 0} }
    function monitorBarMinimum(name) { return 1 }
    function monitorBarMaximumHeight(name) { return 108 }
    function setMonitorBarPosition(name, position) {}
    property var barCalls: []
    property bool refuseBar: false
    property string hostBar: "omarchy.bar"
    property string hostedBarPosition: "top"
    property var hostedCalls: []
    function setHostedBarPosition(position) {
      hostedCalls = hostedCalls.concat([position])
      hostedBarPosition = position
      return "ok"
    }
    function setMonitorBarEnabled(name, enabled) {
      barCalls = barCalls.concat([name + ":" + enabled])
      if (refuseBar) return "last-bar"
      var next = Object.assign({}, bars)
      next[name] = Object.assign({}, monitorBar(name), { enabled: enabled })
      bars = next
      return "ok"
    }
''' + setter + '''
    function previewLayout() {
      if (Model.layoutOverlaps(displayDraft).length) throw new Error("Displays overlap")
      previews++
      state = "previewing"
    }
  }
  Flickable {
    id: panelScroll
    width: 567; height: 180
    contentWidth: width; contentHeight: 420
    clip: true
    Displays.DisplayLayout { id: layout; width: panelScroll.width; service: service }
  }
  QtObject {
    id: barPanelRoot
    property var service: service
    property real regionPadH: Style.space(24)
    property real disabledOpacity: 0.5
    property real space2: 2
    property real space4: 4
  }
  Bars.BarLayout {
    id: barLayout
    width: 567; height: 370
    tokens: barPanelRoot; service: service
    visible: false
  }
  PanelUi.ToggleSwitch {
    id: styleSwitch
    x: 500; y: 200
    property int toggleCount: 0
    onToggled: { toggleCount++; checked = !checked }
  }
  TestCase {
    name: "DisplayLayout"; when: windowShown
    function initTestCase() { failOnWarning(/.*/) }
    function init() {
      service.state = "idle"
      service.hostBar = "omarchy.bar"
      service.hostedBarPosition = "top"
      service.hostedCalls = []
      barLayout.hosted = false
      barLayout.barToggleError = ""
      panelScroll.cancelFlick()
      panelScroll.contentY = 0
      layout.selectedDisplayName = ""
      layout.zoomFactor = 1; layout.panX = 0; layout.panY = 0
      service.displayDraft = [
        {name:"eDP-1", x:0, y:1200, width:1920, height:1080, scale:1, transform:0, enabled:true, lane:1},
        {name:"HDMI-A-2", x:0, y:0, width:1920, height:1200, scale:1, transform:0, enabled:true, lane:2}
      ]
      service.previews = 0; service.writes = 0
      wait(10)
    }
    function card(name) {
      for (var i = 0; i < layout.children.length; i++)
        if (layout.children[i].modelData && layout.children[i].modelData.name === name) return layout.children[i]
      fail("Missing card " + name)
    }
    function barSwitch(name) {
      var found = findChild(barCard(name), "barEnabledSwitch")
      verify(found !== null)
      return found
    }
    function resetBars() {
      barLayout.applyPendingBar()
      service.bars = ({}); service.barCalls = []; service.refuseBar = false
    }
    function test_switch_tracks_live_roundness_and_respects_click_ownership() {
      styleSwitch.checked = false; styleSwitch.toggleCount = 0
      styleSwitch.interactive = true; styleSwitch.busy = false
      var track = findChild(styleSwitch, "switchTrack")
      var knob = findChild(styleSwitch, "switchKnob")
      for (var i = 0; i < 3; i++) {
        Style.cornerRadius = [0, 4, 12][i]
        compare(track.radius, Style.cornerRadius)
        compare(knob.radius, Style.cornerRadius)
      }
      Style.cornerRadius = 0
      mouseClick(styleSwitch, styleSwitch.width / 2, styleSwitch.height / 2)
      compare(styleSwitch.checked, true)
      compare(styleSwitch.toggleCount, 1)
      styleSwitch.busy = true
      mouseClick(styleSwitch, styleSwitch.width / 2, styleSwitch.height / 2)
      compare(styleSwitch.toggleCount, 1, "Busy clicks do not toggle")
      styleSwitch.busy = false; styleSwitch.interactive = false
      mouseClick(styleSwitch, styleSwitch.width / 2, styleSwitch.height / 2)
      compare(styleSwitch.toggleCount, 1, "Settings rows own their clicks")
      styleSwitch.interactive = true
    }
    function test_bar_switch_moves_before_the_bar_change_applies() {
      resetBars()
      var control = barSwitch("HDMI-A-2")
      compare(control.checked, true)
      control.toggled()
      compare(control.checked, false, "The switch answers the click at once")
      compare(service.barCalls.length, 0, "Rebuilding a bar must wait for the throw")
      tryVerify(function() { return service.barCalls.length === 1 }, 1000)
      compare(service.barCalls[0], "HDMI-A-2:false")
      compare(barSwitch("HDMI-A-2").checked, false)
      resetBars()
    }
    function test_bar_switch_returns_when_the_service_refuses() {
      resetBars()
      service.refuseBar = true
      var control = barSwitch("HDMI-A-2")
      control.toggled()
      compare(control.checked, false)
      barLayout.applyPendingBar()
      compare(service.barCalls.length, 1)
      compare(control.checked, true, "A refused change moves the switch back")
      compare(barLayout.barToggleError, "At least one bar must stay on. Turn on another bar first.")
      service.refuseBar = false
      barLayout.requestBarEnabled("HDMI-A-2", true)
      barLayout.applyPendingBar()
      compare(barLayout.barToggleError, "", "A successful edit clears the refusal")
      resetBars()
    }
    function test_bar_switch_coalesces_and_never_drops_another_monitor() {
      resetBars()
      var hdmi = barSwitch("HDMI-A-2"), edp = barSwitch("eDP-1")
      hdmi.toggled()
      hdmi.toggled()
      compare(hdmi.checked, true)
      compare(service.barCalls.length, 0)
      edp.toggled()
      compare(service.barCalls.length, 1, "A second monitor flushes the first change")
      compare(service.barCalls[0], "HDMI-A-2:true")
      barLayout.applyPendingBar()
      compare(service.barCalls[1], "eDP-1:false")
      resetBars()
    }
    function test_hosted_arrow_turns_every_monitor_at_once() {
      init()
      service.displayDraft = [
        {name:"eDP-1", x:0, y:0, width:1920, height:1080, scale:1, transform:0, enabled:true, lane:1},
        {name:"HDMI-A-2", x:1920, y:0, width:1920, height:1080, scale:1, transform:0, enabled:true, lane:2}
      ]
      barLayout.hosted = true
      service.hostedBarPosition = "right"
      wait(10)
      compare(barCard("eDP-1").barSetting.position, "right")
      compare(barCard("HDMI-A-2").barSetting.position, "right")
      var arrow = findChild(barCard("HDMI-A-2"), "barPositionArrowArea-HDMI-A-2-bottom")
      verify(arrow !== null)
      barLayout.requestBarPosition("HDMI-A-2", "bottom")
      compare(service.hostedCalls.join(), "bottom")
      compare(barCard("eDP-1").barSetting.position, "bottom", "Both monitors move together")
      compare(barCard("HDMI-A-2").barSetting.position, "bottom", "Both monitors move together")
    }
    function test_hosted_switch_reports_the_option_is_unavailable() {
      init()
      service.displayDraft = [
        {name:"eDP-1", x:0, y:0, width:1920, height:1080, scale:1, transform:0, enabled:true, lane:1},
        {name:"HDMI-A-2", x:1920, y:0, width:1920, height:1080, scale:1, transform:0, enabled:true, lane:2}
      ]
      barLayout.hosted = true
      barLayout.visible = true
      wait(10)
      var control = barSwitch("HDMI-A-2")
      control.toggled()
      wait(10)
      compare(barLayout.barToggleError, "This option is not available in Omarchy bar.")
      var message = findChild(barLayout, "barToggleError")
      verify(message !== null, "the refused hosted switch has an error line")
      verify(message.visible, "the error line is visible")
      compare(String(message.color), "#ff0000")
      fuzzyCompare(message.x, barLayout.pad, 0.51)
      verify(message.mapToItem(barLayout, 0, message.height).y <= barLayout.height + 0.01)
      compare(service.barCalls.length, 0, "The switch changes nothing in a hosted bar")
      compare(control.checked, true)
      barLayout.visible = false
    }
    function barCard(name) {
      for (var i = 0; i < barLayout.children.length; i++)
        if (barLayout.children[i].modelData && barLayout.children[i].modelData.name === name) return barLayout.children[i]
      fail("Missing bar card " + name)
    }
    function move(name, x, y) {
      var target = card(name), display = target.modelData
      mouseDrag(layout, target.x + target.width / 2, target.y + target.height * 0.8,
        (x - display.x) * layout.zoom, (y - display.y) * layout.zoom, Qt.LeftButton, Qt.NoModifier, 5)
      compare(service.writes, 1, "Both axes must publish in one model update")
      compare(service.previews, 1, "Preview must survive rebuilding the delegate")
      var changed = service.displayDraft.filter(function(d) { return d.name === name })[0]
      compare(changed.x, x); compare(changed.y, y)
      compare(Model.layoutOverlaps(service.displayDraft).length, 0)
    }
    function test_horizontal_right() { move("HDMI-A-2", 1920, 1200) }
    function test_horizontal_left_negative() { move("HDMI-A-2", -1920, 1200) }
    function test_horizontal_with_unequal_heights_accepts_a_centered_offset() {
      var target = card("HDMI-A-2"), display = target.modelData
      mouseDrag(layout, target.x + target.width / 2, target.y + target.height * 0.8,
        (1920 - display.x) * layout.zoom, (1140 - display.y) * layout.zoom,
        Qt.LeftButton, Qt.NoModifier, 5)
      compare(service.writes, 1)
      compare(service.previews, 1)
      var changed = service.displayDraft.filter(function(d) { return d.name === "HDMI-A-2" })[0]
      compare(changed.x, 1920, "The side edge must remain attached")
      verify(changed.y > 1080 && changed.y < 1200,
        "The cross-axis offset must remain between corner alignments")
      compare(changed.y % 10, 0, "The free cross-axis offset stays on the logical grid")
      compare(Model.layoutOverlaps(service.displayDraft).length, 0)
    }
    function test_vertical_below() { move("HDMI-A-2", 0, 2280) }
    function test_vertical_drag_is_not_stolen_by_panel_scroll() {
      move("HDMI-A-2", 0, 2280)
      compare(panelScroll.contentY, 0)
    }
    function test_click_only_selects() {
      var target = card("HDMI-A-2")
      mouseClick(target, target.width / 2, target.height / 2)
      compare(service.previews, 0); compare(service.writes, 0)
    }
    function test_monitor_heading_is_inside_display_card() {
      var target = card("HDMI-A-2")
      var identity = findChild(target, "monitorIdentity-HDMI-A-2")
      var name = findChild(target, "monitorName-HDMI-A-2")
      var separator = findChild(target, "monitorRoleSeparator-HDMI-A-2")
      var menu = findChild(target, "monitorRoleMenu")
      verify(identity !== null && name !== null && separator !== null && menu !== null)
      var identityPos = identity.mapToItem(target, 0, 0)
      var namePos = name.mapToItem(target, 0, 0)
      var separatorPos = separator.mapToItem(target, 0, 0)
      var menuPos = menu.mapToItem(target, 0, 0)
      verify(namePos.x > 0 && namePos.y > 0)
      fuzzyCompare(identityPos.x + identity.width / 2, target.width / 2, 0.51)
      fuzzyCompare(namePos.y + name.height / 2, menuPos.y + menu.height / 2, 0.51)
      fuzzyCompare(separatorPos.y + separator.height / 2, menuPos.y + menu.height / 2, 0.51)
      compare(separator.text, "|")
      fuzzyCompare(namePos.y + name.height / 2, target.height / 2, 0.51)
      verify(menuPos.y >= 0 && menuPos.y + menu.height <= target.height)
    }
    function test_card_off_survives_delegate_destruction() {
      var menu = findChild(card("HDMI-A-2"), "monitorRoleMenu")
      verify(menu !== null)
      menu.changed("off")
      compare(service.previews, 1, "Off must start preview even when the model destroys its menu")
      compare(service.writes, 1)
      compare(service.displayDraft[1].enabled, false)
    }
    function test_drag_after_revert() {
      move("HDMI-A-2", 1920, 1200)
      init() // the service republishes the old geometry on Revert
      move("HDMI-A-2", -1920, 1200)
    }
    function test_edge_snap_in_screen_pixels() { moveNearEdge() }
    function moveNearEdge() {
      var target = card("HDMI-A-2")
      var dx = 1920 * layout.zoom - 7, dy = 1200 * layout.zoom
      mouseDrag(layout, target.x + target.width/2, target.y + target.height * 0.8,
        dx, dy, Qt.LeftButton, Qt.NoModifier, 5)
      compare(service.displayDraft[1].x, 1920); compare(service.displayDraft[1].y, 1200)
      compare(service.previews, 1)
    }
    function test_scaled_rotated_selected_mode() {
      var displays = service.displayDraft.slice()
      displays[1] = Object.assign({}, displays[1], {mode:"2560x1440@60.00Hz", scale:2, transform:1})
      service.displayDraft = displays
      service.writes = 0; wait(10)
      fuzzyCompare((card("HDMI-A-2").width + layout.monitorGap) / layout.zoom, 720, 0.01)
      fuzzyCompare((card("HDMI-A-2").height + layout.monitorGap) / layout.zoom, 1280, 0.01)
      move("HDMI-A-2", 1920, 1200)
    }
    function test_three_large_displays_fit() {
      service.displayDraft = [0,1,2].map(function(i) {
        return {name:"DP-" + (i+1), x:i*3840, y:0, width:3840, height:2160, scale:1, transform:0, enabled:true, lane:i+1}
      })
      wait(10)
      for (var i=0;i<3;i++) {
        var target=card("DP-"+(i+1))
        verify(target.x >= layout.horizontalInset - 0.01)
        verify(target.x + target.width <= layout.width - layout.horizontalInset + 0.01)
        verify(target.y >= layout.verticalInset - 0.01)
        verify(target.y + target.height <= layout.height - layout.verticalInset + 0.01)
      }
    }
    function test_four_reported_displays_fit_and_offer_four_roles() {
      // Issue #14: the reporter's monitors, two of them rotated, around an ultrawide.
      service.displayDraft = [
        {name:"HDMI-A-1", x:3713, y:1440, width:1920, height:1080, scale:1, transform:0, enabled:true, lane:1},
        {name:"DP-1", x:6440, y:-355, width:1920, height:1080, scale:1, transform:3, enabled:true, lane:2},
        {name:"DP-2", x:1920, y:-233, width:1920, height:1080, scale:1, transform:1, enabled:true, lane:3},
        {name:"DP-3", x:3000, y:0, width:3440, height:1440, scale:1, transform:0, enabled:true, lane:4}
      ]
      wait(10)
      var names = ["HDMI-A-1", "DP-1", "DP-2", "DP-3"]
      for (var i=0;i<names.length;i++) {
        var target=card(names[i])
        verify(target !== null, names[i])
        verify(target.x >= layout.horizontalInset - 0.01)
        verify(target.x + target.width <= layout.width - layout.horizontalInset + 0.01)
        verify(target.y >= layout.verticalInset - 0.01)
        verify(target.y + target.height <= layout.height - layout.verticalInset + 0.01)
      }
      var menu = findChild(card("DP-3"), "monitorRoleMenu")
      compare(menu.value, "3")
      compare(menu.options.map(function(option) { return option.label }).join(), "1,2,3,4,Turn off")
    }
    function test_adjacent_displays_have_the_compact_visual_gap() {
      service.displayDraft = [
        {name:"eDP-1", x:0, y:0, width:1920, height:1080, scale:1, transform:0, enabled:true, lane:1},
        {name:"HDMI-A-2", x:1920, y:0, width:1920, height:1080, scale:1, transform:0, enabled:true, lane:2}
      ]
      wait(10)
      var first = card("eDP-1"), second = card("HDMI-A-2")
      fuzzyCompare(second.x - first.x - first.width, layout.monitorGap, 0.01)
    }
    function test_adjacent_bar_cards_have_the_compact_visual_gap() {
      service.displayDraft = [
        {name:"eDP-1", x:0, y:0, width:1920, height:1080, scale:1, transform:0, enabled:true, lane:1},
        {name:"HDMI-A-2", x:1920, y:0, width:1920, height:1080, scale:1, transform:0, enabled:true, lane:2}
      ]
      wait(10)
      var first = barCard("eDP-1"), second = barCard("HDMI-A-2")
      fuzzyCompare(second.x - first.x - first.width, barLayout.monitorGap, 0.01)
    }
    function test_bar_preview_centers_monitor_name_and_clears_every_card_edge() {
      service.displayDraft = [
        {name:"eDP-1", x:0, y:0, width:1920, height:1080, scale:1, transform:0, enabled:true, lane:1}
      ]
      var positions = ["top", "right", "bottom", "left"]
      for (var position of positions) {
        service.bars = {"eDP-1": {enabled:true, position:position, width:100, height:1000, background:"solid", style:"default", contentSize:12}}
        service.displayDraft = service.displayDraft.slice()
        wait(10)
        var target = barCard("eDP-1")
        var preview = findChild(target, "barPreview-eDP-1")
        var identity = findChild(target, "barMonitorIdentity-eDP-1")
        var name = findChild(target, "monitorName-eDP-1")
        var control = findChild(target, "barEnabledSwitch")
        verify(preview !== null && identity !== null && name !== null && control !== null)
        fuzzyCompare(identity.x + identity.width / 2, target.width / 2, 0.51)
        fuzzyCompare(identity.y + identity.height / 2, target.height / 2, 0.51)
        verify(control.y >= name.y + name.height)
        fuzzyCompare(name.x + name.width / 2, control.x + control.width / 2, 0.51)
        verify(preview.x >= barLayout.barEdgeGap - 0.01)
        verify(preview.x + preview.width <= target.width - barLayout.barEdgeGap + 0.01)
        verify(preview.y >= barLayout.barEdgeGap - 0.01)

        verify(preview.y + preview.height <= target.height - barLayout.barEdgeGap + 0.01)
      }
    }
    function test_rotation_handles_hover_diagonally_outside_all_four_corners() {
      service.displayDraft = [
        {name:"eDP-1", x:0, y:0, width:1920, height:1080, scale:1, transform:0, enabled:true, lane:1},
        {name:"HDMI-A-2", x:1920, y:0, width:1920, height:1080, scale:1, transform:0, enabled:true, lane:2}
      ]
      layout.selectedDisplayName = "eDP-1"
      wait(10)
      var selected = card("eDP-1"), neighbor = card("HDMI-A-2")
      var toolbar = findChild(layout, "rotationTools")
      var corners = ["rotateTopLeft", "rotateTopRight", "rotateBottomLeft", "rotateBottomRight"]
      var handles = corners.map(function(name) { return findChild(toolbar, name) })
      for (var handle of handles) verify(handle !== null)
      verify(toolbar.z > selected.z && toolbar.z > neighbor.z,
        "Rotation controls must paint above neighboring cards")
      mouseMove(layout, 10, 10)
      for (var handle of handles) verify(!findChild(handle, "rotationIcon").visible,
        "Icons must stay hidden away from corners")
      for (var i = 0; i < handles.length; i++) {
        if (i === 2) {
          panelScroll.contentY = Math.max(0,
            selected.y + selected.height + toolbar.outerExtent - panelScroll.height + 10)
          wait(10)
        }
        var handle = handles[i]
        var icon = findChild(handle, "rotationIcon")
        var iconTop = icon.mapToItem(layout, 0, 0)
        var right = i % 2 === 1, bottom = i >= 2
        if (right) verify(iconTop.x >= selected.x + selected.width,
          "Right rotation icon belongs diagonally outside the card")
        else verify(iconTop.x + icon.width <= selected.x,
          "Left rotation icon belongs diagonally outside the card")
        if (bottom) verify(iconTop.y >= selected.y + selected.height,
          "Bottom rotation icon belongs diagonally outside the card")
        else verify(iconTop.y + icon.height <= selected.y,
          "Top rotation icon belongs diagonally outside the card")
        verify(iconTop.y >= 0 && iconTop.y + icon.height <= layout.height,
          "Rotation icon must stay within the canvas at fit zoom")
        var corner = Qt.point(
          selected.x + (right ? selected.width - toolbar.reachX / 2 : toolbar.reachX / 2),
          selected.y + (bottom ? selected.height - toolbar.reachY / 2 : toolbar.reachY / 2))
        mouseMove(layout, corner.x, corner.y)
        verify(icon.visible, corners[i] + " should reveal on hover")
        var iconCenter = icon.mapToItem(layout, icon.width / 2, icon.height / 2)
        mouseMove(layout, iconCenter.x, iconCenter.y)
        verify(icon.visible, "Icon stays visible while moving diagonally out to click it")
        mouseMove(layout, 10, panelScroll.contentY + 10)
        verify(!icon.visible, "Icon hides again when the pointer leaves")
      }
      panelScroll.contentY = 0
      wait(10)
      var clockwise = handles[1]
      var clockwiseIcon = findChild(clockwise, "rotationIcon")
      var hit = clockwiseIcon.mapToItem(layout, clockwiseIcon.width / 2, clockwiseIcon.height / 2)
      mouseMove(layout, selected.x + selected.width - toolbar.reachX / 2,
        selected.y + toolbar.reachY / 2)
      mouseMove(layout, hit.x, hit.y)
      verify(clockwiseIcon.visible)
      mouseClick(layout, hit.x, hit.y)
      compare(service.previews, 1, "External handle remains clickable")
      compare(service.displayDraft[0].transform, 1)
      compare(service.displayDraft[0].x, 840,
        "Rotation keeps the selected monitor attached to its right neighbor")
      compare(Model.layoutOverlaps(service.displayDraft).length, 0,
        "Rotation must not move the resized monitor inside its neighbor")
      compare(toolbar.selectedCard, card("eDP-1"),
        "Rotation overlay must follow a replaced monitor delegate")
    }
    function test_rotation_handle_over_taller_neighbor_remains_clickable() {
      service.displayDraft = [
        {name:"HDMI-A-2", x:0, y:0, width:1920, height:2160, scale:1, transform:0, enabled:true, lane:1},
        {name:"eDP-1", x:1920, y:800, width:720, height:1280, scale:1, transform:0, enabled:true, lane:2}
      ]
      layout.selectedDisplayName = "eDP-1"
      wait(10)
      var selected = card("eDP-1"), neighbor = card("HDMI-A-2")
      var counterclockwise = findChild(layout, "rotateTopLeft")
      var icon = findChild(counterclockwise, "rotationIcon")
      var toolbar = findChild(layout, "rotationTools")
      var corner = Qt.point(selected.x + toolbar.reachX / 2,
        selected.y + toolbar.reachY / 2)
      mouseMove(layout, corner.x, corner.y)
      verify(icon.visible)
      verify(!findChild(findChild(layout, "rotateTopRight"), "rotationIcon").visible,
        "Narrow monitor corners must not reveal both icons at once")
      var hit = icon.mapToItem(layout, icon.width / 2, icon.height / 2)
      verify(hit.x < neighbor.x + neighbor.width,
        "Narrow card's external handle must cross the neighbor's edge")
      verify(hit.y > neighbor.y && hit.y < neighbor.y + neighbor.height,
        "Handle must overlap the taller neighbor vertically")
      verify(hit.y < selected.y, "Handle remains above the selected card")
      compare(layout.childAt(hit.x, hit.y), findChild(layout, "rotationTools"),
        "Rotation toolbar must be the top hit target")
      var local = toolbar.mapFromItem(layout, hit.x, hit.y)
      compare(toolbar.childAt(local.x, local.y), counterclockwise,
        "Rotation icon must be inside the toolbar hit target")
      mouseClick(layout, hit.x, hit.y)
      compare(service.displayDraft[1].transform, 3)
      compare(service.previews, 1, "Handle must win the hit test over the neighbor")
    }
    function test_rotation_above_neighbor_preserves_the_shared_edge_without_overlap() {
      service.displayDraft = [
        {name:"HDMI-A-2", x:0, y:0, width:1920, height:1200, scale:1, transform:0, enabled:true, lane:1},
        {name:"eDP-1", x:0, y:1200, width:1920, height:1080, scale:1, transform:0, enabled:true, lane:2}
      ]
      wait(10)
      layout.rotateDisplay(service.displayDraft[0], 1)
      compare(service.displayDraft[0].transform, 1)
      compare(service.displayDraft[0].y, -720)
      compare(service.displayDraft[0].y + Model.logicalSize(service.displayDraft[0]).height,
        service.displayDraft[1].y, "The rotated monitor must stay attached above its neighbor")
      compare(Model.layoutOverlaps(service.displayDraft).length, 0)
      compare(service.previews, 1)
    }
    function test_zoom_keeps_pointer_position_stable() {
      var target = card("HDMI-A-2")
      var oldWidth = target.width
      var oldCenterX = target.x + target.width / 2
      var oldCenterY = target.y + target.height / 2
      layout.zoomAt(1.2, oldCenterX, oldCenterY)
      verify(target.width > oldWidth)
      compare(Math.round(target.x + target.width / 2), Math.round(oldCenterX))
      compare(Math.round(target.y + target.height / 2), Math.round(oldCenterY))
      compare(service.previews, 0)
    }
    function test_background_pan_does_not_modify_monitor_layout() {
      var oldX = layout.panX, oldY = layout.panY
      mouseDrag(layout, 12, 12, 30, 20, Qt.LeftButton, Qt.NoModifier, 5)
      verify(layout.panX > oldX)
      verify(layout.panY > oldY)
      compare(service.writes, 0)
      compare(service.previews, 0)
    }
    function test_invalid_position_is_rejected() {
      compare(service.setDisplayPosition("missing", 0, 0), "invalid")
      compare(service.setDisplayPosition("eDP-1", NaN, 0), "invalid")
      service.state = "applyingLayout"
      compare(service.setDisplayPosition("eDP-1", 1920, 0), "invalid")
      compare(service.writes, 0)
      service.state = "previewing"
      compare(service.setDisplayPosition("eDP-1", 1920, 0), "ok")
      compare(service.writes, 1)
    }
    function test_drag_while_a_preview_is_pending() {
      move("HDMI-A-2", 1920, 1200)
      compare(service.state, "previewing")
      var target = card("HDMI-A-2"), display = target.modelData
      // The 10%-inset default fit makes cards intentionally larger. Scroll
      // the compact harness viewport so the second drag begins on a visible
      // point while still exercising the production MouseArea.
      panelScroll.contentY = Math.max(0,
        target.y + target.height * 0.8 - panelScroll.height / 2)
      wait(10)
      mouseDrag(layout, target.x + target.width / 2, target.y + target.height * 0.8,
        (-1920 - display.x) * layout.zoom, (1200 - display.y) * layout.zoom,
        Qt.LeftButton, Qt.NoModifier, 5)
      compare(service.previews, 2, "A re-arrangement joins the pending preview")
      var changed = service.displayDraft.filter(function(d) { return d.name === "HDMI-A-2" })[0]
      compare(changed.x, -1920); compare(changed.y, 1200)
      compare(Model.layoutOverlaps(service.displayDraft).length, 0)
    }
  }
}
''')
    environment = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QPA_PLATFORMTHEME='', QT_QUICK_CONTROLS_STYLE='Basic')
    result = subprocess.run(['/usr/lib/qt6/bin/qmltestrunner', '-import', str(root), '-input', str(root)],
                            env=environment, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=30)
    print(result.stdout)
    raise SystemExit(result.returncode)
