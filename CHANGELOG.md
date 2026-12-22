# 4.7.2 — Send windows out of the scratchpad again

Saved settings stay as they are.

- Move a window out of the scratchpad or the Quake console with `SUPER + SHIFT + n` and
  `SUPER + SHIFT + ALT + n` again. On Hyprland 0.57 the keys did nothing. Reported by
  @smarkson in #40, with the cause and a fix.
- Leave a window in the scratchpad when Station finishes an interrupted monitor change.
  On Hyprland 0.57 it could be moved back to its old station.

# 4.7.1 — Keep each monitor's own resolution

Saved settings stay as they are.

- Stop saving a resolution that a monitor only dropped to for a moment, such as 800x600 on
  a laptop panel. Changing any display setting in that moment saved it for good.
  Station now saves the resolution you chose, or a laptop panel's native one. A panel that
  is already stuck needs its resolution picked once more in the Displays tab. Reported by
  @nurfaizfoat in #35.
- Number workspaces in Repetitive mode as Omarchy does again. Omarchy moved the file that
  holds each monitor's numbers, and Station was still looking in the old place.

# 4.7.0 — Change any shortcut

Saved settings stay as they are.

- Change any Station shortcut in the Keybindings tab with its new **Change** button, with
  or without a conflict. A row of numbers or arrows changes its modifiers together, and
  **Use default** brings the original back. Each row shows the shortcut in use.
- Stop showing all 36 of Omarchy's default shortcuts as conflicts when Omarchy runs in a
  language other than English. Reported by @Beginner2026-de in #34, and found and fixed
  independently by @acezhe in #41.
- Stop treating a line in `bindings.lua` that only unbinds a key as a personal shortcut on
  that key. Reported by @Beginner2026-de in #34.
- Refuse a shortcut that another Station action already uses, instead of running both.
- Replace Omarchy's or your own shortcut fully when a Station shortcut moves onto its key,
  number keys included, instead of leaving both active.

# 4.6.1 — Leave other programs' files alone

Saved settings stay as they are.

- Change or delete Station's two files in Omarchy's shared toggle folder,
  `station-workspaces.lua` and `station-color.lua`, only when they begin with Station's
  own first line, as every file Station has written does. Another program's file at
  either path is left as it is, and the Color Match tab says so. Found in the
  marketplace review.

# 4.6.0 — Keep your own bar

Saved settings stay as they are.

From this version on, Station follows Omarchy's stable releases only. Issues and pull
requests based on Omarchy's dev or edge channels are no longer accepted: please reproduce
on the latest stable Omarchy before you report.

- Keep your own bar: choose it in the Bar tab's **Bar:** menu, and Station runs it with
  Station's widget added. From @zackkitzmiller's #36.
- Show a bar plugin installed while Station runs in the **Bar:** menu the next time you
  open Station, with no shell restart.
- While another bar is shown, say in the Bar tab that its size and style controls only
  work for Station's bar, and that the bar's side changes when the panel closes.
- Turn Omarchy's bar, or another bar shown inside Station, between a horizontal and a
  vertical edge about 0.8 s faster.
- Bring Color Match profiles back when Station starts again after being turned off.

# 4.5.4 — Omarchy's latest bar, and three fixes

Saved settings stay as they are.

- Follow Omarchy's latest bar: a shell restart waits until every monitor's bar is drawn
  before it fades in, a clear bar checks its text color against the wallpaper behind
  each widget, and a clear or blurred bar fills in while the Quake console is down.
  Station keeps the theme's text color where Omarchy would add its mist gradient.
- Show a monitor with no saved bar background as Omarchy 4.6 does: clear, unless the
  older `transparent: false` setting asks for a solid bar.
- Keep an approved replacement shortcut approved after the configuration reloads, instead
  of showing it as a conflict again. Fixed by @Abolfazlrwm in #32.
