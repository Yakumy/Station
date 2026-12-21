const test = require('node:test');
const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { ownerFunction, qmlFunction } = require('../helpers/bar-settings.cjs');
const Recovery = require('../../lib/platform/Recovery.js');
const Store = require('../../lib/platform/Store.js');
const BarModel = require('../../lib/bars/omarchy/BarModel.js');

// Station must be the selected bar for its service to load, so it hosts the user's own
// bar instead of replacing it. These run the production functions on plain doubles.
function owner(bar, { fresh = false, pending = false, busy = false } = {}) {
  const c = { hostConfig: bar, preferences: {}, writes: 0, fresh, choicePending: pending, firstStartChecked: false,
    shownBar: null, reportedLayout: null, scheduled: 0, saved: [], barOptions: [{ id: '', name: 'Station', enabled: true }, { id: 'omarchy.bar', name: 'Omarchy', enabled: true }] };
  c.publishHost = change => {
    const scoped = { bar: JSON.parse(JSON.stringify(c.hostConfig)) };
    change(scoped); c.hostConfig = scoped.bar; c.writes++; return true;
  };
  c.persistChoicePending = value => c.saved.push(value);
  c.operationBusy = () => busy;
  c.scheduleReconcile = () => { c.scheduled++; };
  for (const name of ['activeShellBar', 'writeHostBar', 'setChoicePending', 'pluginsListed', 'hostable', 'firstStart',
    'setHostBar', 'setHostedBarPosition', 'flushPendingHostedPosition', 'reportShownBar', 'reconcileActiveBarLayout',
    'publishMonitorBars', 'commitMonitorBar']) c[name] = ownerFunction(name, c);
  return c;
}
const plugins = (...bars) => [{ id: 'omarchy.bar', name: 'Bar', kinds: ['bar'], firstParty: true },
  { id: 'yakumy.station', name: 'Station', kinds: ['bar', 'bar-widget', 'service'], firstParty: false },
  { id: 'acme.clock', name: 'Clock', kinds: ['bar-widget'], firstParty: false },
  ...bars.map(bar => typeof bar === 'string' ? { id: bar, name: bar.toUpperCase(), kinds: ['bar'], firstParty: false } : bar)];
const layout = () => ({ left: [{ id: 'omarchy.menu' }, { id: 'me.workspaces' }], center: [], right: [] });
const station = extra => Object.assign({ id: 'yakumy.station', position: 'top', layout: layout() }, extra);

test('an existing install keeps Station\'s bars and writes nothing', () => {
  const c = owner(station(), { fresh: false });
  c.pluginsListed(plugins('me.bar'));
  assert.equal(c.writes, 0);
  assert.equal(c.choicePending, false);
  assert.deepEqual(c.saved, []);
  assert.equal(c.reconcileActiveBarLayout(), false, 'a missing key is Station\'s bars');
});

test('a fresh install with no other bar uses Station\'s bars without a question', () => {
  const c = owner(station(), { fresh: true });
  c.pluginsListed(plugins());
  assert.equal(c.writes, 0);
  assert.equal(c.choicePending, false);
});

test('a fresh install with another bar asks once, and any pick answers', () => {
  for (const pick of ['', 'me.bar', 'omarchy.bar']) {
    const c = owner(station(), { fresh: true });
    c.pluginsListed(plugins('me.bar', 'you.bar'));
    assert.equal(c.choicePending, true);
    assert.deepEqual(c.saved, [true]);
    assert.equal(c.writes, 0, 'Station\'s bars show while the question is open');
    c.pluginsListed(plugins('me.bar', 'you.bar'));
    assert.deepEqual(c.saved, [true], 'asked once a session');
    assert.equal(c.setHostBar(pick), 'ok');
    assert.equal(c.choicePending, false);
    assert.deepEqual(c.saved, [true, false]);
    assert.equal(c.hostConfig.stationHost, pick, 'Station included: the pick is saved');
  }
});

