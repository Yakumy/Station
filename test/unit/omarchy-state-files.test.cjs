// Station reads two of Omarchy's state files. Omarchy moved one of them, and Station
// went on reading a path that no longer existed, with no error to show for it.
const test = require('node:test');
const assert = require('node:assert/strict');
const { existsSync, readFileSync } = require('node:fs');
const { join } = require('node:path');
const { qmlFunction } = require('../helpers/runtime-source.cjs');
const Grid = require('../../lib/stations/Grid.js');
const service = readFileSync(join(__dirname, '../../Service.qml'), 'utf8');
const omarchy = process.env.OMARCHY_PATH || '/usr/share/omarchy';
const widget = join(omarchy, 'shell/plugins/bar/widgets/Workspaces.qml');
const persist = join(omarchy, 'bin/omarchy-hyprland-monitor-persist');

function stationPath(name) {
  assert.match(service, /omarchyState: \(Quickshell\.env\("XDG_STATE_HOME"\) \|\| Quickshell\.env\("HOME"\) \+ "\/\.local\/state"\) \+ "\/omarchy"/);
  return '/omarchy' + service.match(new RegExp(name + ': omarchyState \\+ "([^"]+)"'))[1];
}

test("Station reads the workspace blocks where Omarchy's own indicator does", { skip: !existsSync(widget) }, () => {
  assert.equal(stationPath('omarchyBlocksPath'), readFileSync(widget, 'utf8').match(/path: .*"(\/omarchy\/[^"]+)"/)[1]);
});

test("Station reads the monitor settings where Omarchy's command writes them", { skip: !existsSync(persist) }, () => {
  assert.equal(stationPath('panelSettingsPath'), readFileSync(persist, 'utf8').match(/^settings=.*\}(\/omarchy\/[^"]+)"/m)[1]);
});

test('the new block file wins, and the old one still serves Omarchy 4.5', () => {
  const c = { Grid, omarchyBlocks: { byConnector: {}, taken: [] }, omarchyBlocksText: '', oldBlocksText: '1\teDP-1\tAcme\n' };
  c.root = c;
  const read = () => { qmlFunction(service, 'readOmarchyBlocks', c)(); return JSON.parse(JSON.stringify(c.omarchyBlocks)); };
  assert.deepEqual(read(), { byConnector: { 'eDP-1': 1 }, taken: [1] });
  c.omarchyBlocksText = '0\teDP-1\tAcme\n1\tDP-2\tLenovo\n2\t\tGone\nbad\tDP-3\tx\n';
  assert.deepEqual(read(), { byConnector: { 'eDP-1': 0, 'DP-2': 1 }, taken: [0, 1, 2] });
  assert.equal(stationPath('oldBlocksPath'), '/omarchy/monitor-workspaces');
});
