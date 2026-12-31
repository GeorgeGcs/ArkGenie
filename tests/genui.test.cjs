const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { createLoader, getTypeScript } = require('./helpers/ets-loader.cjs');
const modelPath = 'genui/src/main/ets/model/A2uiMessage.ets';
const {
  A2uiOp, A2uiProps, A2uiSurfaceStore, A2uiGraphLimits, A2uiRenderGuard, A2uiValidator
} = createLoader()(modelPath);

function component(id, children = [], text = id) {
  const props = new A2uiProps();
  props.set('title', text);
  return { id, type: 'card', props, children };
}
function upsert(store, node, surfaceId = 'main') {
  return store.apply({ op: A2uiOp.UPSERT_COMPONENT, surfaceId, component: node });
}
function valid(result) { assert.deepEqual(result, { valid: true, errors: [] }); }
function snapshot(surface) {
  return {
    rootIds: [...surface.rootIds], data: { ...surface.data },
    components: [...surface.components].map(([id, node]) => [id, {
      id: node.id, type: node.type, children: [...node.children],
      props: node.props.keys().map(key => [key, node.props.get(key)])
    }])
  };
}
function rejectedWithoutMutation(store, node, error) {
  const surface = store.get('main');
  const oldComponents = surface.components;
  const oldRoots = surface.rootIds;
  const oldData = surface.data;
  const before = snapshot(surface);
  const result = upsert(store, node);
  assert.equal(result.valid, false);
  assert.match(result.errors.join(';'), error);
  assert.equal(store.get('main'), surface);
  assert.equal(surface.components, oldComponents);
  assert.equal(surface.rootIds, oldRoots);
  assert.equal(surface.data, oldData);
  assert.deepEqual(snapshot(surface), before);
}

test('self-cycle on a new surface is rejected without creating state', () => {
  const store = new A2uiSurfaceStore();
  const result = upsert(store, component('self', ['self']));
  assert.equal(result.valid, false);
  assert.match(result.errors.join(';'), /cycle/);
  assert.equal(store.get('main'), undefined);
  assert.deepEqual(store.all(), []);
});

test('self-cycle replacement preserves the old component, roots and data', () => {
  const store = new A2uiSurfaceStore();
  valid(upsert(store, component('old', [], 'original')));
  valid(store.apply({ op: A2uiOp.UPDATE_DATA, surfaceId: 'main', data: { keep: 'value' } }));
  rejectedWithoutMutation(store, component('old', ['old'], 'rejected'), /cycle/);
});

test('reachable mutual cycles and longer cycles are rejected before commit', () => {
  const store = new A2uiSurfaceStore();
  valid(upsert(store, component('root', ['a'])));
  valid(upsert(store, component('a', ['b'])));
  rejectedWithoutMutation(store, component('b', ['a']), /cycle/);
  valid(upsert(store, component('b', ['c'])));
  rejectedWithoutMutation(store, component('c', ['root']), /cycle/);
});

test('disconnected cycles are rejected even when a separate valid root exists', () => {
  const store = new A2uiSurfaceStore();
  valid(upsert(store, component('visible')));
  valid(upsert(store, component('a', ['b'])));
  rejectedWithoutMutation(store, component('b', ['a']), /cycle/);
  assert.deepEqual(store.get('main').rootIds, ['visible', 'a']);
});

test('forward references, shared descendants and child replacement remain legal', () => {
  const store = new A2uiSurfaceStore();
  valid(upsert(store, component('root', ['left', 'right'])));
  valid(upsert(store, component('left', ['shared'])));
  valid(upsert(store, component('right', ['shared'])));
  valid(upsert(store, component('shared')));
  assert.deepEqual(store.get('main').rootIds, ['root']);
  valid(upsert(store, component('shared', [], 'replacement')));
  valid(store.apply({ op: A2uiOp.REMOVE_COMPONENT, surfaceId: 'main', componentId: 'shared' }));
  assert.equal(store.get('main').components.has('shared'), false);
  valid(upsert(store, component('shared')));
  assert.deepEqual(store.get('main').rootIds, ['root']);
});

test('64 known levels are accepted, completing a forward reference at 65 is atomic rejection', () => {
  const store = new A2uiSurfaceStore();
  assert.equal(A2uiGraphLimits.MAX_DEPTH, 64);
  for (let i = 0; i < A2uiGraphLimits.MAX_DEPTH; i++) {
    valid(upsert(store, component(`n${i}`, [`n${i + 1}`])));
  }
  rejectedWithoutMutation(store, component('n64'), /maximum depth 64/);
  // A new ancestor can violate the bound too; validate longest path, not first visited path.
  rejectedWithoutMutation(store, component('shortcut', ['n63', 'n0']), /maximum depth 64/);
  valid(upsert(store, component('n63')));
});

