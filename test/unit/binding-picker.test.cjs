const test = require('node:test');
const assert = require('node:assert/strict');
const { readFileSync, readdirSync } = require('node:fs');

test('Station runtime has no native editable input or clipboard API, including hidden controls', () => {
  const files = ['Panel.qml', 'Service.qml', ...readdirSync('lib', { recursive: true })
    .filter(name => /\.(qml|js)$/.test(name)).map(name => 'lib/' + name)];
  for (const file of files) {
    const source = readFileSync(file, 'utf8').replace(/\/\/[^\n]*|\/\*[\s\S]*?\*\//g, '');
    assert.doesNotMatch(source, /\b(?:TextField|TextInput|TextEdit|TextArea|Clipboard)\b/, file);
  }
});

test('the shortcut picker updates only the draft and consumes explicit activation', () => {
  const source = readFileSync('lib/keybindings/BindingEditor.qml', 'utf8');
  assert.match(source, /available: root\.tab\.active/);
  assert.match(source, /onPicked: function\(key\) \{ root\.tab\.editingKey = key \}/);
  assert.match(source, /text: "Cancel"\s+onClicked: root\.tab\.stopEditing\(\)/);
  assert.match(source, /text: "Apply"[\s\S]*?onClicked: root\.tab\.applyBindingEdit\(\)/);
});