test('a fresh install hosts the bar Omarchy records it replaced, when it can', () => {
  const c = owner(station({ previousId: 'me.bar' }), { fresh: true });
  c.pluginsListed(plugins('me.bar'));
  assert.equal(c.hostConfig.stationHost, 'me.bar');
  assert.equal(c.choicePending, false);
  const stock = owner(station({ previousId: 'omarchy.bar' }), { fresh: true });
  stock.pluginsListed(plugins());
  assert.equal(stock.writes, 0, 'from Omarchy\'s own bar, Station\'s bars');
  const serviced = owner(station({ previousId: 'me.bar' }), { fresh: true });
  serviced.pluginsListed(plugins({ id: 'me.bar', name: 'Me', kinds: ['bar', 'service'], firstParty: false }));
  assert.equal(serviced.choicePending, true, 'a bar with a service cannot be hosted, so ask');
});

test('the options are Station, Omarchy and every other bar; a bar with a service is not hostable', () => {
  const c = owner(station());
  c.pluginsListed(plugins('me.bar', { id: 'big.bar', name: 'Big', kinds: ['bar', 'service'], firstParty: false }));
  assert.deepEqual(JSON.parse(JSON.stringify(c.barOptions.map(option => [option.id, option.enabled]))),
    [['', true], ['omarchy.bar', true], ['me.bar', true], ['big.bar', false]]);
  assert.equal(c.setHostBar('big.bar'), 'invalid');
  assert.equal(c.setHostBar('nobody.bar'), 'invalid');
  assert.equal(c.setHostBar('acme.clock'), 'invalid');
  assert.equal(c.writes, 0);
});

// Omarchy tells a third-party service nothing when a plugin is added, so each panel open
// reads the plugin list again. That listing feeds the choices only and settles no lease.
test('a bar installed while the shell runs is a choice after the next panel open', () => {
  const c = owner(station());
  c.pluginsListed(plugins());
  assert.equal(c.setHostBar('me.bar'), 'invalid', 'not installed yet');
  c.pluginsListed(plugins('me.bar'));
  assert.deepEqual(Array.from(c.barOptions, option => option.id), ['', 'omarchy.bar', 'me.bar']);
  assert.equal(c.writes, 0, 'listing again writes nothing');
  assert.equal(c.setHostBar('me.bar'), 'ok');

  const controller = readFileSync('lib/bars/BarSettingsController.qml', 'utf8');
  assert.match(controller, /onPanelWantedChanged: if \(panelWanted && typeof listPlugins === "function"\) listPlugins\(\)/);
  assert.match(readFileSync('Service.qml', 'utf8'), /listPlugins: function\(\) \{ leases\.listPlugins\(\) \}/);
  const leases = readFileSync('lib/bars/StockWidgetLeases.qml', 'utf8');
  const listing = leases.slice(leases.indexOf('  function listPlugins()'));
  assert.match(listing, /root\.listed\(list\)/);
  assert.doesNotMatch(listing, /handleStockPlugins|stockDisable|displayDisable/, 'a panel open settles no lease');
});

test('a saved bar that is gone, or now has a service, falls back to Station\'s', () => {
  const gone = owner(station({ stationHost: 'me.bar' }));
  gone.pluginsListed(plugins());
  assert.equal(gone.hostConfig.stationHost, '');
  const serviced = owner(station({ stationHost: 'me.bar' }));
  serviced.pluginsListed(plugins({ id: 'me.bar', kinds: ['bar', 'service'], firstParty: false }));
  assert.equal(serviced.hostConfig.stationHost, '');
  const kept = owner(station({ stationHost: 'omarchy.bar' }));
  kept.pluginsListed(plugins());
  assert.equal(kept.writes, 0);
});

test('nothing is written while another bar is selected', () => {
  const c = owner({ id: 'me.bar', layout: layout() }, { fresh: true });
  c.pluginsListed(plugins('me.bar'));
  assert.equal(c.setHostBar('me.bar'), 'unsupported');
  assert.equal(c.writes, 0);
  assert.equal(c.choicePending, false);
});