test('graph validation checks longest DAG paths regardless of map insertion order', () => {
  const nodes = new Map();
  nodes.set('root', component('root', ['tail', 'n0']));
  nodes.set('tail', component('tail'));
  for (let i = 62; i >= 0; i--) {
    nodes.set(`n${i}`, component(`n${i}`, [i === 62 ? 'tail' : `n${i + 1}`]));
  }
  assert.match(A2uiValidator.validateGraph(nodes).errors.join(';'), /maximum depth 64/);
  nodes.get('root').children = ['n1', 'tail'];
  valid(A2uiValidator.validateGraph(nodes));
});

test('surface limit counts disconnected nodes, permits replacements and isolates surfaces', () => {
  const store = new A2uiSurfaceStore();
  assert.equal(A2uiGraphLimits.MAX_COMPONENTS, 1024);
  for (let i = 0; i < A2uiGraphLimits.MAX_COMPONENTS; i++) {
    valid(upsert(store, component(`n${i}`)));
  }
  rejectedWithoutMutation(store, component('overflow'), /maximum component count 1024/);
  valid(upsert(store, component('n0', [], 'replacement at capacity')));
  valid(upsert(store, component('overflow'), 'other'));
  valid(store.apply({ op: A2uiOp.REMOVE_COMPONENT, surfaceId: 'main', componentId: 'n1' }));
  valid(upsert(store, component('overflow')));
});

test('duplicate child IDs are rejected including unresolved forward references', () => {
  const store = new A2uiSurfaceStore();
  const result = upsert(store, component('new', ['missing', 'missing']));
  assert.equal(result.valid, false);
  assert.match(result.errors.join(';'), /duplicate child id missing/);
  assert.equal(store.get('main'), undefined);
  valid(upsert(store, component('root', ['leaf'])));
  valid(upsert(store, component('leaf')));
  rejectedWithoutMutation(store, component('root', ['leaf', 'leaf']), /duplicate child id leaf/);
});

test('child count bounds include missing references and accept the exact boundary', () => {
  const store = new A2uiSurfaceStore();
  assert.equal(A2uiGraphLimits.MAX_CHILDREN, 128);
  const children = Array.from({ length: 128 }, (_, i) => `missing${i}`);
  valid(upsert(store, component('root', children)));
  rejectedWithoutMutation(store, component('root', children.concat('overflow')), /maximum child count 128/);
  // Reject a very large unresolved list before walking it.
  rejectedWithoutMutation(store, component('root', new Array(1000000).fill('missing')), /maximum child count 128/);
});

test('small layered DAG cannot trigger exponential renderer expansion', () => {
  const store = new A2uiSurfaceStore();
  assert.equal(A2uiGraphLimits.MAX_RENDER_NODES, 4096);
  // 22 real nodes represent 4094 render occurrences; all children are shared.
  for (let level = 0; level < 11; level++) {
    const children = [`level${level + 1}a`, `level${level + 1}b`];
    valid(upsert(store, component(`level${level}a`, children)));
    valid(upsert(store, component(`level${level}b`, children)));
  }
  valid(upsert(store, component('extra1')));
  valid(upsert(store, component('extra2'))); // Exactly 4096 instances.
  rejectedWithoutMutation(store, component('extra3'), /maximum render node count 4096/);
  rejectedWithoutMutation(store, component('level11a'), /maximum render node count 4096/);
  assert.equal(store.get('main').components.size, 24);
});

test('applyJson preserves earlier valid operations, rejects a cycle, and allows subsequent messages', () => {
  const store = new A2uiSurfaceStore();
  const results = store.applyJson(JSON.stringify([
    { op: 'upsertComponent', surfaceId: 'main', component: { id: 'a', type: 'column', children: ['b'] } },
    { op: 'upsertComponent', surfaceId: 'main', component: { id: 'b', type: 'column', children: ['a'] } },
    { op: 'upsertComponent', surfaceId: 'main', component: { id: 'b', type: 'text', props: { text: 'safe' } } }
  ]));
  assert.deepEqual(results.map(result => result.valid), [true, false, true]);
  assert.deepEqual(store.get('main').rootIds, ['a']);
  assert.equal(store.get('main').components.get('b').type, 'text');
});

