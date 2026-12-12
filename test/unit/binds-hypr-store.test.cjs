const test = require('node:test');
const assert = require('node:assert/strict');
const B = require('../../lib/keybindings/Binds.js');
const H = require('../../lib/platform/Hypr.js');
const S = require('../../lib/platform/Store.js');
const G = require('../../lib/stations/Grid.js');
const { existsSync, readFileSync: readInstalled } = require('node:fs');
const tilingLua = (process.env.OMARCHY_PATH || '/usr/share/omarchy') + '/default/hypr/bindings/tiling.lua';

test('binding normalization ignores modifier order and aliases arrows', () => {
  assert.equal(B.normalize('shift + control + SUPER + ←'), 'SUPER+CTRL+SHIFT+LEFT');
  assert.equal(B.normalize('MOD4  ALT  1'), 'SUPER+ALT+1');
  assert.equal(B.validCombo('CTRL + SUPER + LEFT'), true);
  assert.equal(B.validCombo('LEFT'), false);
});

test('hyprctl and literal Lua fallbacks can add conflicts', () => {
  const hypr = B.parseHypr(JSON.stringify([{ modmask: 68, key: 'LEFT', keycode: 0, description: 'group' },
    { modmask: 64, key: '', keycode: 10, description: 'code bind' }]));
  assert.deepEqual(hypr, [{ combo: 'SUPER+CTRL+LEFT', description: 'group', source: 'hyprctl' },
    { combo: 'SUPER+CODE:10', description: 'code bind', source: 'hyprctl' }]);
  assert.deepEqual(B.parseLua('-- o.bind("SUPER + Z")\no.bind("SUPER + X", "Mine", "cmd")'),
    [{ combo: 'SUPER+X', description: 'Personal bindings.lua', source: 'lua' }]);
});

test('a localized menu still classifies stock defaults from hyprctl descriptions', () => {
  const menu = { ok: true, text: 'SUPER + 1 → 切换到工作区 1\nSUPER ALT SHIFT + LEFT → 将工作区移至左侧显示器' };
  const hypr = B.parseHypr(JSON.stringify([
    { modmask: 64, key: '', keycode: 10, description: 'Switch to workspace 1' },
    { modmask: 73, key: 'LEFT', keycode: 0, description: 'Move workspace to left monitor' }]));
  assert.equal(B.classify('SUPER + code:10', menu, hypr).status, 'replacement');
  assert.equal(B.classify('SUPER + SHIFT + ALT + LEFT', menu, hypr).status, 'replacement');
  assert.equal(B.classify('SUPER + code:10', menu, []).status, 'conflict');
  assert.equal(B.classify('SUPER + code:10', { ok: true, text: 'SUPER + 1 → 我的脚本' },
    [{ combo: 'SUPER + 1', description: '我的脚本', source: 'hyprctl' }]).status, 'conflict');
  assert.equal(B.classify('SUPER + code:10', menu,
    hypr.concat([{ combo: 'SUPER + code:10', source: 'lua' }])).status, 'conflict');
});

test('custom bindings retain action identity and stop being automatic replacements', () => {
  const custom = B.effectiveDefinitions({ 'go-left': 'SUPER + CTRL + J' });
  const left = custom.find(value => value.id === 'go-left');
  assert.equal(left.combo, 'SUPER + CTRL + J');
  assert.equal(left.replacement, false);
  assert.equal(left.defaultCombo, 'SUPER + CTRL + LEFT');
});

test('menu parser and classification preserve unknown semantics', () => {
  const text = 'CTRL + SUPER + LEFT → Move grouped window focus left\nSUPER + X → Personal';
  assert.deepEqual(B.parseMenu(text)[0], { combo: 'SUPER+CTRL+LEFT', description: 'Move grouped window focus left', source: 'menu' });
  assert.equal(B.classify('CTRL+SUPER+LEFT', { ok: true, text }, []).status, 'replacement');
  assert.equal(B.classify('SUPER+X', { ok: true, text }, []).status, 'conflict');
  assert.equal(B.classify('SUPER+Y', { ok: true, text }, []).status, 'free');
  assert.equal(B.classify('SUPER+Y', { ok: false, text: '' }, []).status, 'unverified');
  assert.equal(B.classify('SUPER+Y', { ok: false, text: '' }, [{ combo: 'SUPER Y' }]).status, 'conflict');
});