- Stop a bar on a switched-off monitor from keeping blur forced on. Fixed by @Abolfazlrwm
  in #32.
- Restart the display revert countdown when the panel cannot close in time, instead of
  leaving it stuck at zero. Fixed by @Abolfazlrwm in #32.

# 4.5.3 — Ready for Omarchy's newest bar

Saved settings stay as they are.

- Follow Omarchy's newest bar: its surface is only as large as the bar, so it uses far less
  graphics memory, and a move to another edge or a new height no longer flashes a stretched
  bar.
- Keep Station's logo on the bar with Omarchy 4.6, which loads only the widgets saved in
  the bar layout.
- Resize the bar's surface only between frames, so a move between a top or bottom edge
  and a side edge cannot crash the whole shell, as it could with the new bar.

# 4.5.2 — The right state on every monitor

Saved settings stay as they are.

- Fix app icons shown on the wrong monitor's bar in Non-repetitive mode, when a monitor's
  workspace numbers are not consecutive, for example after dragging one to another monitor.
- Fix Omarchy's screen recording, update, workspace and clock widgets showing an old state on
  one monitor, such as a recording that has already stopped.
- Follow Omarchy's newest bar: it takes clicks again under a special workspace opened over a
  fullscreen window, and beside fullscreen columns scrolled out of view.
- Simplify the code that places monitors, reads window settings and loads saved settings.

# 4.5.1 — A cleaner codebase

Nothing changes in how Station works or looks, and saved settings stay as they are.

- Draw the monitor arrangement of five tabs, and the dotted background of all six, from one
  shared component instead of a copy in each.
- Remove code that nothing used, including three panel actions that no control called.
- Split the largest panel and wallpaper files, and the largest tests, into smaller ones.
- Document how another plugin's widget can reach its own service on Station's bar, in
  [Widget services](docs/widget-services.md). Contributed by @zigmoo in #29.
- Split the documentation into one small page per topic, and add `docs/find.py`, which
  finds and prints single sections so coding agents read far less.

# 4.5.0 — The bar works like Omarchy's again

Update to get it: Station replaces Omarchy's bar, so its fixes reach you only through a
Station update. Run `omarchy plugin update yakumy.station`, then `omarchy restart shell`.
Your bar settings and widget order stay as they are.

- Place Station's logo and its workspace indicator separately. On Station's bar they are two
  widgets: drag either one anywhere. They stay side by side until you do.
- Drag any bar widget, Station's logo and indicator included, and drop widgets around them.
  Room opens where a widget would land, it glides into place, and no widget restarts.
- Pull a widget off the bar to remove it, as on Omarchy's bar. Removing a plugin's widget
  can turn that plugin off. Station's logo and indicator go back instead.
- Changed: holding a widget drags the widget, not the whole bar. Drag empty bar space to
  move the bar.
- Changed: double-clicking empty bar space steps that monitor's background through
  transparent, blur and solid.
- Changed: a Solid or Blur bar in the Omarchy default style keeps a small space from the
  monitor's edge and ends, as a Pill bar does, and reserves it. A Transparent one still
  starts at the edge.
- Fix drags that ended once the pointer left the bar on an empty workspace.
- Fix clicks caught by the bar over a fullscreen window.
- Fix a moved bar going back, or to another edge, when several moves follow each other.
  Omarchy's shell briefly showed the previous settings and Station took them for a request.
- Follow a camera cutout's height, keep tooltips quick from icon to icon, and show a press
  on the widget under the pointer.
- Plugins built for Omarchy's bar now meet the same bar on Station, apart from a listed set
  of differences. Each commit and release is checked against Omarchy's current bar.
- Save their places as `bar.stationWidget` and `bar.stationIndicator` in `shell.json`.
  Without them, the logo stays beside the Omarchy menu and the indicator beside the logo.
- Needs Omarchy 4.5 or later.

# 4.4.1 — Fix the shell crash on monitor changes

