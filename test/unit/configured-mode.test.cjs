// Issue #35: a laptop panel that Hyprland had at 800x600 for a moment was saved at
// 800x600 by an unrelated edit, and stayed there.
const test = require('node:test');
const assert = require('node:assert/strict');
const Model = require('../../lib/displays/Model.js');
const MonitorsLua = require('../../lib/displays/MonitorsLua.js');
const { harness } = require('../helpers/display-transaction.cjs');

const modes = ['1920x1080@60.01Hz', '1920x1080@48.00Hz', '1680x1050@60.01Hz', '800x600@60.01Hz', '640x480@60.01Hz'];
const pick = (display, sources = {}) => Model.configuredMode({ name: 'eDP-1', mode: '800x600@60.01Hz', availableModes: modes, ...display }, sources);

test('a passing smaller mode gives way to the configured one', () => {
  assert.equal(pick({}), '1920x1080@60.01Hz', 'an internal panel with no setting is native');
  assert.equal(pick({ name: 'DP-1' }, { saved: '1920x1080@48.00Hz' }), '1920x1080@48.00Hz');
  assert.equal(pick({ name: 'DP-1' }, { panel: '1920x1080@48.00' }), '1920x1080@48.00Hz', 'Omarchy writes no Hz');
  assert.equal(pick({ name: 'DP-1' }, { panel: '1680x1050', saved: '1920x1080@60.01Hz' }), '1680x1050@60.01Hz',
    "Omarchy's choice is applied last, so it wins");
});

test('a mode somebody chose is kept', () => {
  assert.equal(pick({}, { saved: '800x600@60.01Hz' }), '800x600@60.01Hz');
  assert.equal(pick({}, { panel: '800x600@60.01', saved: '1920x1080@60.01Hz' }), '800x600@60.01Hz');
  assert.equal(pick({}, { personal: 'hl.monitor({ output = "eDP-1", mode = "800x600@60" })' }), '800x600@60.01Hz');
  assert.equal(pick({}, { personal: 'hl.monitor({ output = "", mode = "highrr" })' }), '800x600@60.01Hz');
  assert.equal(pick({}, { personal: '-- mode = "800x600"\nhl.monitor({ output = "", mode = "preferred" })' }), '1920x1080@60.01Hz');
  assert.equal(pick({ mode: '1920x1080@48.00Hz' }, { saved: '1920x1080@60.01Hz' }), '1920x1080@48.00Hz', 'only the size counts');
  assert.equal(pick({ mode: '1920x1080@60.01Hz' }, { saved: '800x600@60.01Hz' }), '1920x1080@60.01Hz', 'a larger mode is no fallback');
});

test('nothing is guessed without a reason', () => {
  assert.equal(pick({ name: 'DP-1' }), '800x600@60.01Hz', 'an external display with no setting');
  assert.equal(pick({ name: 'DP-1' }, { saved: '3840x2160@60.00Hz' }), '800x600@60.01Hz', 'a mode the monitor no longer has');
  assert.equal(pick({ mode: '', availableModes: [] }), '');
  assert.deepEqual(Model.panelModes('1920x1080@60.01\t0x0\t1\t0\tAcme A\n\t0x0\t1\t0\tAcme B\n1280x720\t0x0\t1\tAcme C\nbroken'),
    { 'Acme A': '1920x1080@60.01', 'Acme C': '1280x720' });
});

// The real controller, with output A dropped to 800x600 while B is edited.
function dropped(sources = {}) {
  const h = harness();
  h.setMonitors(h.live().map(monitor => ({ ...monitor, availableModes: ['1920x1080@60.00Hz', '1280x720@60.00Hz', '800x600@60.00Hz'] })));
  h.c.syncDisplayDraft();
  if (sources.block !== false) h.c.monitorsSource = MonitorsLua.generate(h.c.displayDraft, { mode: 'extend', enabled: ['A', 'B'] }).block + '\n'
    + (sources.personal || '');
  h.c.panelSettingsSource = sources.panel || '';
  h.setMonitors(h.live().map(monitor => monitor.name === 'A' ? { ...monitor, description: 'Acme A', width: 800, height: 600 } : monitor));
  h.c.syncDisplayDraft();
  return h;
}
const saved = h => MonitorsLua.managedGeometry(h.c.candidate);

test('an edit of another display does not save the passing mode', () => {
  const h = dropped();
  assert.equal(h.c.displayDraft[0].mode, '800x600@60.00Hz', 'the panel still shows what runs');
  assert.equal(h.c.applyDisplaySetting('B', 'scale', 2), 'started');
  h.drain();
  assert.equal(saved(h).A.mode, '1920x1080@60.00Hz');
  assert.equal(saved(h).B.scale, 2);
  assert.ok(saved(h).B.x >= 1920, 'the display does not come back on top of its neighbor');
  assert.equal(h.live()[0].width, 1920, 'and the monitor is back at its mode');
});

test('neither does scaling the display itself, nor a preview that is kept', () => {
  let h = dropped();
  assert.equal(h.c.applyDisplaySetting('A', 'scale', 1.25), 'started');
  h.drain();
  assert.deepEqual([saved(h).A.mode, saved(h).A.scale], ['1920x1080@60.00Hz', 1.25]);
  h = dropped();
  assert.equal(h.c.setDisplayPosition('B', 1920, 200), 'ok');
  assert.equal(h.c.previewLayout(), 'started');
  h.drain();
  assert.equal(h.c.keepPreview(), 'started');
  h.drain();
  assert.equal(saved(h).A.mode, '1920x1080@60.00Hz');
  assert.equal(saved(h).B.y, 200);
});

test('a small mode picked in Station, Omarchy or a personal rule is saved', () => {
  let h = dropped();
  h.setMonitors(h.live().map(monitor => ({ ...monitor, width: 1920, height: 1080 })));
  h.c.syncDisplayDraft();
  assert.equal(h.c.applyDisplaySetting('A', 'mode', '800x600@60.00Hz'), 'started');
  h.drain();
  assert.equal(saved(h).A.mode, '800x600@60.00Hz');
  for (const sources of [{ panel: '800x600@60.00\t0x0\t1\t0\tAcme A\n' }, { personal: 'hl.monitor({ output = "A", mode = "800x600@60" })\n' }]) {
    h = dropped(sources);
    assert.equal(h.c.applyDisplaySetting('B', 'scale', 2), 'started');
    h.drain();
    assert.equal(saved(h).A.mode, '800x600@60.00Hz', JSON.stringify(sources));
  }
});