test('pure render guard stops cycles and level 65 without blocking shared nodes in different branches', () => {
  assert.equal(A2uiRenderGuard.canEnter('root', []), true);
  assert.equal(A2uiRenderGuard.canEnter('root', ['root']), false);
  assert.equal(A2uiRenderGuard.canEnter('a', ['root', 'a', 'b']), false);
  const ancestors = Array.from({ length: 63 }, (_, i) => `n${i}`);
  assert.equal(A2uiRenderGuard.canEnter('leaf', ancestors), true);
  assert.equal(A2uiRenderGuard.canEnter('leaf', ancestors.concat('n63')), false);
  assert.equal(A2uiRenderGuard.canEnter('shared', ['root', 'left']), true);
  assert.equal(A2uiRenderGuard.canEnter('shared', ['root', 'right']), true);
  assert.equal(ancestors.length, 63);
});

test('layout expands shared children independently and stops recursive paths even after external mutation', () => {
  const { A2uiRendererController } = createLoader()('genui/src/main/ets/A2uiRendererController.ets');
  const controller = new A2uiRendererController();
  for (const node of [component('root', ['a', 'b']), component('a', ['leaf']), component('b', ['leaf']), component('leaf')]) {
    assert.deepEqual(controller.apply({op: A2uiOp.UPSERT_COMPONENT, surfaceId: 's', component: node}), []);
  }
  const roots = controller.roots('s');
  assert.deepEqual(roots.map(item => item.node.id), ['root']);
  assert.deepEqual(roots[0].children.map(item => item.children[0].node.id), ['leaf', 'leaf']);
  controller.surface('s').components.get('leaf').children.push('root');
  assert.deepEqual(controller.roots('s'), []);
});

test('ArkUI forwards the current surface and the list item scope on all interaction paths', () => {
  const source = fs.readFileSync(path.resolve(__dirname, '../genui/src/main/ets/A2uiRenderer.ets'), 'utf8');
  const actions = [...source.matchAll(/this\.controller\.emitAction\(\{([\s\S]*?)\}\)/g)].map(match => match[1]);
  assert.deepEqual(actions.map(action => action.match(/type: A2uiActionType\.(\w+)/)[1]).sort(),
    ['CHANGE', 'CONFIRM', 'REJECT']);
  for (const action of actions) {
    assert.match(action, /surfaceId:\s*this\.surfaceId\s*,/);
    assert.match(action, /componentId:\s*item.node\.id\s*,/);
  }
  assert.match(source, /this\.controller\.press\(this\.surfaceId, item\.node\.id, item\.scope\)/);
  const inputs = [...source.matchAll(/\.onChange\(\(value: (\w+)\) => \{\s*this\.updateInput\(item, value\);/g)];
  // Both single-line and multiline fields preserve the same row. Sliders normalize fractional steps first.
  assert.deepEqual(inputs.map(match => match[1]).sort(), ['boolean', 'string', 'string']);
  assert.match(source, /\.onChange\(\(value: number\) => \{\s*this\.updateInput\(item, this\.sliderValue\(item, value\)\);/);
  assert.match(source, /this\.updateInput\(item, this\.prop\(item, 'value'\) !== true\)/);
  assert.match(source, /if \(this\.prop\(item, 'value'\) !== value\) \{\s*this\.controller\.changeValue\(/);
  const choices = [...source.matchAll(/this\.controller\.selectOption\((.+)\);/g)];
  assert.equal(choices.length, 2);
  for (const match of choices) {
    assert.equal(match[1], 'this.surfaceId, item.node.id, index, item.scope');
  }
  // The clock, date dialog and shared input handler are the three model write paths.
  const writes = [...source.matchAll(/(?:this\.)?controller\.changeValue\((.+)\);/g)].map(m => m[1]);
  assert.equal(writes.length, 3);
  for (const args of writes) {
    assert.match(args,/^(?:this\.surfaceId|id), item\.node\.id, (?:value|picker\.encode\(bounded\)), item\.scope$/);
  }
  assert.match(source,/this\.controller !== controller \|\| id !== this\.surfaceId \|\| version !== controller\.version/);
});

test('A2uiAction type contract requires surfaceId (TypeScript AST, not ArkTS compilation)', () => {
  const ts = getTypeScript();
  const source = fs.readFileSync(path.resolve(__dirname, '..', modelPath), 'utf8');
  const ast = ts.createSourceFile('A2uiMessage.ts', source, ts.ScriptTarget.ES2020, true);
  const action = ast.statements.find(node => ts.isInterfaceDeclaration(node) && node.name.text === 'A2uiAction');
  const surfaceId = action.members.find(member => member.name.getText(ast) === 'surfaceId');
  assert.ok(surfaceId);
  assert.equal(surfaceId.questionToken, undefined);
  assert.equal(surfaceId.type.kind, ts.SyntaxKind.StringKeyword);
});