- Fix the shell crashing when a monitor is connected or disconnected. After a monitor
  moved, Station hid and showed its bar again, which rebuilt the bar's window. A widget
  that attaches an item to that window, such as Reel 0.5.1, then crashed the whole shell.
  Hyprland 0.57 and later move the bar with its monitor, so Station now does this only
  on older versions.

# 4.4.0 — Indicator count, q to close, and the Quake console

- Add an Indicator shown setting to the Workspaces tab, 1 to 10, defaulting to three.
  It sets how many indicators the bar lists in every mode; more appear while they hold
  a window. This changes the starting count in Repetitive and Non-repetitive from five
  to the chosen value, clamped so the total stays within 20; a monitor with its own
  saved count still keeps it. The row sits next to Indicator style, and the controls
  scroll after five visible rows so the portrait panel keeps its padding. Dropdown menus
  with more options than fit now show a thin accent scrollbar while hovered, so the full
  1-to-10 number menu stays reachable in Bar portrait. Contributed by @tahadx in #18.
- Show the same thin accent scrollbar on the Workspaces control rows, so the sixth row
  below the fold is discoverable. Both scrollbars now appear only while the pointer is
  on the scrollbar itself, not anywhere over the menu or the rows, and can be grabbed
  and dragged with the left button. They run along the middle 80% of the list, so their
  rounded ends stay inside the menu's and the panel's corners. The first time a
  scrollable dropdown menu opens, and the first time the Workspaces controls appear,
  in each session, the list scrolls down a little and back to show that it scrolls.
  Turning Hyprland's animations off skips it.
- Press `q` or Escape while the panel has focus to close it. Modified `q` is ignored,
  and the tab row stays label-only with no keycaps or digit shortcuts. Contributed by
  @tahadx in #20.
- Keep slider knobs clear of the row title at small font sizes. With a font base size
  of 11, a hovered knob at the left end crossed the title's edge, because centering
  rounded the slider a pixel to the left while Omarchy holds the knob at 14 px. Sliders,
  dropdowns and row buttons now share a whole-pixel inset at each end and still line up.
- Send windows out of Omarchy's Quake console with `SUPER + SHIFT + n` and
  `SUPER + SHIFT + ALT + n`, the same way as from the scratchpad. Omarchy 4.5's console
  lives on its own special workspace, `special:qconsole`, which Station's numbered send
  refused, so the key did nothing there. Reported by @iiAmVonney in #27.

# 4.3.5 — Display edits stick again

- Make Display edits stick under Omarchy's new display panel settings. Omarchy now
  re-applies the scale and position saved for each monitor after `monitors.lua` on
  every reload, so a Scale change, and a moved or resized layout, snapped back. Keep
  now saves the same values as Omarchy's choice for each shown display, and restores
  Omarchy's file if Keep fails.
- Make Omarchy's Bar panel hotkeys, SUPER + CTRL + 1 to 9, open the Nth panel in the
  bar's right section under Station's bar. Omarchy asks the active bar for that panel,
  and Station's bar did not answer, so the keys did nothing.

# 4.3.4 — Omarchy's indicators reveal on hover

- Let Omarchy's indicator group reveal its inactive icons on hover under Station's bar.
  The widget hovers from past its own edges, and Station clipped every widget slot, so
  the hover never arrived. A slot now clips only while it is dragged or holds the old
  tray's drawer, as Omarchy's bar does. Found and fixed by @tahadx in #21.

# 4.3.3 — The current square in the open drawer

- Show Omarchy's tiling square for the current workspace whenever every number is
  visible: compact Off, or On hover while the drawer is open. It now replaces the
  indicator label too. Contributed by @tahadx in #19.

# 4.3.2 — Omarchy's gap without open apps

- Keep the bar's workspace numbers at Omarchy's own gap when Show open apps is off. The
  hidden app column no longer leaves its gap behind, so Off and On hover read like
  Omarchy's workspace indicator instead of spreading the numbers apart. Contributed by
  @tahadx in #17.