test('a switch that would reload Hyprland is refused during a display preview', () => {
  const c = owner(station(), { busy: true });
  c.pluginsListed(plugins('me.bar'));
  assert.equal(c.setHostBar('me.bar'), 'busy');
  assert.equal(c.setHostBar(''), 'ok', 'the bar already shown is no switch');
  assert.equal(c.writes, 1);
});

test('choosing Omarchy starts its one bar on top', () => {
  const c = owner(station({ position: 'right' }));
  c.pluginsListed(plugins());
  assert.equal(c.setHostBar('omarchy.bar'), 'ok');
  assert.equal(c.hostConfig.stationHost, 'omarchy.bar');
  assert.equal(c.hostConfig.position, 'top', 'Omarchy\'s bar enters on its top edge');
  const other = owner(station({ position: 'right' }));
  other.pluginsListed(plugins('me.bar'));
  assert.equal(other.setHostBar('me.bar'), 'ok');
  assert.equal(other.hostConfig.position, 'right', 'another bar keeps its own edge');
});

test('a hosted arrow turns every monitor and writes the one edge after the panel closes', () => {
  const c = owner({ id: 'yakumy.station', stationHost: 'omarchy.bar', position: 'right', monitors: {} });
  c.pluginsListed(plugins());
  c.panelWanted = true;
  assert.equal(c.setHostedBarPosition('bottom'), 'ok');
  assert.equal(c.writes, 0, 'the panel stays open');
  assert.equal(c.hostedBarPosition, 'bottom', 'both monitor previews turn at once');
  c.panelWanted = false;
  assert.equal(c.flushPendingHostedPosition(), true);
  assert.equal(c.hostConfig.position, 'bottom');
  assert.equal(c.writes, 1);
});

test('Station\'s own bars refuse the hosted arrow', () => {
  const c = owner(station());
  c.pluginsListed(plugins());
  assert.equal(c.setHostedBarPosition('left'), 'unavailable');
  assert.equal(c.writes, 0);
});

test('the choice moves the logo row between the hosted bar and Station\'s', () => {
  const c = owner(station({ stationHost: '' }));
  c.pluginsListed(plugins());
  assert.equal(c.setHostBar('omarchy.bar'), 'ok');
  assert.equal(c.reconcileActiveBarLayout(), true);
  assert.deepEqual(c.hostConfig.layout.left.map(entry => entry.id), ['omarchy.menu', 'yakumy.station', 'me.workspaces']);
  assert.equal(c.reconcileActiveBarLayout(), false, 'the row is added once');
  assert.equal(c.hostConfig.id, 'yakumy.station', 'Station stays selected, or its service unloads');
  assert.equal(c.setHostBar(''), 'ok');
  assert.equal(c.reconcileActiveBarLayout(), true);
  assert.deepEqual(c.hostConfig.layout, layout());
});

test('the hosted bar keeps Station\'s saved places for its own bars', () => {
  const places = { stationWidget: { section: 'right', index: 0 }, stationIndicator: { section: 'center', index: 1 } };
  const c = owner(station(Object.assign({ stationHost: 'me.bar' }, JSON.parse(JSON.stringify(places)))));
  c.reconcileActiveBarLayout();
  assert.deepEqual({ stationWidget: c.hostConfig.stationWidget, stationIndicator: c.hostConfig.stationIndicator }, places);
  c.hostConfig.stationHost = '';
  c.reconcileActiveBarLayout();
  assert.deepEqual({ stationWidget: c.hostConfig.stationWidget, stationIndicator: c.hostConfig.stationIndicator }, places);
});

test('the service follows the bar Bar.qml shows, not only the saved choice', () => {
  const c = owner(station({ stationHost: 'me.bar' }));
  assert.equal(c.commitMonitorBar('DP-1', { position: 'left' }, false), 'hosted');
  assert.equal(c.publishMonitorBars({ 'DP-1': { position: 'left' } }), false);
  assert.equal(c.writes, 0);
  assert.equal(c.reportShownBar(''), 'ok', 'the hosted bar failed and Station\'s stand in');
  assert.equal(c.ownBar, true);
  assert.equal(c.activeHostBar, '');
  assert.equal(c.reportShownBar('me.bar'), 'ok');
  assert.equal(c.ownBar, false);
  assert.equal(c.reportShownBar('../x'), 'invalid');
});

