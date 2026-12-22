// Changing Station's own shortcuts: any of them, conflict or not.
const test = require('node:test');
const assert = require('node:assert/strict');
const B = require('../../lib/keybindings/Binds.js');
const { ownerSource, qmlFunction } = require('../helpers/runtime-source.cjs');
const source = ownerSource('keybindings/KeybindingsController');
const plain = value => JSON.parse(JSON.stringify(value));

// The controller's production functions over plain state, with the compositor recorded.
function controller(config = {}) {
  const c = { Binds: B, applied: [], checks: 0, bindStatuses: [], configGeneration: 1, bindProbeGeneration: 1,
    appliedGeneration: 1, menuBindingsOk: true, menuBindingsText: 'SUPER + X → Other', hyprBindingsText: '', personalBindingsText: '',
    config: { keybindings: {}, approvedReplacements: [], ...config }, persisted: { appliedBinds: [] },
    updateConfig(change) { c.config = { ...c.config, ...plain(change) }; }, saveState() {},
    applyBinds() { c.checks++; }, evalLua(lua, done) { c.lua = lua; done(0); } };
  c.root = c;
  for (const name of ['setBindings', 'approveBinding', 'finishBindCheck']) c[name] = qmlFunction(source, name, c);
  c.check = text => { if (text !== undefined) c.menuBindingsText = text; c.finishBindCheck(); };
  c.status = id => c.bindStatuses.find(row => row.id === id);
  return c;
}
const unbinds = lua => [...lua.matchAll(/hl\.unbind\("([^"]+)"\)/g)].map(match => match[1]);

test('a shortcut moves to a free key, and its old key is released', () => {
  const c = controller();
  c.check();
  assert.equal(c.setBindings({ 'go-left': 'SUPER + J' }), 'ok');
  assert.equal(c.checks, 1, 'the change is applied at once');
  c.check();
  assert.equal(c.status('go-left').combo, 'SUPER + J');
  assert.equal(c.status('go-left').status, 'free');
  assert.match(c.lua, /hl\.bind\("SUPER \+ J", hl\.dsp\.exec_cmd\("omarchy-shell yakumy\.station goDirection left"\)/);
  assert.ok(unbinds(c.lua).includes('SUPER + CTRL + LEFT'));
  assert.doesNotMatch(c.lua, /hl\.bind\("SUPER \+ CTRL \+ LEFT"/);
  assert.equal(c.setBindings({ 'go-left': '' }), 'ok');
  assert.deepEqual(c.config.keybindings, {}, 'the default is not saved');
});

test('a number is saved by keycode, as Omarchy binds it', () => {
  assert.equal(B.canonical('SHIFT + SUPER + 4'), 'SUPER + SHIFT + code:13');
  assert.equal(B.canonical('SUPER + 0'), 'SUPER + code:19');
  assert.equal(B.canonical('SUPER+CODE:10'), 'SUPER + code:10');
  assert.equal(B.effectiveDefinitions({ 'go-up': 'SUPER + ALT + 4' }).find(row => row.id === 'go-up').combo,
    'SUPER + ALT + code:13', 'a digit saved by an older version works too');
  assert.equal(B.edit({}, { 'switch-1': 'SUPER + 1' }).changed.length, 0, 'the default by another name is no change');
});

test('two Station actions cannot share a key', () => {
  assert.equal(B.edit({}, { 'go-left': 'CTRL + SUPER + RIGHT' }).error, 'duplicate');
  assert.equal(B.edit({}, { 'go-up': 'SUPER + 1' }).error, 'duplicate', 'digit and keycode are one key');
  assert.equal(B.edit({}, { 'go-left': 'SUPER + J', 'go-right': 'SUPER + J' }).error, 'duplicate');
  assert.equal(B.edit({}, { 'go-left': 'SUPER + CTRL + RIGHT', 'go-right': 'SUPER + CTRL + LEFT' }).error, '', 'a swap is fine');
  const c = controller();
  assert.equal(c.setBindings({ 'go-left': 'SUPER + CTRL + RIGHT' }), 'duplicate');
  assert.deepEqual(c.config.keybindings, {}); assert.equal(c.checks, 0);
  for (const changes of [{ 'go-left': 'J' }, { 'go-left': 'SUPER' }, { nothing: 'SUPER + J' }, { 'go-left': 'SUPER + "' }])
    assert.equal(c.setBindings(changes), 'invalid', JSON.stringify(changes));
});

test('a shortcut moved onto an Omarchy default replaces it instead of firing with it', () => {
  const c = controller({ keybindings: { 'go-left': 'SUPER + CTRL + RIGHT', 'go-right': 'SUPER + CTRL + LEFT' } });
  c.check('SUPER CTRL + LEFT → Move grouped window focus left\nSUPER CTRL + RIGHT → Move grouped window focus right');
  for (const combo of ['SUPER + CTRL + LEFT', 'SUPER + CTRL + RIGHT']) {
    assert.ok(unbinds(c.lua).includes(combo), combo);
    assert.ok(c.lua.lastIndexOf(`hl.unbind("${combo}")`) < c.lua.indexOf(`hl.bind("${combo}"`), combo);
  }
});

test('a personal key stays until it is approved, and then every name of it is unbound', () => {
  const c = controller();
  c.setBindings({ 'go-up': 'SUPER + ALT + 4' });
  c.check('SUPER ALT + 4 → Mine');
  assert.deepEqual(plain(c.status('go-up').owners), ['Mine']);
  assert.equal(c.status('go-up').status, 'conflict');
  assert.doesNotMatch(c.lua, /goDirection up/);
  assert.equal(c.approveBinding(c.status('go-up').combo), 'ok');
  c.check();
  assert.match(c.lua, /goDirection up/);
  for (const combo of ['SUPER + ALT + code:13', 'SUPER + ALT + 4']) assert.ok(unbinds(c.lua).includes(combo), combo);
  c.setBindings({ 'go-up': 'SUPER + U' });
  c.setBindings({ 'go-up': 'SUPER + ALT + 4' });
  assert.deepEqual(c.config.approvedReplacements, [], 'picking the key again asks again');
});

test('the rows show the real shortcuts, and name the ones with a key of their own', () => {
  assert.equal(B.display('SUPER + SHIFT + code:13'), 'SUPER + SHIFT + 4');
  assert.equal(B.display('CTRL + SUPER + LEFT'), 'SUPER + CTRL + ←');
  const rows = custom => B.effectiveDefinitions(custom).filter(row => row.id.startsWith('switch-'));
  let row = B.group(rows({}));
  assert.deepEqual([row.modifiers, row.keys, row.members.length, row.others.length], [['SUPER'], '1 … 0', 10, 0]);
  row = B.group(rows({ 'switch-3': 'SUPER + F3', 'switch-4': 'SUPER + ALT + 4' }));
  assert.deepEqual([row.modifiers, row.members.length, row.others.map(value => value.id)], [['SUPER'], 8, ['switch-3', 'switch-4']]);
  assert.equal(B.group(B.definitions().filter(value => value.id.startsWith('shift-'))
    .map(value => ({ ...value, defaultCombo: value.combo }))).keys, '← → ↑ ↓');
});
