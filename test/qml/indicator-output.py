"""Exercise StationBar's bindings while the compositor catches up with a screen."""
from pathlib import Path
import os
import subprocess
import tempfile

repo = Path(__file__).resolve().parents[2]
source = (repo / 'lib/bars/StationBar.qml').read_text()
bindings = source[source.index('  readonly property var kanjiNumerals:'):source.index('  function labelFor')]
bindings = bindings.replace('root.QsWindow.window', 'root.testWindow').replace('Hyprland.', 'compositor.')
with tempfile.TemporaryDirectory(prefix='station-output-') as directory:
    root = Path(directory)
    (root / 'Grid.js').write_bytes((repo / 'lib/stations/Grid.js').read_bytes())
    (root / 'tst_output.qml').write_text('''import QtQuick
import QtTest
import "Grid.js" as Grid
Item {
  id: root
  property var bar: null
  property var testWindow: ({screen: {name: "DP-2"}})
  property int stationNumber: 1
  property var workspaceMap: ({mode: "nonrepetitive", outputs: ["DP-1", "DP-2"],
                               owned: [[1], [2, 3]], counts: [1, 2]})
  property var workspaceApps: ({"DP-1": {1: ["left"]}, "DP-2": {3: ["right"]}})
  property var stationApps: ({1: ["combined"]})
  QtObject {
    id: compositor
    property var monitors: ({values: []})
    property var focusedMonitor: null
    function monitorFor(screen) { return null }
  }
''' + bindings + '''
  TestCase {
    name: "IndicatorOutput"
    function test_reconnect() {
      compare(root.ownNumbers, [2, 3])
      compare(root.groupApps[3], ["right"])
      compositor.monitors = {values: [{name: "DP-2", activeWorkspace: {id: 3}}]}
      compare(root.shownNumber, 3)
      compositor.monitors = {values: []}
      compare(root.ownNumbers, [2, 3])
      compositor.monitors = {values: [{name: "DP-2", activeWorkspace: {id: 2}}]}
      compare(root.shownNumber, 2)
      root.testWindow = {screen: {name: "DP-1"}}
      compare(root.ownNumbers, [1])
      compare(root.groupApps[1], ["left"])
      root.bar = {targetScreenName: "DP-2"}
      root.testWindow = null
      compare(root.ownNumbers, [2, 3])
      root.workspaceMap = {mode: "station", outputs: ["DP-1", "DP-2"]}
      compare(root.groupApps[1], ["combined"])
    }
  }
}
''')
    raise SystemExit(subprocess.call(['/usr/lib/qt6/bin/qmltestrunner', '-input', directory],
                                     env=dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QPA_PLATFORMTHEME='')))
