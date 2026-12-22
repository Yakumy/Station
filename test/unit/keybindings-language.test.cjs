// Issue #34: Omarchy shows its binding names in the user's language, and Station
// recognizes Omarchy's defaults by their English names. In German all 36 defaults
// turned into conflicts.
const test = require('node:test');
const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } = require('node:fs');
const { tmpdir } = require('node:os');
const { join } = require('node:path');
const B = require('../../lib/keybindings/Binds.js');

const omarchy = process.env.OMARCHY_PATH || '/usr/share/omarchy';
const installed = existsSync(join(omarchy, 'bin/omarchy-menu-keybindings'))
  && existsSync(join(omarchy, 'default/i18n/de/keybindings.json'));
const masks = { SHIFT: 1, CTRL: 4, ALT: 8, SUPER: 64 };

// Omarchy's own workspace, group and monitor defaults, as tiling.lua registers them.
function stockBinds() {
  const rows = [];
  for (let n = 1; n <= 10; n++) rows.push([`SUPER + code:${n + 9}`, `Switch to workspace ${n}`],
    [`SUPER + SHIFT + code:${n + 9}`, `Move window to workspace ${n}`],
    [`SUPER + SHIFT + ALT + code:${n + 9}`, `Move window silently to workspace ${n}`]);
  for (const side of ['LEFT', 'RIGHT']) rows.push([`SUPER + CTRL + ${side}`, `Move grouped window focus ${side.toLowerCase()}`]);
  for (const side of ['LEFT', 'RIGHT', 'UP', 'DOWN']) rows.push(
    [`SUPER + SHIFT + CTRL + ${side}`, `Move window to ${side.toLowerCase()} monitor`],
    [`SUPER + SHIFT + ALT + ${side}`, `Move workspace to ${side.toLowerCase()} monitor`]);
  return rows;
}

// Runs Omarchy's real listing in one language, against a fake hyprctl and an empty home.
function listing(command, language, binds) {
  const home = mkdtempSync(join(tmpdir(), 'station-keybindings-'));
  try {
    const bin = join(home, 'bin'), config = join(home, '.config');
    mkdirSync(bin); mkdirSync(join(config, 'omarchy'), { recursive: true });
    writeFileSync(join(config, 'omarchy/language'), language + '\n');
    writeFileSync(join(home, 'binds'), binds.map(([combo, description]) => {
      const mask = combo.split(' + ').reduce((sum, part) => sum + (masks[part] || 0), 0);
      return `bind\n\tmodmask: ${mask}\n\tsubmap: \n\tkey: ${combo}\n\tkeycode: 0\n\tcatchall: false\n`
        + `\tdescription: ${description}\n\tdispatcher: __lua\n\targ: 1\n\n`;
    }).join(''));
    writeFileSync(join(bin, 'hyprctl'), `#!/bin/sh\n[ "$1" = binds ] && cat '${join(home, 'binds')}'\nexit 0\n`);
    chmodSync(join(bin, 'hyprctl'), 0o755);
    const env = { ...process.env, HOME: home, XDG_CONFIG_HOME: config, XDG_CACHE_HOME: join(home, '.cache'),
      OMARCHY_PATH: omarchy, PATH: [bin, join(omarchy, 'bin'), process.env.PATH].join(':') };
    delete env.OMARCHY_LANGUAGE_FILE;
    return execFileSync(command[0], command.slice(1), { env, encoding: 'utf8' });
  } finally { rmSync(home, { recursive: true, force: true }); }
}

test('Station asks for the English listing, and the controller uses that command', () => {
  assert.deepEqual(B.menuCommand(), ['env', 'OMARCHY_LANGUAGE_FILE=/dev/null', 'omarchy', 'menu', 'keybindings', '--print']);
  const controller = readFileSync(join(__dirname, '../../lib/keybindings/KeybindingsController.qml'), 'utf8');
  assert.match(controller, /command: Binds\.menuCommand\(\)/);
  assert.doesNotMatch(controller, /"keybindings", "--print"/);
});

test('no Omarchy language turns its default shortcuts into conflicts', { skip: !installed }, () => {
  const german = listing(['omarchy', 'menu', 'keybindings', '--print'], 'de', stockBinds());
  assert.match(german, /Zu Arbeitsbereich 4 wechseln/, 'the plain listing is translated, so this test means something');
  assert.equal(B.definitions().filter(row =>
    B.classify(row.combo, { ok: true, text: german }, []).status === 'conflict').length, 36, 'what the issue showed');
  for (const language of ['en', 'de', 'ja', 'ar', 'pt-BR']) {
    const text = listing(B.menuCommand(), language, stockBinds());
    assert.match(text, /Switch to workspace 4/, language);
    const menu = { ok: true, text };
    const conflicts = B.definitions().filter(row => B.classify(row.combo, menu, []).status === 'conflict');
    assert.deepEqual(conflicts.map(row => row.combo), [], language);
    for (const combo of B.unbindOnly()) assert.equal(B.classify(combo, menu, []).status, 'replacement', `${language} ${combo}`);
  }
});

test('a personal shortcut is still a conflict in any language', { skip: !installed }, () => {
  const binds = stockBinds().map(row => row[0] === 'SUPER + code:13' ? [row[0], 'Meine Notizen'] : row);
  const text = listing(B.menuCommand(), 'de', binds);
  assert.deepEqual(B.classify('SUPER + code:13', { ok: true, text }, []), { status: 'conflict', owners: ['Meine Notizen'] });
});

test('every default Station replaces is still named that way in the installed Omarchy', { skip: !installed }, () => {
  const names = Object.keys(JSON.parse(readFileSync(join(omarchy, 'default/i18n/de/keybindings.json'), 'utf8')));
  for (const [, description] of stockBinds())
    assert.ok(names.includes(description.replace(/\d+$/, '%1')), description);
});