# 4.3.1 — The bar number keeps up with the workspace

- Update the bar's workspace number from the workspace the compositor shows, instead
  of waiting for follow focus to confirm the station. A native change (`SUPER+Tab`,
  scroll, or another indicator) now repaints with the compositor event; a special or
  out-of-map workspace keeps the confirmed number. The saved station still changes only
  after a switch completes. Contributed by @tahadx in #16.

# 4.3.0 — Kanji workspace labels

- Add a Kanji indicator style to the Workspaces tab, using bjarneo's
  kanji-workspaces plugin for the 一 to 十 labels. The first ten read 一 to 十 in both
  Station and per-monitor modes. A workspace above ten keeps its number, and app icons
  keep their size because the labels use 十 as their ink guide. The numerals draw in the
  bar font through fontconfig's CJK fallback. Contributed by @tahadx in #15.

# 4.2.3 — Theme colors on Qt 6.12

- Keep the panel's theme colors on Qt 6.12. Qt 6.12 adds its own `Color` type, which
  hid Omarchy's theme colors in 13 of Station's files, so their text, borders and
  surfaces lost their colors. Station now always names Omarchy's colors in full.
  Reported with the fix by @Omai4x in #24.

# 4.2.2 — Clicks in the tray reach the visible icon

- Send a bar click only to a widget that is actually visible under the pointer. A
  collapsed tray drawer keeps its icons laid out past its clipped edge, and Station's
  bar let them take clicks meant for the icons beside them. It now uses the same hit
  test as Omarchy's bar. Reported in #23.
- Document that a third-party widget cannot reach its own service under Station's
  bar. Omarchy gives replacement bars no service for their widgets, so a widget such as
  an `omarchy.audio` clone shows its panel but its sliders and wheel do nothing. This
  needs a change in Omarchy. Reported in #23.

# 4.2.1 — Ten-bit displays stay ten-bit

- Keep a monitor's 10-bit colour when Station saves a layout. Station rewrote each
  monitor's rule without `bitdepth`, so Hyprland put a 10-bit display back to 8 bits.
  Station now reads the depth Hyprland reports and keeps `bitdepth = 10` in the rules
  it writes. It never changes the depth itself. Reported in #14.

# 4.2.0 — Four displays

- Manage four displays. A fourth output used to stay unmanaged, with no lane, no
  station workspaces and no Station bar. It now gets lane 4, its own workspaces in
  every mode and its bar, and the Displays tab offers it role 4. Sync writes workspace
  rules 1 to 40, Repetitive uses Omarchy's blocks 0 to 3, and Non-repetitive starts at
  five workspaces each. A fifth output stays unmanaged. Reported with a working patch
  by @J-eremy in #14.
- The README now warns against running Station next to another monitor manager or a
  personal `workspaces.lua` that binds `SUPER + 1…0`.

# 4.1.2 — Private configuration stays out of the process list

- Keep the contents of `monitors.lua` and `looknfeel.lua` out of process arguments.
  Saving display or window settings passed the whole file in a subprocess command line,
  where another local account could read it from the process list while the save ran.
  The save, Keep, the laptop Off hand-off and Color Match now send file text on stdin,
  and the command line carries only each part's size. A short or overlong input stops
  the save before the file changes. Reported in the marketplace review of 4.1.1.

# 4.1.1 — Bar compatibility fixes

- Keep third-party bar widgets clickable on Omarchy builds whose plugin bar api no
  longer has the center-reveal properties. Station assigned them unconditionally, and
  the error stopped it before it handed the widgets their click targets. Reported with
  the fix in #10.
- Show the system tray on Omarchy 4.5. Its tray no longer counts the hidden drawer in
  its size, and Station still subtracted it, so the collapsed tray shrank to nothing
  and could not be hovered. Station now subtracts it only from Omarchy 4.0's tray.
  Reported with the fix in #11.