test('Omarchy 4.5.0 move-to-monitor defaults are replaced, not reported as conflicts', () => {
  const text = 'SUPER SHIFT CTRL + LEFT → Move window to left monitor\nSUPER SHIFT CTRL + UP → Move window to up monitor';
  assert.equal(B.classify('SHIFT + CTRL + SUPER + LEFT', { ok: true, text }, []).status, 'replacement');
  assert.equal(B.classify('SHIFT + CTRL + SUPER + UP', { ok: true, text }, []).status, 'replacement');
  assert.equal(B.classify('SHIFT + CTRL + SUPER + LEFT', { ok: true, text: 'SUPER SHIFT CTRL + LEFT → Mine' }, []).status, 'conflict');
  assert.equal(B.classify('SHIFT + CTRL + SUPER + LEFT', { ok: true, text }, [{ combo: 'SUPER+CTRL+SHIFT+LEFT', source: 'lua' }]).status, 'conflict');
  assert.equal(B.classify('SHIFT + CTRL + SUPER + DOWN', { ok: true, text: 'SUPER + X → Y' }, []).status, 'replacement');
});

test('M1 bind table contains all actions and only approved defaults replace', () => {
  const definitions = B.definitions();
  assert.equal(definitions.length, 38);
  assert.equal(definitions.filter(value => value.replacement).length, 36);
  assert.ok(definitions.some(value => value.combo === 'SUPER + CTRL + LEFT' && value.replacement));
  const lua = B.applyLua(definitions.slice(0, 1), []);
  assert.match(lua, /hl\.unbind\("SUPER \+ code:10"\)/);
  assert.match(lua, /omarchy-shell yakumy\.station switchStation 1/);
  const changed = B.applyLua([{ ...definitions[0], combo: 'SUPER + X', replacement: false }], ['SUPER + code:10']);
  assert.match(changed, /hl\.unbind\("SUPER \+ code:10"\)/);
  assert.doesNotMatch(changed, /hl\.unbind\("SUPER \+ X"\)/);
});

test('vertical station navigation is registered without unbinding unknown owners', () => {
  for (const key of ['up', 'down']) {
    const definition = B.definitions().find(row => row.id === `go-${key}`);
    assert.equal(definition.combo, `SUPER + CTRL + ${key.toUpperCase()}`);
    assert.equal(definition.method, 'goDirection');
    assert.equal(definition.argument, key);
    assert.equal(definition.replacement, false);
    const lua = B.applyLua([definition], []);
    assert.match(lua, new RegExp(`omarchy-shell yakumy.station goDirection ${key}`));
    assert.doesNotMatch(lua, /hl\.unbind/);
    assert.equal(B.classify(definition.combo, { ok: true, text: 'SUPER + X → Other' }, []).status, 'free');
    assert.equal(B.classify(definition.combo, { ok: true, text: `${definition.combo} → Personal` }, []).status, 'conflict');
  }
});

test('hypr generators validate every external value', () => {
  assert.equal(H.connector('DP-1'), 'DP-1');
  assert.throws(() => H.connector('DP-1"; os.execute("bad")'), /invalid connector/);
  assert.throws(() => H.address('not-an-address'), /invalid window address/);
  assert.equal(H.workspace(100), 100);
  assert.throws(() => H.workspace(101), /invalid workspace/);
  assert.equal(H.moveWindow('0xabc', 4, false), 'hl.dispatch(hl.dsp.window.move({ window = "address:0xabc", workspace = 4, follow = false }))');
  const rules = H.workspaceRules(G.assignments({ outputs: ['A', 'C'] }));
  assert.equal(rules.length, 20);
  assert.match(rules[3], /workspace = "4", monitor = "C"/);
  const blur = H.barBlur(true, { enabled: true, size: 8, passes: 3 });
  assert.match(blur, /name = "station-bar-blur"/);
  assert.match(blur, /namespace = "omarchy-bar"/);
  assert.match(blur, /ignore_alpha = 0/);
  assert.match(blur, /set_enabled\(true\)/);
  assert.match(blur, /blur = \{ enabled = true, size = 8, passes = 3 \}/);
  assert.match(H.barBlur(false), /set_enabled\(false\)/);
  assert.doesNotMatch(H.barBlur(false), /hl\.config/);
});

