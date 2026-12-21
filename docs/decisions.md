<!-- summary: Why design choices were made, where historical records are, open questions. -->
# Decisions

Each entry records a choice that a later review might otherwise reopen, with its
reason. Change an entry only with new evidence, and update it in the same commit.

## One persistent service, no extra process

Station runs inside the shell. It has one service, pure policy scripts and fixed shell
templates. A store library, message bus or daemon adds complexity and solves no
observed problem. Owners coordinate through Service, which is the one operation
arbiter. Separate mini-services would compete for compositor effects.

## System settings are observed, not enforced

Hyprland and Omarchy are the authority for display and window settings. Station used
to restore cached settings on reload, which overwrote changes made elsewhere and
caused flicker. Since 3.0, Station observes effective state and writes only after an
explicit edit. Personal rules later in Lua order win on reload. See
[System authority](contracts.md#system-authority).

## Bar Blur may turn on global blur

Station used to hold a persisted lease on global blur, then dropped it to respect the
user's setting. The result was a Blur option that did nothing on a default Omarchy, where
global blur is off. Choosing Blur is an explicit request, so it now wins for as long as a
bar asks for it. The override is runtime only, so no lease is stored and a reload ends it.
A `no_blur` window rule keeps the effect on the bar.

## Station owns workspace numbering

Omarchy's per-monitor blocks and Station's synchronized grid cannot share numbers: each
reload renumbers one into the other. Station cannot repair afterward, because a renumbered
workspace no longer says which station it came from. So it disarms Omarchy's reconcile
with a file in Omarchy's own toggle directory, which leaves `monitors.lua` alone and is
deleted on removal.

## A panel stays open when only another output leaves

Station used to close and reopen the panel for every topology change, because of its
dismiss surface on other outputs. That was visibly wrong when the panel's own output was
never at risk. Those surfaces hold no keyboard focus, but Station still removes the one on
a leaving output before the rule lands, so nothing of the panel's sits on an output being
removed. They are private to Omarchy's `KeyboardPanel`, so Station finds them through its
children and falls back to closing if that stops working.

## Marked sections at the beginning of files

Station's blocks come first in `monitors.lua` and `looknfeel.lua`, so personal Lua
keeps final precedence under Hyprland's normal rules.

## Window sliders save without a full reload

The original 3.0 path renamed `looknfeel.lua`, which forced a reload, then waited one
second. That caused focus and cursor side effects. The current path suspends
autoreload, saves, and applies only the edited setting. [LIVE] It took about 70 ms and
produced no `configreloaded` event.

## Color Match uses ICC colorants, not gamma ramps or CTM

Hyprland applies a monitor's ICC profile as a 3D LUT. The profile's `vcgt` curves never
reached the hardware on the maintainer's i915 output, while white balance written into
the colorants did ([LIVE], see
[Platform findings](platform/color-match.md#color-match-icc-profiles-2026-11-11)). The
`hyprland-ctm-control-v1` protocol is per output but has one client at a time, and
Omarchy's night light (hyprsunset) already holds it. It also needs a compiled client,
and Station ships no binary. Gamma ramps (`wlr-gamma-control`) would need a separate
daemon. The ICC path needs only a file and `hyprctl`, and night light still applies on
top.

## Feature folders with one qualifier each

`lib/` was flat, with 50 files mixing policy, owners and tabs. Folders put a feature's
parts side by side. Each folder has its own QML qualifier because Quickshell's loader
does not reliably resolve one qualifier shared across directory imports. The failure
appears only under the real loader, so `test/run.py all` includes the compile check.

## Keep the adapted bar whole

Omarchy's bar holds one position, hidden state and background for every monitor, and is a
private type with no stable extension API. Per-monitor bars therefore need a replacement
bar, and Station's is an attributed adaptation of Omarchy's `Bar.qml`. Do not split
`MonitorBar.qml` for size alone: staying member for member like upstream is what makes the
two comparable.

Until 4.4.1 that comparison was done by hand and Station's bar stayed near Omarchy 4.0.6.
It missed the reworked dragging, kept a surface only as deep as the bar, and ran a monitor
remap three weeks after Omarchy dropped it. Since then every difference is listed and
checked on each commit ([Omarchy's bar](omarchy-bar.md)).

## Host the user's own bar instead of replacing it

Enabling Station used to replace any bar the user had built, and disabling it left
Omarchy's default. Station cannot run as a widget on that bar: Omarchy counts a `bar`
plugin as enabled only while it is the selected bar, and loads its service only then.
Splitting Station into a service plugin and a bar plugin would break the shared
`BarBridge.js` instance, run the service only while the logo is a saved row, and lose
every upgrading user whose `bar.id` names Station. So Station stays the selected bar and
loads the other bar's `Bar.qml` inside its own entry ([A hosted bar](contracts/hosted-bar.md)).

Omarchy keeps no record of the bar it replaced, so Station does not guess it from what is
installed: a bar being installed does not mean it was in use. A fresh install with another
bar asks once, in the Bar tab's dropdown where the answer lives, not in a popup.
omacom/omarchy#21433 proposes `bar.previousId`; Station reads it when it is there.

## Follow Omarchy's stable channel only

Decided on 2026-12-21. Station supports Omarchy's stable channel (`omarchy-version-channel`
prints `stable`), and issues are accepted only from it. Station's bar follows stable
releases, not Omarchy's development branch: the gap check compares with the installed
Omarchy, and a gap is closed when a stable update brings it. Following the development
branch meant porting changes stable users would not have for weeks, and a CI job that went
red whenever Omarchy's bar moved.

## Files over 500 lines

Split a file where a part already has its own inputs, as `WallpaperSurfaces` and `TabRail`
did. Size alone is not a reason. In runtime code these stay whole:

- `MonitorBar.qml` and `BarModel.js`, to stay comparable with Omarchy's
  ([above](#keep-the-adapted-bar-whole)).
- `DisplayController.qml`. Draft, preview, Keep and Revert are one transaction over the same
  private state, and it can turn monitors off. Splitting it would spread that state over
  ports without making it simpler, and its hardware cases have no recorded pass on the
  current layout ([Coverage gaps](testing.md#coverage-gaps)). Run them before a split.
- `Service.qml`. Most of it is the wiring between the owners, and one place to read that
  coupling is its purpose ([Owners](architecture.md#owners)).

## Holding a widget drags the widget

From 4.0.0 to 4.4.1, holding a widget for 200 ms moved the whole bar, so a press, a pause and
a drag could not move an icon. Omarchy's bar moves only from its free area, and plugins
expect that. The open-hand cursor over the free area stays: it says that the area can be
dragged.

## The indicator is the bar's widget, not a second plugin widget

A plugin registers one bar widget, so on Omarchy's bar the logo and the indicator stay
together. On Station's bar the indicator is a widget of the bar itself, fed by the logo
widget's port. A second registered widget would have needed its own plugin, and a second
reader of the service its own 50 ms poll on every bar.

## Station's icon keeps its place outside the layout

A saved layout row for Station keeps the plugin enabled after the user turns it off, so the
row is retired while Station is the bar. That also made the icon impossible to drag. Its
place is a separate optional key in `shell.json`, `bar.stationWidget`, rather than in
Station's own config: the layout it counts into lives in the same file, and one write keeps
them in step.

## Keep the plain geometry copy

Keep still writes `monitors-block.plain.lua`, and no current code reads it. Do not
delete this path yet. A cleanup script from an older Station can still consume it, and
`test/unit/plain-copy-compatibility.test.cjs` shows two hazards: older cleanup leaves
disable and mirror rules in place without the copy, and an old copy can restore stale
geometry. Deletion requires proof across supported versions, the watchdog,
interrupted Keep and code rollback, plus human review.

## Tests compare against behavior, not old source

During the refactor, tests compared current code with pinned copies of old source.
That proved each extraction. The pinned copies were removed afterward, because they
would block any intentional change. Their scenarios remain as behavior checks.
`legacy-plain-cleanup.sh` stays because it guards a real compatibility contract.

## One documentation set

Version folders made readers work out which document superseded which. The documents
now describe current behavior only, and Git keeps the history.

## Small documents and one lookup command

Until 4.5.1 two files held 60% of the documentation. A coding agent spent up to 33,000
tokens to reach one finding, and the findings were in date order, so no part could be
skipped. Documents are now one topic each with a size limit that the checks enforce, and
`docs/find.py` prints single sections. The text was moved, not shortened. Contracts,
platform findings and the design system keep their old paths as index pages, because
issues and release notes link to them.

The size and code map live in the documents and are checked, because an index that
nothing checks goes stale.

## Features left out of the original specification

The original specification asked for these two. The maintainer declined them on
2026-11-05, so they are not gaps.

- The panel does not open when a monitor connects.
- A fifth output is reported only through `status`. The panel shows no message.

A `removeStationBlock` method that no control called was deleted for the same reason.
Plugin removal has its own cleanup.

## Watch the theme instead of polling it

A 250 ms poll cost about 2% of one core and 57,600 processes an hour on the test laptop.
`inotify-tools` is in Omarchy's base packages. Omarchy's `theme-set` hook was rejected: it
would write outside the plugin, runs only after slow app updates, and misses
`omarchy theme bg set`.

## Choose themes inside the panel

Omarchy's theme menu applies a theme as soon as it is selected and picks the background
itself. Station's carousel keeps the choice in the draft, previews the background with
the selected mode, and applies both on Apply. It does not re-implement theme switching:
it records the chosen background in Omarchy's own remembered-background file and runs
`omarchy theme set`, so templates, app retints, intros and transitions stay Omarchy's.
If Omarchy stops reading that file, the theme still applies and opens on Omarchy's
choice; the fallback would be `omarchy theme bg set` afterwards, at the cost of a
second transition.

## Panel controls end with their panel

Brightness and text-size requests live in the panel. A request pending when a bar rebuild
destroys the panel is lost, and the user moves the slider again. Moving them into the
service would add code to prevent a rare, harmless result.

## Historical records

These records were removed from the tree. Read them with
`git show 0671e58:<path>`.

| Path at `0671e58` | Content |
| --- | --- |
| `docs/v2/SPEC.md` | The original build specification and its milestones |
| `docs/v3/SYSTEM-AUTHORITY.md` | The 3.0 revision and its evidence |
| `docs/v2/M0.md`, `docs/v2/M0-evidence.json` | The platform gate, with hashes and latency samples |
| `docs/v2/COLD-LOGIN-CHECK.md` | The cold-login experiment |
| `docs/TEST-RESULTS.md` | Dated test results up to 2026-11-04 |
| `docs/ARCHITECTURE-REFACTOR-PROPOSAL.md`, `-STATUS.md` | The architecture audit and milestone checkpoint |
| `docs/ARCHITECTURE-M5-REVIEW.md`, `-M6-REVIEW.md` | Review packets for the two highest-risk extractions |

## Open questions

None. The remaining unverified hardware is listed in
[Coverage gaps](testing.md#coverage-gaps).