# 4.1.0 — Theme carousel

- Choose a theme and a theme background inside the Wallpaper tab. Both buttons now
  open a carousel over the layout canvas instead of closing Station for Omarchy's
  menus. Left and Right browse, Enter chooses and Escape closes. Nothing changes until
  Apply, which switches the theme with Omarchy on the background you chose and then
  saves the wallpaper with the selected mode and framing.
- In Per monitor, a theme background applies only to the selected monitor. The theme
  stays global.
- Keep the panel on its monitor during a display change. A bar widget rebuilt on
  another monitor could open the panel there before its own window had resolved, and
  the original panel then closed.
- Show the host bar's current background after installing Station. A monitor without
  a saved Station bar setting now follows Omarchy's `bar.background`: `none` is
  Transparent, `glassy` is Blur and `opaque` is Solid, so a clear Omarchy bar no longer
  turns solid on install.
- Make removal cleanup survive a busy shell. The cleanup script retries `listPlugins`
  and the widget restore instead of giving up after one timed-out call, so a removal
  during a plugin rescan still restores the stock widgets, deletes the toggle files and
  reloads Hyprland.
- Center the Workspaces monitor heading exactly. Cards sit at fractional, zoomed
  geometry, where pixel snapping only moved the heading up to a pixel off center.

# 4.0.0 — Workspace modes and Color Match

- Rewrite the README around the panel tabs with new screenshots and GIFs, and refresh
  the marketplace preview.
- Rename the panel styles to Bar landscape, Bar portrait and Center landscape. A saved
  Bar wide, Bar tall or Center wide setting keeps its placement. In Bar portrait, Keep
  and Revert stay visible during a display preview, every Cancel/Apply and Keep/Revert
  pair is centered with its message underneath in small type, switches are 30% smaller,
  and Keybindings shows each shortcut on the right of its row.

- Restore the previous control frame width and center monitor names in every layout
  tab. Keep slider knobs clear of frame edges while using 99% of the available row
  width for sliders, dropdowns and buttons. Center each Display role menu beside its
  monitor name with a `|` separator, show the same read-only role in Workspaces, and
  center each Bar switch below its monitor name.

- Start on Station 1 after login, instead of the station that was open at shutdown.
- Add a Color Match tab after Windows. Select a monitor and adjust its Temperature,
  Tint, Brightness, Gamma and Saturation until its white matches your other monitors.
  Each change applies live on release, as a color profile that Hyprland applies itself,
  with nothing extra to install. Reset returns a monitor to its own colors. Settings
  follow the monitor to another port. HDR monitors are left alone. Saturation goes
  from 0% (black and white) to 200%, and Gamma from 0.60 to 1.40. Every slider starts
  in the middle. Brightness can only dim, so past 100% its row says that is the maximum.

- Include every enabled monitor in the Windows animation preview. On one monitor,
  swap the two windows twice and restore WINDOW left / NEXT WINDOW right.

- Move the bar by holding a widget before dragging. Keep the Station panel on the
  current bar edge after relocation, including Pill bars and custom heights.

- Keep the shared edges of joined buttons square throughout the panel. Workspaces
  and Wallpaper mode selectors round only the group's outer corners with the theme.
- Register `CTRL + SUPER + Up/Down` for TTB/BTT station navigation and show them in
  Keybindings. BTT Up reaches the next existing station; Down reaches the previous one.
- Fix BTT and TTB window moves at the edge of side-by-side monitors with different
  heights. Up and Down step to the adjacent station on the same monitor instead of
  treating the other monitor as a vertical neighbor. Correct native moves that cross
  to the wrong monitor, while keeping native tile movement.
- Keep widgets in Omarchy's `centerBegin` and `centerEnd` sections visible beside
  the centered clock, including vertical and Pill bars. Preserve tray-section
  widgets in the tray drawer, settings updates, drag moves and leased placements.
