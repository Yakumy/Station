const test = require('node:test');
const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const Vim = require('../../lib/panel/Vim.js');
const Store = require('../../lib/platform/Store.js');
const { runtimeSource, qmlFunction } = require('../helpers/runtime-source.cjs');

const read = name => readFileSync(join(__dirname, '../..', name), 'utf8');
const plain = value => JSON.parse(JSON.stringify(value));

test('vimMode is an explicit boolean preference, off by default', () => {
  assert.equal(Store.configDefaults().vimMode, false);
  assert.equal(Store.loadConfig({}).vimMode, false);
  assert.equal(Store.loadConfig({ vimMode: true }).vimMode, true);
  assert.equal(Store.loadConfig({ vimMode: false }).vimMode, false);
  assert.equal(Store.loadConfig({ vimMode: 'yes' }).vimMode, false);
});

test('the service stores vimMode through setSetting and saves the config', () => {
  const service = runtimeSource();
  const context = {
    config: Store.loadConfig({}),
    saves: 0,
    store: { saveConfig() { context.saves++ } },
  };
  const setSetting = qmlFunction(service, 'setSetting', context);
  assert.equal(setSetting('vimMode', true), 'ok');
  assert.equal(context.config.vimMode, true);
  assert.equal(context.saves, 1);
  assert.equal(setSetting('vimMode', false), 'ok');
  assert.equal(context.config.vimMode, false);
  assert.equal(context.saves, 2);
});

test('the Settings tab exposes Vim mode as the third plain toggle', () => {
  const settings = read('lib/panel/SettingsTab.qml');
  const rows = [...settings.matchAll(/PlainToggleRow \{([\s\S]*?)\n {2}\}/g)].map(match => match[1]);
  assert.equal(rows.length, 3);
  assert.match(rows[0], /label: "Show Omarchy default workspace indicator"/);
  assert.match(rows[1], /label: "Show Omarchy Display Icon"/);
  assert.match(rows[2], /objectName: "vimModeToggle"[\s\S]*?label: "Vim mode"[\s\S]*?config\.vimMode === true[\s\S]*?setSetting\("vimMode", !checked\)/);
});

test('Vim cursor helpers clamp and step at the edges', () => {
  assert.equal(Vim.clampIndex(0, 0), -1);
  assert.equal(Vim.clampIndex(-4, 3), 0);
  assert.equal(Vim.clampIndex(9, 3), 2);
  assert.equal(Vim.moveIndex(2, 1, 3), 2);
  assert.equal(Vim.moveIndex(0, -1, 3), 0);
  assert.equal(Vim.coarseStep(50, 0, 100, true), 10);
  assert.equal(Vim.steppedValue(50, 1, 1, false, 0, 100, true), 51);
  assert.equal(Vim.steppedValue(50, 1, 1, true, 0, 100, true), 60);
  assert.equal(Vim.steppedValue(9, 1, 1, false, 0, 10, true), 10);
  assert.equal(Vim.extremeValue('min', 1, 100, true), 1);
  assert.equal(Vim.extremeValue('max', 1, 100, true), 100);
});

test('the panel resets Vim selection with the page and keeps popups and capture out of its keys', () => {
  const panel = read('lib/panel/StationPanel.qml');
  const settings = read('lib/panel/SettingsTab.qml');
  assert.match(panel, /onSelectedTabChanged: \{[\s\S]*?root\.vimResetForTab\(\)/);
  assert.match(panel, /function vimResetForTab\(\)[\s\S]*?root\.vimTabSerial\+\+[\s\S]*?root\.vimSyncTargets\(true\)/);
  assert.match(panel, /function vimMoveBy\(delta\)[\s\S]*?root\.vimSyncTargets\(false\)/);
  assert.match(panel, /readonly property bool vimInputBlocked: \{[\s\S]*?capturing === true[\s\S]*?picker !== ""/);
  assert.match(panel, /blocked: root\.vimInputBlocked/);
  assert.match(panel, /function vimTextKey\(text, modifiers\)[\s\S]*?text === "g"[\s\S]*?text === "t"[\s\S]*?text === "T"/);
  assert.match(panel, /function vimTextKey\(text, modifiers\)[\s\S]*?Qt\.ControlModifier[\s\S]*?control === "d"[\s\S]*?control === "u"[\s\S]*?control === "f"[\s\S]*?control === "b"/);
  assert.match(panel, /objectName: "vimFocusOverlay"[\s\S]*?clip: true[\s\S]*?Border\.controlSpec\("focus"/);
  assert.match(panel, /onCloseRequested: root\.requestPanelClose\(\)/);
  assert.match(panel, /function requestPanelClose\(\)[\s\S]*?root\.vimPendingG[\s\S]*?root\.close\(\)/);
  for (const path of [
    'lib/panel/ControlSlider.qml', 'lib/panel/ControlDropdown.qml', 'lib/panel/InlineDropdown.qml',
    'lib/panel/ActionButton.qml', 'lib/panel/ControlButton.qml', 'lib/panel/ChoiceChip.qml',
    'lib/panel/ToggleSwitch.qml', 'lib/panel/MonitorCard.qml', 'lib/keybindings/BindingKeyPicker.qml',
  ]) assert.match(read(path), /vimFocusable|vimActivate|vimStep/, path);
  assert.match(settings, /function vimActivate\(\) \{ if \(enabled\) clicked\(\) \}/);
});

test('the keybinding editor forwards capture state so the panel can pause Vim keys', () => {
  const editor = read('lib/keybindings/BindingEditor.qml');
  const tab = read('lib/keybindings/KeybindingsTab.qml');
  assert.match(editor, /onCapturingChanged: root\.capturing = visible && capturing/);
  assert.match(editor, /onCapturingChanged: if \(root\.tab && root\.tab\.setEditorCapturing\)/);
  assert.match(tab, /function setEditorCapturing\(editor, active\)/);
  assert.match(tab, /readonly property bool capturing: capturingEditors\.length > 0/);
});
