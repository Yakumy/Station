<!--
Thank you for contributing to Station. Before you open this pull request:

- Target `dev`, never `main`. `main` only moves at a release.
- Do not bump the version. Leave `manifest.json`, the README badge, the version test and
  the CHANGELOG headings alone. The maintainers choose the version and write the
  CHANGELOG when they release. Give your changelog line below instead.
- Read AGENTS.md. `python3 docs/find.py <the file you edit>` finds the contract for it.
- One feature or fix per pull request.
-->

## What changes

<!-- What the user sees, in a few lines. Then how it works: the owner in lib/, and any
new saved key or file. -->

## Why

<!-- The problem, or a link to the issue. For a design choice, why this one and not the
simpler one. -->

## Changelog line

<!-- One line for the CHANGELOG, written for users. "None" for internal changes. -->

## Risk

<!-- Delete the lines that do not apply, and explain each one that stays. -->

- Changes a saved format: `shell.json`, Station's config or state, `monitors.lua` or
  `looknfeel.lua`. Old settings still load as: …
- Reloads Hyprland, or changes outputs, binds or workspaces at runtime.
- Changes the bar. Compared with the installed stable Omarchy's bar
  (`python3 test/lint/bar-upstream.py`): …
- Changes the bridge contract (`lib/panel/ServiceContract.js`, the proxies and the bridge
  tests, together).
- Runs a command. Arguments are argv arrays or validated positional arguments, never
  text interpolated into shell or Lua.

## Environment

<!-- Where you tested. Paste the output of:

jq -r .version ~/.config/omarchy/plugins/yakumy.station/manifest.json
git rev-parse --short origin/dev
omarchy version
hyprctl version | head -1
quickshell --version
-->

- Station (installed):
- Based on `dev` at:
- Omarchy:
- Hyprland:
- Quickshell:
- Monitors (count, and any laptop, mirrored or disabled output):

## Tested

<!-- Tag each line: [LIVE] seen on a running desktop, [QTTEST] Qt harness,
[SRC] read from installed source, [INFER] reasoned, not observed.
See docs/testing.md#evidence-levels. -->

- [ ] `python3 test/run.py all` passes (or `python3 test/run.py qml` without a
      Wayland session; say which)
- [ ] New or changed behavior has a unit test or a QML harness
- [ ] …

## Checklist

- [ ] The base branch is `dev`
- [ ] No version bump and no CHANGELOG heading
- [ ] Docs changed with the behavior, and `python3 docs/find.py --index` has been run
- [ ] UI uses the theme's tokens: no private palette, hardcoded radius, shadow, glow or
      gradient. Screenshots or a GIF are attached for a visible change
- [ ] The diff holds only this change
