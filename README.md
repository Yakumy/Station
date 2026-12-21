<div align="center">
  <img src="assets/station-main-logo.svg" alt="Station" width="112">
  <h1>All Displays, One flow.</h1>
  <p>
    <a href="https://contest.omarchy.org/plugins-2026-autumn/station"><img src="https://img.shields.io/badge/Plugin_Contest_%232-1st_place-A6B465?style=flat-square&logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAxNSAxNSIgc2hhcGUtcmVuZGVyaW5nPSJjcmlzcEVkZ2VzIj48cGF0aCBmaWxsPSIjRUNGMEUyIiBkPSJNMiAwaDExdjFoLTExek0wIDFoMTV2MWgtMTV6TTAgMmgxdjFoLTF6TTIgMmg1djFoLTV6TTggMmg1djFoLTV6TTE0IDJoMXYxaC0xek0wIDNoMXYxaC0xek0yIDNoNHYxaC00ek04IDNoNXYxaC01ek0xNCAzaDF2MWgtMXpNMCA0aDF2MWgtMXpNMiA0aDV2MWgtNXpNOCA0aDV2MWgtNXpNMTQgNGgxdjFoLTF6TTEgNWgxdjFoLTF6TTMgNWg0djFoLTR6TTggNWg0djFoLTR6TTEzIDVoMXYxaC0xek0zIDZoM3YxaC0zek05IDZoM3YxaC0zek00IDdoN3YxaC03ek01IDhoNXYxaC01ek02IDloM3YxaC0zek02IDEwaDN2MWgtM3pNNSAxMWg1djFoLTV6TTQgMTJoN3YxaC03ek0zIDEzaDl2MWgtOXpNMyAxNGg5djFoLTl6Ii8%2BPC9zdmc%2B" alt="1st place in Omarchy Plugin Contest #2"></a>
    <a href="https://omarchy.org"><img src="https://img.shields.io/badge/Omarchy-4.5%2B-A6B465?style=flat-square" alt="Omarchy 4.5 or later"></a>
    <a href="manifest.json"><img src="https://img.shields.io/badge/Station-4.6.0-A6B465?style=flat-square" alt="Station 4.6.0"></a>
    <a href="LICENSE"><img src="https://img.shields.io/badge/License-Apache%202.0-A6B465?style=flat-square" alt="Apache 2.0 license"></a>
    <a href="https://github.com/Yakumy/Station/stargazers"><img src="https://img.shields.io/github/stars/Yakumy/Station?style=flat-square&color=A6B465" alt="GitHub stars"></a>
  </p>
  <p>
    <a href="https://contest.omarchy.org/plugins-2026-autumn"><img src="docs/assets/readme/contest-winner-banner.svg" width="100%" alt="Station won 1st place in Omarchy Plugin Contest #2, with 121 of 575 votes among 100 plugins."></a>
  </p>
  <p>
    <a href="#install-update-uninstall">Install</a> ·
    <a href="#displays">Displays</a> ·
    <a href="#station--workspaces">Workspaces</a> ·
    <a href="#bars">Bars</a> ·
    <a href="#windows">Windows</a> ·
    <a href="#color-match">Color Match</a> ·
    <a href="#wallpapers">Wallpapers</a> ·
    <a href="#keybindings">Keybindings</a>
  </p>
</div>

---

## Meet Station

https://github.com/user-attachments/assets/04108926-8700-49e7-bef5-c98495b69125

Station is a multi-monitor manager for Omarchy. It helps you arrange your monitor
layout, manage how workspaces are assigned, place and customize each monitor's bar,
and set one wallpaper across all of your monitors. When you use a multi-monitor setup,
you are "Stationary", right? That's where the name Station comes from.

---

## Install, Update, Uninstall

To install Station:

```bash
omarchy plugin add https://github.com/Yakumy/Station.git --enable
```

To update Station:

```bash
omarchy plugin update yakumy.station
omarchy restart shell
```

To remove Station:

```bash
omarchy plugin remove yakumy.station
```

---

## Startup

Click the Station logo in the bar to open the panel. Station finds your displays and
enables its shortcuts on its own. There is nothing else to install or set up. While the
panel is open, press **q** or **Escape** to close it.

Station arranges your displays and numbers your workspaces itself. Don't run it next to
another monitor manager, such as hyprmoncfg, or a personal `workspaces.lua` that binds
`SUPER + 1…0`. Their monitor rules override Station's layout, and Station leaves
shortcuts that are already taken unbound.

Start with **Displays** to arrange your screens, then **Workspaces** to choose how
workspaces are assigned. **Bar**, **Windows**, **Color Match** and **Wallpaper**
customize the look. **Keybindings** lets you change any shortcut.

---

## Displays

![Displays tab](docs/assets/readme/display-tab.gif)

Station manages up to four displays. Drag monitors to where they sit on your desk,
rotate a screen, and choose **Extend**, **Mirror** or **Single**. Select a monitor to set its brightness, scale, resolution
and refresh rate. Text size changes text across Omarchy.

Layout changes open a 12-second **Keep / Revert** preview, so a wrong layout puts
itself back.

---