test('store defaults and migrations constrain public values', () => {
  assert.equal(S.STATE_VERSION, 4);
  const config = S.loadConfig({ mode: 'bad', direction: 'bad', graceMs: 999999, minStations: 0, lanes: [] });
  assert.equal(config.mode, 'extend');
  assert.equal(config.direction, 'ltr');
  assert.equal(config.graceMs, 30000);
  assert.equal('minStations' in config, false);
  assert.deepEqual(config.lanes, {});
  assert.equal(config.hideNative, true);
  // Both Omarchy widgets start hidden; a saved choice to show either stays.
  assert.equal(config.hideDisplay, true);
  assert.equal(S.loadConfig({ hideNative: false, hideDisplay: false }).hideDisplay, false);
  assert.equal(S.loadConfig({ hideNative: false, hideDisplay: false }).hideNative, false);
  assert.equal(S.loadConfig({ graceMs: 0 }).graceMs, 0);
  assert.equal(S.loadConfig({}).graceMs, 0);
  const state = S.loadState({ lastStation: 99 });
  assert.equal(state.lastStation, 10);
  assert.equal(state.displayLease, null);
  assert.equal(state.barBlurLease, null);
  assert.deepEqual(S.loadState({ barBlurLease: { originalEnabled: false, changed: true } }).barBlurLease,
    { originalEnabled: false, changed: true, originalSize: null, originalPasses: null });
});


test('bindings use v1 direct exec dispatchers and exact stock modifier spelling', () => {
  const definitions = B.definitions();
  const lua = B.applyLua(definitions, []);
  assert.match(lua, /hl\.bind\("SUPER \+ SHIFT \+ CTRL \+ LEFT", hl\.dsp\.exec_cmd\("omarchy-shell yakumy\.station shiftWindow left"\)/);
  assert.match(lua, /hl\.unbind\("SUPER \+ CTRL \+ LEFT"\)/);
  assert.match(lua, /hl\.unbind\("SUPER \+ CTRL \+ RIGHT"\)/);
  assert.doesNotMatch(lua, /o\.bind/);
});

test('a replacement unbinds every modifier order, because hl.unbind matches the registered one', () => {
  assert.deepEqual(B.spellings('SUPER + LEFT'), ['SUPER + LEFT']);
  assert.deepEqual(B.spellings('SUPER + CTRL + LEFT'), ['SUPER + CTRL + LEFT', 'CTRL + SUPER + LEFT']);
  assert.equal(B.spellings('SUPER + SHIFT + CTRL + RIGHT').length, 6);
  const lua = B.applyLua(B.definitions(), ['SHIFT + CTRL + SUPER + RIGHT']);
  const unbound = [...lua.matchAll(/hl\.unbind\("([^"]+)"\)/g)].map(match => match[1]);
  assert.equal(new Set(unbound).size, unbound.length, 'each spelling is unbound once');
  for (const combo of B.spellings('SUPER + SHIFT + CTRL + RIGHT')) assert.ok(unbound.includes(combo), combo);
  assert.ok(lua.lastIndexOf('hl.unbind("SUPER + SHIFT + CTRL + RIGHT")') < lua.indexOf('hl.bind("SUPER + SHIFT + CTRL + RIGHT"'));
});

test('a custom Station combo is not unbound as a replacement', () => {
  const lua = B.applyLua(B.effectiveDefinitions({ 'shift-left': 'SUPER + ALT + H' }), []);
  assert.match(lua, /hl\.bind\("SUPER \+ ALT \+ H"/);
  assert.doesNotMatch(lua, /hl\.unbind\("SUPER \+ ALT \+ H"\)/);
});

test('workspace-to-monitor defaults are removed without a replacement, unless personal', () => {
  const removals = B.unbindOnly();
  assert.equal(removals.length, 4);
  const lua = B.applyLua([], [], removals);
  for (const combo of removals) assert.ok(lua.includes(`hl.unbind("${combo}")`), combo);
  assert.doesNotMatch(lua, /hl\.bind/);
  const stock = 'SUPER SHIFT ALT + UP → Move workspace to up monitor';
  assert.equal(B.classify('SUPER + SHIFT + ALT + UP', { ok: true, text: stock }, []).status, 'replacement');
  assert.equal(B.classify('SUPER + SHIFT + ALT + UP', { ok: true, text: 'SUPER SHIFT ALT + UP → Mine' }, []).status, 'conflict');
  assert.equal(B.classify('SUPER + SHIFT + ALT + UP', { ok: true, text: stock }, [{ combo: 'SUPER+ALT+SHIFT+UP', source: 'lua' }]).status, 'conflict');
});

test('every move combo is registered in the installed Omarchy modifier spelling', { skip: !existsSync(tilingLua) }, () => {
  const source = readInstalled(tilingLua, 'utf8');
  for (const definition of B.definitions().filter(row => row.id.startsWith('shift-')))
    assert.ok(source.includes(`"${definition.combo}"`), definition.combo);
});
