const test = require('node:test');
const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { join } = require('node:path');

const monitorBar = readFileSync(
  join(__dirname, '../../lib/bars/omarchy/MonitorBar.qml'),
  'utf8',
);

test('barDragEnabled defaults to true and disables only when barConfig.dragToMove is false', () => {
  const match = monitorBar.match(/readonly property bool barDragEnabled:\s*(.+)/);
  assert.ok(match, 'MonitorBar.qml defines barDragEnabled');
  const evaluate = new Function('barConfig', `return (${match[1].trim()});`);
  assert.equal(evaluate(null), true);
  assert.equal(evaluate(undefined), true);
  assert.equal(evaluate({}), true);
  assert.equal(evaluate({ dragToMove: true }), true);
  assert.equal(evaluate({ dragToMove: false }), false);
});

test('MonitorBar guards bar move, widget drag and open-hand cursor on barDragEnabled', () => {
  assert.match(monitorBar, /function beginBarMove\(window\) \{\n\s*if \(!barDragEnabled\) return/);
  assert.match(monitorBar, /function beginBarDrag\(sourceSlot, pressX, pressY\) \{\n\s*if \(!barDragEnabled\) return/);
  assert.match(monitorBar, /cursorShape:\s*!root\.barDragEnabled\s*\?\s*Qt\.ArrowCursor\s*:\s*\(dragging\s*\?\s*Qt\.ClosedHandCursor\s*:\s*Qt\.OpenHandCursor\)/);
  assert.match(monitorBar, /function startDrag\(x, y\) \{\n\s*if \(!root\.barDragEnabled \|\| dragging\) return/);
  assert.match(monitorBar, /onPositionChanged:\s*function\(mouse\) \{\n\s*if \(!root\.barDragEnabled \|\| !canReorder \|\| !\(mouse\.buttons & Qt\.LeftButton\)\) return/);
});