## Station & Workspaces

![Workspaces tab](docs/assets/readme/workspaces-tab.gif)

This tab is the core of Station. Decide how your workspaces are assigned, how many
you need on each monitor, and how the bar shows them. The layout updates as you
change the controls. Changes wait for **Apply**, and **Cancel** undoes them.

---

## Modes

Choose how workspaces are numbered in the Workspaces tab:

| Mode | How it works |
| --- | --- |
| **Station** | Every monitor switches together. `SUPER + 1` shows Station 1 on all screens. |
| **Repetitive** | Every monitor numbers its own workspaces from 1, as Omarchy 4.5 does. |
| **Non-repetitive** | Each number belongs to one monitor, as in Omarchy 4.0. |

---

## Workspaces

Use **−** and **+** on a monitor in the layout to change its workspaces, up to 10 per
monitor. In Non-repetitive, drag a workspace number onto the monitor you want.

Pick the bar indicator style (S1 S2 S3, 1 2 3, I II III or 一 二 三), a compact mode
(Off, On hover or On), and whether open apps show next to each workspace. Kanji
numerals use the bar font with fontconfig's CJK fallback; install `noto-fonts-cjk` if
they show as boxes.

---

## Directions

![Stations Direction](docs/assets/readme/directions.gif)

**Stations Direction** matches station navigation to your physical layout: LTR, RTL,
TTB or BTT. `CTRL + SUPER + arrows` move to the next or previous station in that
direction. It works in Station mode.

---

## Bars

![Bar tab](docs/assets/readme/bar-tab.gif)

If you use a bar of your own (a clone of Omarchy's bar, or another bar plugin), choose it
in the Bar tab's **Bar:** menu. Station runs it as it is, with Station's widget added to
it: the logo, the station numbers and the open apps move together as one widget there.
Station's own per-monitor bars and their controls are then off. A fresh install that finds
another bar asks you once, in that menu. A bar plugin with its own service can't be run
this way. Removing Station selects your bar again.

With Station's bars on, every monitor gets its own bar. Select a monitor to show or hide its bar, move it to
any edge with the arrows, and set its content size, height, width, background and
style. You can also drag a bar's free area toward another
edge, drag any widget (Station's logo and its indicator, each on its own) to a new place, and pull one off the bar to
remove it.

**Background:** Solid color, Transparent or Blur. **Style:** Omarchy's default bar or
separate Pills.

Widgets from other plugins work on Station's bars, except those that need their own
background service, such as a copy of Omarchy's volume widget. Omarchy gives that
service only to its own bar, so on Station's bar such a widget shows but does nothing,
unless its plugin [brings its own link](docs/widget-services.md) to that service.

![Pill bar with solid color background](docs/assets/readme/pill-bar-solid-color.png)

![Pill bar with blur background](docs/assets/readme/pill-bar-blur.png)

![Bar with transparent background](docs/assets/readme/bar-transparent.png)

---

## Windows

![Windows tab](docs/assets/readme/windows-tab.gif)

Tune inner and outer gaps, the next window's size, border roundness and animation
speed. Sample windows on your layout show the result while you drag. Release to apply.
Speed 0 turns animations off.

---

## Color Match

![Color Match tab](docs/assets/readme/color-match-tab.gif)

Give every monitor the look you want, from a warm, film-like tone to cool and crisp,
or simply make all your screens show the same white. Select a monitor and adjust its
temperature, tint, brightness, gamma and saturation. Each change applies when you
release the slider, and the settings follow the monitor to another port.

No digging through your monitor's buttons and on-screen menus. Station does it all
from your desktop.

---

## Wallpapers

![Wallpaper tab](docs/assets/readme/wallpaper-tab.gif)

| Mode | Use it for |
| --- | --- |
| **Span** | One large image across all your monitors. Drag to frame it, scroll to zoom. |
| **Per monitor** | A different image on each monitor. |
| **Same on all** | One image on every monitor, framed separately on each. |

**Follow Omarchy theme** keeps your wallpaper in step with theme changes. Your
original images and Omarchy's files are never changed.

**Choose theme** and **Choose theme background** open a carousel over the layout. Browse
with the arrow keys, press Enter to preview your choice, then Apply to switch the theme
on that background. In Per monitor, a theme background goes on the selected monitor only.

---

## Keybindings

| Action | Default shortcut |
| --- | --- |
| Switch station | `SUPER + 1…0` |
| Move window to station and follow | `SUPER + SHIFT + 1…0` |
| Move window without following | `SUPER + SHIFT + ALT + 1…0` |
| Previous / next station | `CTRL + SUPER + arrows` |
| Move across monitors and stations | `SUPER + SHIFT + CTRL + arrows` |

Change any shortcut in the **Keybindings** tab. Station checks for conflicts before
it applies a change. Removing Station restores Omarchy's default shortcuts.

---

## Development

Start with the [documentation index](docs/README.md). [AGENTS.md](AGENTS.md) lists the
rules for changing Station.

```bash
python3 test/run.py        # portable checks
python3 test/run.py all    # everything, needs a Wayland session
```

Station is free and open source under the [Apache License 2.0](LICENSE).
