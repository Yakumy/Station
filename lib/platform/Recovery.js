// Fixed detached cleanup template. All dynamic values are validated in QML and
// passed as positional arguments; none are interpolated into this program.
var cleanup = "set -eu\nstate=$1\nmonitors=$2\nsection=$3\nindex=$4\nrestore=$5\ndisplay_section=${6:-right}\ndisplay_index=${7:-0}\nrestore_display=${8:-0}\nworkspace_authority=${9:-}\ncolor_toggle=${10:-}\nhost_bar=${11:-}\ncase \"$host_bar\" in *[!A-Za-z0-9._-]*|[!A-Za-z0-9]*|*..*) exit 2;; esac\ncase \"$section\" in left|centerBegin|center|centerEnd|right|tray) ;; *) exit 2;; esac\ncase \"$index\" in ''|*[!0-9]*) exit 2;; esac\ncase \"$restore\" in 0|1) ;; *) exit 2;; esac\ncase \"$display_section\" in left|centerBegin|center|centerEnd|right|tray) ;; *) exit 2;; esac\ncase \"$display_index\" in ''|*[!0-9]*) exit 2;; esac\ncase \"$restore_display\" in 0|1) ;; *) exit 2;; esac\nsleep 3\nready=0\nfor attempt in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do\n  if omarchy-shell shell ping >/dev/null 2>&1; then ready=1; break; fi\n  sleep 1\ndone\n[ \"$ready\" = 1 ] || exit 0\nretry() {\n  for attempt in 1 2 3 4 5 6 7 8 9 10; do\n    if \"$@\" >/dev/null 2>&1; then return 0; fi\n    sleep 1\n  done\n  return 1\n}\nplugins=\nfor attempt in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do\n  if listed=$(omarchy-shell shell listPlugins 2>/dev/null) && printf '%s' \"$listed\" | jq -e 'type == \"array\"' >/dev/null 2>&1; then plugins=$listed; break; fi\n  sleep 1\ndone\n[ -n \"$plugins\" ] || exit 0\nif printf '%s' \"$plugins\" | jq -e 'any(.[]; .id == \"yakumy.station\" and .enabled == true)' >/dev/null; then exit 0; fi\nif [ \"$restore\" = 1 ]; then\n  retry omarchy plugin enable omarchy.workspaces && retry omarchy bar move omarchy.workspaces --section \"$section\" --index \"$index\" || :\nfi\nif [ \"$restore_display\" = 1 ]; then\n  retry omarchy plugin enable omarchy.monitor && retry omarchy bar move omarchy.monitor --section \"$display_section\" --index \"$display_index\" || :\nfi\nshell_json=${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/shell.json\nif [ -n \"$host_bar\" ] && [ -z \"$(jq -r '.bar.id // empty' \"$shell_json\" 2>/dev/null)\" ]; then\n  retry omarchy plugin enable \"$host_bar\" || :\nfi\nplain=$state/monitors-block.plain.lua\nif [ -f \"$monitors\" ] && [ ! -L \"$monitors\" ]; then\n  if awk '/^-- >>> station \\(managed; edited by the Station panel\\) >>>$/ {start++} /^-- <<< station <<<$/{end++} END{exit !(start==1 && end==1)}' \"$monitors\"; then\n    temporary=$(mktemp \"${monitors}.station.XXXXXX\")\n    trap 'rm -f \"$temporary\"' EXIT HUP INT TERM\n    cp -p -- \"$monitors\" \"${monitors}.bak.station.$(date +%s)\"\n    awk '\n      /^-- >>> station \\(managed; edited by the Station panel\\) >>>$/ {inside=1; print; next}\n      /^-- <<< station <<<$/{inside=0; print; next}\n      inside && /^[[:space:]]*hl\\.monitor\\(/ {\n        gsub(/disabled = true/, \"disabled = false\")\n        gsub(/mirror = \"[A-Za-z0-9_.:-]*\"/, \"mirror = \\\"\\\"\")\n      }\n      {print}\n    ' \"$monitors\" > \"$temporary\"\n    chmod --reference=\"$monitors\" \"$temporary\"\n    mv -- \"$temporary\" \"$monitors\"\n    trap - EXIT HUP INT TERM\n  fi\nfi\nstate_file=$state/state.json\nif [ -f \"$state_file\" ] && [ ! -L \"$state_file\" ]; then\n  state_tmp=$(mktemp \"${state_file}.cleanup.XXXXXX\")\n  if jq '.stockLease = null | .displayLease = null | .appliedBinds = []' \"$state_file\" > \"$state_tmp\"; then\n    chmod --reference=\"$state_file\" \"$state_tmp\"\n    mv -- \"$state_tmp\" \"$state_file\"\n  else\n    rm -f -- \"$state_tmp\"\n  fi\nfi\nremove_owned() {\n  [ -n \"$1\" ] && [ -f \"$1\" ] && [ ! -L \"$1\" ] || return 0\n  [ \"$(head -n 1 -- \"$1\")\" = \"$2\" ] || return 0\n  rm -f -- \"$1\"\n}\nremove_owned \"$workspace_authority\" '-- Managed by the Station plugin; removed with it.'\nremove_owned \"$color_toggle\" '-- Managed by the Station plugin (Color Match); removed with it.'\nhyprctl reload >/dev/null\n"

function validLease(lease, section) {
  var fallback = { section: section, index: 0, wasEnabled: false, disabledByStation: false }
  if (!lease || ["left", "centerBegin", "center", "centerEnd", "right", "tray"].indexOf(lease.section) === -1
      || !Number.isInteger(lease.index) || lease.index < 0) return fallback
  return lease
}

function restoreFlag(lease) { return lease.disabledByStation && lease.wasEnabled ? "1" : "0" }

// Argv for the detached cleanup. Malformed leases restore nothing.
// `hostBar` is the user's own bar that Station hosted: disabling Station leaves no bar
// selected, so the cleanup selects that one again. Omarchy's own needs no selecting.
function cleanupCommand(stateDir, monitorsPath, stockLease, displayLease, workspaceAuthorityPath, colorTogglePath, hostBar) {
  var stock = validLease(stockLease, "left"), display = validLease(displayLease, "right")
  var argv = ["sh", "-c", cleanup, "sh", stateDir, monitorsPath,
    stock.section, String(stock.index), restoreFlag(stock),
    display.section, String(display.index), restoreFlag(display)]
  var text = String(hostBar || "")
  var host = /^[A-Za-z0-9][A-Za-z0-9._-]*$/.test(text) && text.indexOf("..") === -1 && text !== "omarchy.bar" ? text : ""
  if (workspaceAuthorityPath || host) argv.push(String(workspaceAuthorityPath || ""))
  // Removing Color Match's file before the reload returns every output to its own colors.
  if ((workspaceAuthorityPath && colorTogglePath) || host)
    argv.push(workspaceAuthorityPath && colorTogglePath ? String(colorTogglePath) : "")
  if (host) argv.push(host)
  return argv
}

if (typeof module !== "undefined") module.exports = { cleanup: cleanup, cleanupCommand: cleanupCommand }