- Register one bar IPC handler for all outputs and use explicit process-exit
  parameters in display controls. Update host-dependent test fixtures.

- Add a Workspaces tab after Displays. Its locked layout shows each monitor's role and the
  workspaces it gets, and it updates as you change the controls. Choose Sync (every
  monitor switches together), Repetitive (every monitor numbers its own workspaces from 1,
  exactly as Omarchy 4.5 does) or Non-repetitive (each number belongs to one monitor, as in Omarchy
  4.0). Sync offers three stations, and the other modes start with five workspaces on each
  monitor. Use − and + on a monitor in the layout to change its workspaces (up to 10 per
  monitor), and in Non-repetitive drag workspace numbers onto the monitor you want (up to
  20 in all; keys reach 1 to 10). Pick the bar indicator style, a compact mode (Off lists
  every workspace with Omarchy's square for the current one, On hover reveals them on
  hover, On shows only the current one) and whether open apps show. As in Omarchy's
  indicator, empty workspaces you are not on are dimmed. Changes wait for Apply, and Cancel
  undoes them. Changing the mode or the workspaces moves windows with the same journaled
  migration as a display change. Open apps move here from Settings. With one monitor the
  mode selector is disabled.
- Stop window and display edits from piling up `looknfeel.lua` and `monitors.lua`
  backups. Station keeps the newest five of each file's backups and removes older ones.
- Keep the workspace assignment you already had. On a fresh install Station reads your
  Hyprland workspace rules first: rules that split the numbers between monitors start
  Non-repetitive with your numbers on each monitor, and rules that give each monitor its
  own block start Repetitive with your counts. Without such rules it starts in Sync.
- Remove the dot indicator style, which did not work in the compact modes. A saved dot
  style shows as S1 S2 S3 (W1 W2 W3).
- Hide Omarchy's Display icon by default on a fresh install, as the workspace indicator
  already is.
- Make Repetitive use Omarchy 4.5's own workspace blocks (1–10 on the laptop, 11–20 on
  the next monitor) instead of Station's numbering. Omarchy's renumbering on reload and
  hotplug runs as without Station.
- Rename Settings' workspace indicator switch to Show Omarchy default workspace
  indicator. It shows or hides Omarchy's own workspace indicator in every mode, next to
  Station's widget.
- Fix Station failing to load on newer Omarchy builds, where the bar fell back to the stock
  bar and the wallpaper and panel stopped working. Omarchy removed `ScreenMoveRemap`, so
  Station now carries its own copy.

- Play matching theme intros with the saved Span and per-monitor wallpaper framing
  when OWE supports source rectangles, preserving the crop through the final still.

- Frame the wallpaper separately on each monitor in Same on all and Per monitor: drag inside
  a monitor to move the image, scroll to zoom, and use Reset frame to go back to a centered fill.
- Show the display preview's Keep/Revert countdown on every tab. On other tabs it ran out
  unseen, and reverting could turn a monitor off with no warning.
- Stop the panel reloading when a bar is turned on or off. That control alone wrote
  `shell.json` while the panel was open, which rebuilt every widget, the panel included.
- Keep the panel open when another monitor is turned off, mirrored or left out by Single.
  It still moves when its own monitor is the one leaving.
- Make a bar's on/off switch move smoothly. The switch now finishes its throw before the
  bar is built or removed, which used to freeze it on the same thread.
- Fix a window jumping to the next station when moved to another monitor with
  Super+Shift+Ctrl+arrow. Omarchy's bind on that key was never removed, so one press moved
  the window twice. Station now removes a replaced bind in any modifier order.
- Fix windows on the second monitor ending up in station 6 or later after a reload, a theme
  change or a hotplug. Station turns off Omarchy's per-monitor workspace renumbering while
  it is enabled, and removes the Super+Shift+Alt+arrow workspace moves that do the same.