test('removal selects the hosted bar again, and only a plain plugin id reaches the script', () => {
  assert.equal(Recovery.cleanupCommand('/s', '/m', null, null, '/w', '/c', 'me.bar').at(-1), 'me.bar');
  assert.deepEqual(Recovery.cleanupCommand('/s', '/m', null, null, null, null, 'me.bar').slice(-3), ['', '', 'me.bar']);
  for (const host of ['', 'omarchy.bar', 'a;b', '../x', '$(id)', '-rf', '.hidden', 'a..b'])
    assert.equal(Recovery.cleanupCommand('/s', '/m', null, null, '/w', '/c', host).at(-1), '/c', host);
  assert.match(Recovery.cleanup, /host_bar=\$\{11:-\}/);
  assert.match(Recovery.cleanup, /case "\$host_bar" in \*\[!A-Za-z0-9\._-\]\*\|\[!A-Za-z0-9\]\*\|\*\.\.\*\) exit 2;; esac/);
  assert.match(Recovery.cleanup, /retry omarchy plugin enable "\$host_bar"/);
  for (const id of ['-x', '.x', 'a..b', '', 'a/b']) assert.equal(BarModel.validPluginId(id), false, id);
  for (const id of ['me.bar', 'a', 'A-1_b.c']) assert.equal(BarModel.validPluginId(id), true, id);
});

