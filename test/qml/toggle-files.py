"""WorkspaceAuthority with real FileView objects on temporary toggle files.

Omarchy's toggle directory is shared, so Station writes its workspace file only where
the file is missing or begins with Station's marker. Exercise a missing file, an older
Station file and another program's file, then check the bytes on disk after
Quickshell exits. No command runs and no installed file is read.
"""
from pathlib import Path
import json
import os
import shutil
import subprocess
import tempfile

repo = Path(__file__).resolve().parents[2]
marker = "-- Managed by the Station plugin; removed with it."
foreign = "-- written by another program\nlocal keep = true\n"
older = marker + "\nif o then end\n"

with tempfile.TemporaryDirectory(prefix="station-toggle-files-") as directory:
    root = Path(directory)
    probe = root / "Probe"
    probe.mkdir()
    shutil.copytree(repo / "lib", probe, dirs_exist_ok=True)
    (root / "older.lua").write_text(older)
    (root / "foreign.lua").write_text(foreign)
    qml = '''import QtQuick
import Quickshell
import "Probe/stations" as Stations

ShellRoot {
  property string directory: DIRECTORY
  property var evaluated: []
  Stations.WorkspaceAuthority { id: missing; path: directory + "/missing.lua"; evalLua: function(lua) { evaluated.push(lua) } }
  Stations.WorkspaceAuthority { id: older; path: directory + "/older.lua"; evalLua: function(lua) { evaluated.push(lua) } }
  Stations.WorkspaceAuthority { id: foreign; path: directory + "/foreign.lua"; evalLua: function(lua) { evaluated.push(lua) } }
  Component.onCompleted: { missing.claim(); older.claim(); foreign.claim() }
  Timer {
    interval: 400; running: true
    onTriggered: {
      // The live line is Station's own state, so it runs even beside a foreign file.
      console.log("TOGGLE_RESULT " + JSON.stringify({ missing: missing.foreign, older: older.foreign,
        foreign: foreign.foreign, evaluated: evaluated.length, source: missing.source }))
      Qt.quit()
    }
  }
}
'''.replace("DIRECTORY", json.dumps(str(root)))
    (root / "shell.qml").write_text(qml)
    runtime = root / "runtime"
    runtime.mkdir(mode=0o700)
    environment = dict(os.environ, QT_QPA_PLATFORM="offscreen", QT_QPA_PLATFORMTHEME="",
                       XDG_RUNTIME_DIR=str(runtime))
    environment.pop("WAYLAND_DISPLAY", None)
    result = subprocess.run(["quickshell", "--no-color", "-p", str(root)], env=environment,
                            text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=15)
    print(result.stdout)
    line = next((line for line in result.stdout.splitlines() if "TOGGLE_RESULT " in line), None)
    if result.returncode or line is None or any(token in result.stdout for token in
            ("ReferenceError", "TypeError", "Unable to assign")):
        raise SystemExit(1)
    state = json.loads(line.split("TOGGLE_RESULT ", 1)[1])
    source = state["source"]
    assert source.startswith(marker + "\n"), source
    assert state["missing"] is False and state["older"] is False and state["foreign"] is True, state
    assert state["evaluated"] == 3, state
    assert (root / "missing.lua").read_text() == source, "a missing file is written"
    assert (root / "older.lua").read_text() == source, "Station's own older file is brought up to date"
    assert (root / "foreign.lua").read_text() == foreign, "another program's file is left as it is"
    print("TOGGLE_FILES_PASS: missing written, Station's own updated, another program's kept")
