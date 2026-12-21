import QtQuick
import Quickshell.Io
import "../platform/Hypr.js" as Hypr

// Keeps Omarchy from renumbering Station's workspaces. Omarchy reconciles workspaces
// into per-monitor blocks of ten on every reload and hotplug, so a station's workspace
// on the second monitor becomes 11, which is station 6. The reload that does this runs
// the reconcile before any shell event arrives, so only Lua loaded with the
// configuration can stop it: a file in Omarchy's toggle directory, which loads after
// its defaults. Removal cleanup deletes the file and reloads. Repetitive uses
// Omarchy's own blocks, so it releases the reconcile instead. The directory is shared:
// a file at this path that does not begin with Station's marker is left as it is, and
// `foreign` reports it.
Item {
  id: root
  property string path: ""
  property var evalLua: null
  property bool released: false
  property bool claimed: false
  property bool foreign: false
  readonly property string source: Hypr.WORKSPACE_AUTHORITY_HEADER + "\n"
    + Hypr.workspaceAuthority(released) + "\n"

  function claim() {
    claimed = true
    evalLua(Hypr.workspaceAuthority(released))
    file.reload()
  }
  onReleasedChanged: if (claimed) claim()

  FileView {
    id: file
    path: root.path
    atomicWrites: true
    printErrors: false
    onLoaded: {
      var current = text()
      root.foreign = !Hypr.startsWith(current, Hypr.WORKSPACE_AUTHORITY_HEADER)
      if (root.foreign) console.warn("Station: " + root.path + " is not Station's file; left as it is")
      else if (current !== root.source) setText(root.source)
    }
    onLoadFailed: function(error) {
      root.foreign = error !== FileViewError.FileNotFound
      if (!root.foreign) setText(root.source)
    }
  }
}