test('the pending question is saved state, false unless saved true', () => {
  assert.equal(Store.stateDefaults().barChoicePending, false);
  assert.equal(Store.loadState({ barChoicePending: true }).barChoicePending, true);
  assert.equal(Store.loadState({ barChoicePending: 'yes' }).barChoicePending, false);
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

test('the hosted bar reads only the manifest of the bar now chosen, and never gets Station\'s service', () => {
  const bar = readFileSync('Bar.qml', 'utf8');
  assert.doesNotMatch(bar, /hostManifest\.text\(\)/, 'no manifest read inside a binding');
  const context = { hostBar: 'you.bar', failedHostBar: '', hostEntry: { bar: '', url: '' },
    BarModel, console: { warn() {} }, Qt: { resolvedUrl: url => 'file:///plugins/station/' + url } };
  context.manifestBar = qmlFunction(bar, 'manifestBar', context);
  const read = qmlFunction(bar, 'readHostManifest', context);
  const failed = qmlFunction(bar, 'hostManifestFailed', context);
  const manifest = (id, extra = {}) => JSON.stringify(Object.assign({ id, kinds: ['bar'], entryPoints: { bar: 'Bar.qml' } }, extra));
  read('file:///plugins/me.bar/manifest.json', manifest('me.bar'));
  assert.deepEqual(context.hostEntry, { bar: '', url: '' }, 'a late read for the old bar is ignored');
  failed('file:///plugins/me.bar/manifest.json');
  assert.equal(context.failedHostBar, '');
  read('file:///plugins/you.bar/manifest.json', manifest('you.bar'));
  assert.equal(context.hostEntry.bar, 'you.bar');
  assert.match(context.hostEntry.url, /\.\.\/you\.bar\/Bar\.qml$/);
  for (const extra of [{ kinds: ['bar', 'service'] }, { entryPoints: { bar: '../x/Bar.qml' } }, { entryPoints: { bar: '/etc/x.qml' } }]) {
    context.failedHostBar = '';
    read('file:///plugins/you.bar/manifest.json', manifest('you.bar', extra));
    assert.equal(context.failedHostBar, 'you.bar', JSON.stringify(extra));
  }
  context.hostBar = 'nobody.bar'; context.failedHostBar = '';
  failed('file:///plugins/nobody.bar/manifest.json');
  assert.equal(context.failedHostBar, 'nobody.bar', 'a bar that is not installed gives way');
  const facade = bar.match(/id: hostedShell[\s\S]*?\n  \}/)[0];
  assert.match(facade, /function serviceFor\(id\) \{ return null \}/);
  assert.match(bar, /if \("shell" in item\) item\.shell = hostedShell/);
  assert.doesNotMatch(bar, /item\[name\][^\n]*"shell"|"shell", "manifest"/);
});

test('the logo row settles after the shell shows a stale shell.json', () => {
  const source = readFileSync('lib/bars/BarSettingsController.qml', 'utf8');
  // A check during the echo sees the old layout and does nothing ...
  const c = owner(station({ stationHost: 'omarchy.bar', layout: Object.assign(layout(), { left: [{ id: 'omarchy.menu' }, { id: 'yakumy.station' }] }) }));
  assert.equal(c.reconcileActiveBarLayout(), false);
  // ... and the fresh file brings no new value to react to, so a second check must run.
  c.hostConfig = station({ stationHost: 'omarchy.bar' });
  assert.equal(c.reconcileActiveBarLayout(), true);
  assert.deepEqual(c.hostConfig.layout.left.map(entry => entry.id), ['omarchy.menu', 'yakumy.station', 'me.workspaces']);
  assert.match(source, /onHostBarChanged: scheduleReconcile\(\)/);
  assert.match(source, /onStationRowSavedChanged: scheduleReconcile\(\)/);
  assert.match(source, /id: reconcileSettle\n\s+interval: root\.echoWindow \+ 100\n\s+onTriggered: root\.reconcileActiveBarLayout\(\)/);
  assert.match(source, /function scheduleReconcile\(\) \{\n\s+Qt\.callLater\(reconcileActiveBarLayout\)\n\s+reconcileSettle\.restart\(\)/);
  assert.match(readFileSync('Service.qml', 'utf8'), /onShellChanged: barSettings\.scheduleReconcile\(\)/);
});

test('the service follows Bar.qml\'s current config, and decides the row on the shell\'s own', () => {
  // The shell refreshes a plugin's copy of the bar config before the config itself, so
  // the service's copy is one write behind. Here it still shows Station's bars.
  const c = owner(station({ stationHost: '' }));
  let current = station({ stationHost: 'omarchy.bar' });
  c.publishHost = change => {
    const scoped = { bar: JSON.parse(JSON.stringify(current)) };
    change(scoped); current = scoped.bar; c.writes++; return true;
  };
  assert.equal(c.reconcileActiveBarLayout(), false, 'its own copy shows nothing to do');
  assert.equal(c.reportShownBar('omarchy.bar', 'omarchy.bar', false), 'ok');
  assert.equal(c.scheduled, 1, 'a new report checks the row again');
  assert.equal(c.reportShownBar('omarchy.bar', 'omarchy.bar', false), 'ok');
  assert.equal(c.scheduled, 1, 'an unchanged report does not');
  assert.equal(c.reconcileActiveBarLayout(), true);
  assert.deepEqual(current.layout.left.map(entry => entry.id), ['omarchy.menu', 'yakumy.station', 'me.workspaces']);
  // A report that is itself behind changes nothing the shell already has right.
  c.reconcileActiveBarLayout();
  assert.equal(current.layout.left.filter(entry => entry.id === 'yakumy.station').length, 1, 'added once');
  assert.equal(c.reportShownBar('', '../x', true), 'ok');
  assert.deepEqual(JSON.parse(JSON.stringify(c.reportedLayout)), { chosen: 'omarchy.bar', row: false }, 'a malformed report is ignored');
});

test('a pick is written even when the service\'s copy already shows it', () => {
  // Picked Omarchy, then Station before the copy caught up: the copy still says "".
  const c = owner(station({ stationHost: '' }));
  let current = station({ stationHost: 'omarchy.bar' });
  c.publishHost = change => {
    const scoped = { bar: JSON.parse(JSON.stringify(current)) };
    change(scoped); current = scoped.bar; c.writes++; return true;
  };
  c.pluginsListed(plugins());
  assert.equal(c.setHostBar(''), 'ok');
  assert.equal(current.stationHost, '');
});
