<!-- summary: Running the user's own bar, or Omarchy's, inside Station's bar entry: bar.stationHost, the first start's question, the Bar tab's Bar: dropdown, Station's widget there, removal. -->
<!-- code: Bar.qml lib/bars/BarSettingsController.qml lib/bars/BarTab.qml lib/platform/Recovery.js -->
# A hosted bar

Omarchy loads the service of a plugin with the `bar` kind only while that plugin is the
selected bar, and enabling one replaces `bar.id`. So Station stays selected, and can run
another bar whole in place of its own.

## Loading the bar

- `shell.json`'s `bar.stationHost` names it: a plugin id, `omarchy.bar`, or `""` for
  Station's per-monitor bars. A missing key means Station's bars. `Bar.qml` reads the
  bar's manifest in the `FileView`'s load handlers, for the bar chosen now, loads its
  entry, gives it what the shell gave Station (`omarchyPath`, `manifest`, the plugin
  registry, `barConfig`) and the widget registry wrapper described under Station's
  widget, and passes on what the shell asks of its bar.
- The hosted bar's `shell` is a facade over Station's scoped shell whose `serviceFor`
  returns null, and whose `firstPartyServiceFor` returns null for Station's ids. Only
  Station's own widget reaches Station's service, through the bridge ("One service").
  Third-party widgets get their own shells from `pluginShellForBarEntry`, as on Omarchy's
  bar ([Widget services](../widget-services.md)).
- A bar that is not installed, is not a `bar`, has a `service` kind, or fails to load
  gives way to Station's bars. A bar with its own service cannot be hosted: Omarchy runs
  that service only while the bar is selected. `Bar.qml` reports the bar it shows
  (`reportShownBar`), and the service keeps its Bar tab, edits and layer rules to that
  bar, not to the saved choice. A new choice clears the failure.

## First start

Omarchy has overwritten `bar.id` before Station runs, so Station never guesses the bar
the user had:

| Situation | What Station does |
| --- | --- |
| Existing install (Station has a config or state file), no `bar.stationHost` | Station's bars. Writes nothing. |
| Fresh install, no other bar plugin installed | Station's bars. No question. |
| Fresh install, `bar.previousId` names an installed third-party bar it can host | Hosts it. No question. |
| Fresh install, one or more other bar plugins installed | Station's bars for now, and asks once. |
| `bar.stationHost` names a bar no longer installed, or no longer hostable | Writes `""`: Station's bars. |

`bar.previousId` comes from omacom/omarchy#21433. Older Omarchy has no such key, so
Station asks. A previous `omarchy.bar` counts as no other bar.

**Asking once.** Station's state saves `barChoicePending: true`. The first-run notice adds
"Using another bar? Open Station and choose it in the Bar tab." While the flag is set,
the panel opens on the Bar tab, the LAYOUT header reads **WHICH BAR WERE YOU USING?**,
and the Bar tab's dropdown opens by itself each time the tab is shown. Any pick answers,
`Station` included: it saves `bar.stationHost` and clears the flag. Closing the dropdown
without a pick leaves the flag set and Station's bars on.

## The Bar tab

- The **"Bar:" dropdown** sits top right of the LAYOUT frame: `Station`, `Omarchy`, then
  every other installed bar plugin by its manifest name, from the service's `listPlugins`
  read. A bar with a service is listed dimmed, "(has a service)", and cannot be picked.
  Omarchy tells a third-party service nothing when a plugin is added or removed, so the
  service reads the list at start and again each time the panel opens. A bar installed
  while the shell runs is listed from the next open. That read settles no lease.
- The snapshot carries `hostBar` (the bar shown), `hostedBarPosition` (its one edge on
  every monitor), `barOptions` and `barChoicePending`. `setHostBar(id)` accepts only a
  listed, hostable id, and refuses (`"busy"`) a switch while a display preview or layout
  apply runs, because switching to a hosted bar reloads Hyprland. Choosing Omarchy's bar
  writes `bar.position: "top"` with the choice, so the one bar enters on its top edge
  instead of a side saved for one of Station's monitors.
- A hosted bar is one bar on every monitor, so every monitor's bar preview shows its
  single edge and one side arrow moves all of them. `setHostedBarPosition(side)` takes
  only `top`, `bottom`, `left` or `right`, and writes the shell's one `bar.position`
  after the panel closes, like every other bar control. While the panel is open,
  `hostedBarPosition` shows the picked edge at once. Omarchy's bar then takes about 1 s to
  turn between a horizontal and a vertical edge, as it does on its own, and well under a
  second between opposite edges: it rebuilds its strip and every widget in it. Station's
  widget stays cheap to rebuild because a closed panel builds no tab
  ([measured](../platform/bar-hosting.md#a-hosted-omarchy-bar-turning-between-horizontal-and-vertical-2026-12-21)).
- While another bar is shown, the appearance controls (content size, height, width,
  background and style) stay dimmed and off, not hidden, because they belong to Station's
  bars. Their heading reads **Only works for Station bar** instead of the selected
  monitor. The layout arrows stay active and the header reads **SIDE APPLIES WHEN THE
  PANEL CLOSES**, because the side is written to `shell.json` then. The layout switch is still clickable so it can report, in urgent red at the
  bottom left of the frame where the display layout reports its errors, **This option is
  not available in Omarchy bar.** (or "another bar" for a third-party bar). A refused
  Station switch reports at the same place.

## Station's widget

- A plugin registers one bar widget. On a bar that is not Station's, it draws the logo
  and the indicator together (`StationPanel.qml`: `part` is `"both"` unless the bar has
  `separateStationIndicator`), so the numbers and open apps move with the logo as one
  widget.
- Its row is a saved layout row, added after the Omarchy menu whenever it is missing while
  a bar is hosted, because a bar draws only saved rows and, with Settings' "Show Omarchy
  default workspace indicator" off (the default), Station's widget is the only workspace
  indicator there. Station's bars remove the row again.
- The service's copy of the bar config is one write late: Omarchy refreshes each plugin's
  `barConfig` in `onShellConfigChanged`, before its own `barConfig` binding has followed.
  So `Bar.qml`, whose config is current, reports the choice and whether the row is saved
  with the bar it shows (`reportShownBar(shown, chosen, rowSaved)`). The service decides
  from that report, decides again inside the edit on the shell's own config, and checks
  once more after the echo window. A pick is always written, never compared with the
  late copy. Without this, the row stayed missing until a shell restart, and a pick
  could be skipped. `stationWidget` and
  `stationIndicator`, the places on Station's own bar, are left alone, so switching back
  restores them.
- Omarchy never compiles Station's widget while Station is the selected bar: it counts the
  selected bar's plugin as the bar (`findEntryLocation` returns `bar-option`), never as a
  placed widget, so its registry entry has no component even with the row saved. The
  hosted bar's `barWidgetRegistry` is a wrapper over the shell's that fills in the
  `Panel.qml` component `Bar.qml` compiles itself, as Station's own bars do. Without it
  the hosted bar keeps an empty, zero-width slot for Station.
- While another bar is shown, Station writes no `bar.monitors` row or `bar.id`, takes no
  per-monitor Bar tab edit (`"hosted"`), and applies no gap or blur rule. It writes
  `bar.position` only for the choice (Omarchy starts on top) and for a layout side arrow.
  Leaving Station's bars reloads Hyprland once to clear those rules.

