const test = require('node:test');
const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { ownerFunction, qmlFunction } = require('../helpers/bar-settings.cjs');
const Recovery = require('../../lib/platform/Recovery.js');

// Station must be the selected bar for its service to load, so it hosts the user's own
// bar instead of replacing it. These run the production functions on plain doubles.
function owner(bar, preferences = {}) {
  const c = { hostConfig: bar, preferences, userBar: '', writes: 0 };
  c.publishHost = change => {
    const scoped = { bar: JSON.parse(JSON.stringify(c.hostConfig)) };
    change(scoped); c.hostConfig = scoped.bar; c.writes++; return true;
  };
  for (const name of ['activeShellBar', 'writeHostBar', 'chooseHostBar', 'setHostBar', 'reconcileActiveBarLayout',
    'publishMonitorBars', 'commitMonitorBar']) c[name] = ownerFunction(name, c);
  return c;
}
const plugins = (...ids) => [{ id: 'omarchy.bar', kinds: ['bar'], firstParty: true },
  { id: 'yakumy.station', kinds: ['bar', 'bar-widget', 'service'], firstParty: false },
  { id: 'acme.clock', kinds: ['bar-widget'], firstParty: false },
  ...ids.map(id => ({ id, kinds: ['bar'], firstParty: false }))];
const layout = () => ({ left: [{ id: 'omarchy.menu' }, { id: 'me.workspaces' }], center: [], right: [] });

test('a first start hosts the one bar the user installed, and gives its layout the logo', () => {
  const c = owner({ id: 'yakumy.station', position: 'top', layout: layout() });
  c.chooseHostBar(plugins('me.bar'));
  assert.equal(c.hostConfig.stationHost, 'me.bar');
  assert.equal(c.reconcileActiveBarLayout(), true);
  assert.deepEqual(c.hostConfig.layout.left.map(entry => entry.id), ['omarchy.menu', 'yakumy.station', 'me.workspaces']);
  assert.equal(c.reconcileActiveBarLayout(), false, 'the row is added once');
  assert.equal(c.hostConfig.id, 'yakumy.station', 'Station stays selected, or its service unloads');
});

test('a first start keeps Station\'s bars with no other bar, with several, or with saved rows', () => {
  for (const [ids, preferences] of [[[], {}], [['me.bar', 'you.bar'], {}], [['me.bar'], { 'DP-1': { position: 'left' } }]]) {
    const c = owner({ id: 'yakumy.station', layout: layout() }, preferences);
    c.chooseHostBar(plugins(...ids));
    assert.equal(c.hostConfig.stationHost, '');
    assert.equal(c.reconcileActiveBarLayout(), false);
  }
});

test('a saved choice stands, unless its bar is no longer installed', () => {
  const kept = owner({ id: 'yakumy.station', stationHost: '', layout: layout() });
  kept.chooseHostBar(plugins('me.bar'));
  assert.equal(kept.writes, 0);
  const stock = owner({ id: 'yakumy.station', stationHost: 'omarchy.bar', layout: layout() });
  stock.chooseHostBar(plugins());
  assert.equal(stock.writes, 0);
  const gone = owner({ id: 'yakumy.station', stationHost: 'me.bar', layout: layout() });
  gone.chooseHostBar(plugins());
  assert.equal(gone.hostConfig.stationHost, '');
});

test('nothing is written while another bar is selected', () => {
  const c = owner({ id: 'me.bar', layout: layout() });
  c.chooseHostBar(plugins('me.bar'));
  assert.equal(c.setHostBar(true), 'unsupported');
  assert.equal(c.writes, 0);
});

test('the setting moves between the hosted bar and Station\'s, and the logo row with it', () => {
  const c = owner({ id: 'yakumy.station', stationHost: '', layout: layout() });
  c.chooseHostBar(plugins());
  assert.equal(c.setHostBar(true), 'ok');
  assert.equal(c.hostConfig.stationHost, 'omarchy.bar', 'Omarchy\'s bar when the user has none');
  c.reconcileActiveBarLayout();
  assert.equal(c.hostConfig.layout.left[1].id, 'yakumy.station');
  assert.equal(c.setHostBar(false), 'ok');
  assert.equal(c.reconcileActiveBarLayout(), true);
  assert.deepEqual(c.hostConfig.layout, layout());
});

test('a hosted bar takes no per-monitor edit and no per-monitor write', () => {
  const c = owner({ id: 'yakumy.station', stationHost: 'me.bar', layout: layout() });
  assert.equal(c.commitMonitorBar('DP-1', { position: 'left' }, false), 'hosted');
  assert.equal(c.publishMonitorBars({ 'DP-1': { position: 'left' } }), false);
  assert.equal(c.writes, 0);
  assert.equal(c.hostConfig.monitors, undefined);
});

test('removal selects the hosted bar again, and only a plain plugin id reaches the script', () => {
  assert.equal(Recovery.cleanupCommand('/s', '/m', null, null, '/w', '/c', 'me.bar').at(-1), 'me.bar');
  assert.deepEqual(Recovery.cleanupCommand('/s', '/m', null, null, null, null, 'me.bar').slice(-3), ['', '', 'me.bar']);
  for (const host of ['', 'omarchy.bar', 'a;b', '../x', '$(id)'])
    assert.equal(Recovery.cleanupCommand('/s', '/m', null, null, '/w', '/c', host).at(-1), '/c');
  assert.match(Recovery.cleanup, /host_bar=\$\{11:-\}/);
  assert.match(Recovery.cleanup, /retry omarchy plugin enable "\$host_bar"/);
});

test('the full bar passes the shell\'s calls on to a hosted bar, and survives one that lacks them', () => {
  const bar = readFileSync('Bar.qml', 'utf8');
  const context = { instances: [], hosting: true,
    hosted: { panelWidgetIdAt: (region, index) => region + ':' + index, moduleWidgets: id => [id] } };
  context.hostCall = qmlFunction(bar, 'hostCall', context);
  assert.equal(qmlFunction(bar, 'panelWidgetIdAt', context)('right', 2), 'right:2');
  assert.deepEqual(qmlFunction(bar, 'moduleWidgets', context)('yakumy.station'), ['yakumy.station']);
  assert.equal(qmlFunction(bar, 'isBarWidgetOpen', context)('x'), false);
  assert.equal(qmlFunction(bar, 'drawn', context)(), true, 'an older bar without drawn() never holds the restart cover');
  context.hosted = null;
  assert.equal(qmlFunction(bar, 'drawn', context)(), false, 'a bar still loading holds it');
});