- Make the Blur bar background work when Hyprland's global blur is off, without blurring
  see-through windows.
- A Pill bar ignores the outer gap beside it and keeps its safe space from windows too, which
  also centers a Pill bar's content between monitor edge and windows.
- Windows tab preview windows follow Border roundness at preview scale, use the accent, and
  the tab gains its bottom line.
- Keep a safe space between a Pill bar and the monitor edge and ends.
- Apply the outer gap beside Solid and Blur bars but not beside Transparent bars (Omarchy
  default or Pill), through runtime per-monitor workspace rules.
- Stop reporting a conflict for Omarchy 4.5.0's Super+Ctrl+Shift+arrow move-to-monitor
  binds. Station replaces them and still works on older Omarchy. Reminder: remove
  Station's own binds in 5.0.0.
- Reorganize the code without changing behavior or persisted formats: Service is now a
  composition root, runtime code lives in feature folders, all checks live under `test/`
  with one runner, and all documentation lives in one `docs/` set.
- Restore wallpaper image selection through the replacement-bar bridge.
- Enable key capture on the opened Keybindings tab and return to Wallpaper after
  the image chooser closes. Name tab identities without changing numeric IPC.

# 3.0.0 — System settings are authoritative

- Merged Nitai's PR #5 with its original author and commit preserved.
- Replaced background monitor/appearance enforcement with compositor observation.
- Adopt external display state, mirror sources, bar settings and personal binding
  conflicts; preserve workspace journal identity across topology changes.
- Put Station's saved monitor rules before personal overrides and migrate older
  blocks with backups. Add bounded physical-presence guards for cold startup.
- Persist individual window controls in `looknfeel.lua`, read back applied values,
  and report personal overrides. Global rounding now also follows shell corners.
- Respect global blur and outer gaps instead of restoring Station-only overrides.
- Cancel previews on external configuration changes; compare source files before
  saving and preserve newer edits during rollback.
- Follow wallpaper and theme changes through filesystem events instead of a 250 ms poll.
- Fix Extend and Mirror doing nothing after a saved Single: leaving Single now turns the
  other outputs back on.
- Fix Single on the laptop display after `omarchy-hyprland-monitor-internal off`: park
  Omarchy's Off flag during the preview so its recovery cannot cancel it. Revert returns
  the flag.
- Fix intermittent `Could not focus the surviving display` by waiting up to 2 seconds for
  an output that was just enabled.
- Fix On → Keep after `omarchy-hyprland-monitor-internal off`: hand off the
  generated Off toggle during the checked save, preserving Revert and rollback.
- Restore direct Windows slider application on release: save with file watching
  suspended, remove the fixed one-second wait, and avoid full reload cursor jumps.
- Fix Windows sliders jumping back during a save: retain the selection through
  dragging and applied-value read-back, including replacement-bar snapshots.
- See [system authority](docs/contracts.md#system-authority) for semantics and hardware limits.

## Earlier development history

### Windows controls

- Added Windows after Bar, with two-window geometry and side-swap preview.
- Added persistent gap, Dwindle split, rounding, and animation controls, including
  bar-thickness reference marks and replacement-bar support.

- Corrected next-window split direction, excluded enabled bar edges from outer
  gaps, matched the shared dotted layout canvas, and made speed previews run once.
- Limited animation speed to nine stops across 0–2× with 1× centered; preserved
  fractional speeds and full slow-preview duration.
- Reserved inset bar surfaces in full so Blur, Transparent and Pill cannot
  overlap tiled windows when the bar-facing window gap is zero.
- Aligned every bar presentation with the monitor edge and removed pill outer
  margins while retaining full window-space reservation.
- Kept window roundness independent of shell/bar corners using application rules.
- Added full monitor topology to Windows with neutral per-monitor bar previews,
  Pill segments, two windows per monitor and a cross-monitor animation exchange.
- Aligned the Layout heading and removed the selected-monitor caption.
