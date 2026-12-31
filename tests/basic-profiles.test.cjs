const { test } = require('node:test');
const assert = require('node:assert/strict');
const { loadChatContent } = require('./helpers/chat-content.cjs');
const { createLoader } = require('./helpers/ets-loader.cjs');
const { A2uiClient, ComponentCatalog, A2uiCardStream, A2uiRendererController: Controller } = loadChatContent();
const { CardText } = createLoader()('chat-ui/src/main/ets/components/CardText.ets');
const { A2uiBreakpoint } = createLoader()('genui/src/main/ets/model/A2uiAppearance.ets');
const id = 'review';
const body = (version, command, payload = {}) => JSON.stringify({ version, [command]: { surfaceId: id, ...payload } });
const prepare = (version, components, extra = {}, catalog = new ComponentCatalog(version)) => {
  const c = new Controller(catalog), catalogId = c.catalog.profile.catalogId;
  const initial = body(version, 'createSurface', { catalogId, components, ...extra });
  return {
    c, initial, send: (command, payload) => c.applyJson(body(version, command, payload)),
    start: () => c.applyJson(initial), model: () => c.surface(id)?.data
  };
};

for (const version of ['v0.9', 'v0.9.1', '1.0']) {
  const legacy = version === 'v0.9', modern = version === '1.0';
  test(version + ' explicit root merge or replacement and individual writes', () => {
    const { start, send, model, c } = prepare(version);
    assert.deepEqual(start(), []);
    const update = (value, path = '/') => send('updateDataModel', { path, value });
    assert.deepEqual(update({ name: 'guest', draft: { a: 1, b: 2 }, list: ['A', 'B', 'C'] }), []);
    assert.deepEqual(update(8, '/draft/a'), []);
    assert.deepEqual(model().draft, { a: 8, b: 2 });
    assert.deepEqual(update(null, '/draft/a'), []);
    assert.deepEqual(model().draft, modern ? { b: 2 } : { a: null, b: 2 });
    assert.deepEqual(update(1, '/draft/a'), []);
    const omitted = update(undefined, '/draft/a');
    assert.equal(omitted.length === 0, version === 'v0.9.1');
    assert.deepEqual(model().draft, version === 'v0.9.1' ? { b: 2 } : { a: 1, b: 2 });
    if (!legacy) {
      assert.deepEqual(update(modern ? null : undefined, '/list/1'), []);
      assert.deepEqual(model().list, ['A', null, 'C']);
      const n = c.version;
      assert.deepEqual(update(modern ? null : undefined, '/unknown/item'), []);
      assert.equal(c.version, n);
    }
    assert.deepEqual(update({ draft: { a: 2 } }), []);
    assert.deepEqual(model(), legacy ? { name: 'guest', draft: { a: 2, b: 2 }, list: ['A', 'B', 'C'] } : { draft: { a: 2 } });
    if (modern) { assert.deepEqual(update(null), []); assert.deepEqual(model(), {}); }
  });

  test(version + ' creation, duplicate, deletion, and versioned client messages', () => {
    const { start, send, model, c } = prepare(version);
    assert.equal(send('updateDataModel', { value: { a: 1 } }).length === 0, legacy);
    if (!legacy) assert.equal(model(), undefined);
    assert.deepEqual(start(), []);
    assert.deepEqual(send('updateDataModel', { value: { a: 1 } }), []);
    assert.equal(start().length === 0, legacy);
    assert.deepEqual(model(), legacy ? {} : { a: 1 });
    assert.deepEqual(send('deleteSurface'), []);
    assert.equal(model(), undefined);
    assert.deepEqual(start(), []);
    assert.deepEqual(model(), {});
    const capabilities = A2uiClient.capabilities(c.catalog);
    assert.equal(capabilities.version, version);
    const example = A2uiClient.instruction([], c.catalog).split('```a2ui\n')[1].split('\n```')[0];
    const stream = new A2uiCardStream(c.catalog);
    stream.feed(example);
    stream.end();
    assert.equal(stream.controller.resolve('todo', 'root', 'value'), false);
    const event = A2uiClient.actionMessage({
      type: 'press', componentId: 'ok_btn', name: 'accept',
      surfaceId: id, context: { selection: 'demo' }, version
    }, 0);
    assert.equal(event.version, version);
    assert.equal(event.action.timestamp, '1970-01-01T00:00:00.000Z');
    if (!legacy) assert(c.applyJson('{"op":"createSurface","surfaceId":"other"}').length);
  });
}

test('inline creation publishes once, later missing nodes are disabled, invalid graphs roll back', () => {
  const items = [{ id: 'root', component: 'Column', children: ['title', 'more', 'save'] },
  { id: 'title', component: 'Text', text: { '@path': '/name' } },
  { id: 'save', component: 'Button', child: 'title', action: { event: { name: 'save' } } }];
  const { c, start, send, initial } = prepare('1.0', items, { dataModel: { name: 'guest' } });
  assert.deepEqual(start(), []);
  assert.equal(c.version, 1);
  assert.equal(c.resolve(id, 'title', 'text'), 'guest');
  assert(c.pending(id));
  assert.equal(c.roots(id)[0].children[1].node.type, 'pending');
  const stream = new A2uiCardStream(c.catalog);
  stream.feed(initial);
  assert.throws(() => stream.end(), /Incomplete/);
  const events = [];
  c.setActionListener(a => events.push(a));
  c.press(id, 'save');
  assert.equal(events.length, 0);
  assert.deepEqual(send('updateComponents', { components: [{ id: 'more', component: 'Text', text: 'ready' }] }), []);
  assert(!c.pending(id));
  assert.equal(c.resolve(id, 'more', 'text'), 'ready');
  const before = c.version;
  assert(send('updateComponents', { components: [{ id: 'title', component: 'Column', children: ['root'] }] }).length);
  assert.equal(c.version, before);
  assert.equal(c.resolve(id, 'title', 'text'), 'guest');
  c.press(id, 'save');
  assert.equal(events.length, 1);
  const bad = prepare('1.0', [{ id: 'root', component: 'Card', child: 'root' }]);
  assert(bad.start().length);
  assert.equal(bad.c.version, 0);
  assert.equal(bad.model(), undefined);
});

test('1.0 accepts bindings only in expression fields and keeps literal data as supplied', () => {
  const { c, send, model, start } = prepare('1.0', undefined, {
    dataModel: { path: 'plain', call: 'literal', '@checks': 'data' }
  });
  assert.deepEqual(start(), []);
  assert.equal(model().path, 'plain');
  assert.equal(model()['@checks'], 'data');
  for (const text of [{ path: '/plain' }, { call: 'formatString', args: { value: 'oops' } }, { '@path': '/plain', x: true },
  { '@call': 'eval', args: {} }, { '@call': '@index' }, { '@call': 'formatNumber', catalogId: 'remote', args: { value: 4 } }]) {
    assert(send('updateComponents', { components: [{ id: 'root', component: 'Text', text }] }).length, JSON.stringify(text));
  }
  assert(c.applyJson(body('v1.0', 'deleteSurface')).length);
  assert(c.applyJson(body('v0.9', 'deleteSurface')).length);
  assert(prepare('1.0', undefined, { catalogId: 'unregistered' }).start().length);
  assert.deepEqual(send('updateComponents', { components: [{ id: 'root', component: 'Text', text: { '@path': '/path' } }] }), []);
  assert.equal(c.resolve(id, 'root', 'text'), 'plain');
  assert.throws(() => new ComponentCatalog('v1.0'));
});

test('template index and relative paths resolve in their row, context escapes and userMessage survive encoding', () => {
  const items = [{ id: 'root', component: 'List', children: { componentId: 'pick', path: '/items' } },
  {
    id: 'pick', component: 'Button', child: 'label', action: {
      event: {
        name: 'select', userMessage: { '@path': 'name' },
        context: { '@@tag': 'demo', name: { '@path': 'name' }, row: { '@call': '@index', args: { offset: 1 } } }
      }
    }
  },
  { id: 'label', component: 'Text', text: { '@path': 'name' } }];
  const { c, start } = prepare('1.0', items, { dataModel: { items: [{ name: 'A' }, { name: 'B' }] } });
  assert.deepEqual(start(), []);
  let result;
  c.setActionListener(a => { result = A2uiClient.actionMessage(a, 0); });
  c.press(id, 'pick', '/items/1');
  assert.deepEqual(result.action.context, { '@tag': 'demo', name: 'B', row: 2 });
  assert.equal(result.version, '1.0');
  assert.equal(result.action.userMessage, 'B');
});

test('full data sync and local event approval are separate and the host owns each snapshot', () => {
  const items = [
    {
      id: 'root', component: 'Button', child: 'label',
      action: { event: { name: 'save', context: { x: { '@path': '/x' } } } }
    },
    { id: 'label', component: 'Text', text: '**保存**' }
  ];
  const { c, start, model } = prepare('1.0', items, { sendDataModel: true, dataModel: { x: 7 } });
  assert.deepEqual(start(), []);
  assert.equal(c.canSync(id), false);
  assert.equal(c.modelMessage(), undefined);
  c.setModelPolicy(name => name === id);
  const snapshot = c.modelMessage();
  assert.deepEqual(snapshot, { version: '1.0', surfaces: { review: { x: 7 } } });
  snapshot.surfaces.review.x = 9;
  assert.equal(model().x, 7);
  let calls = 0;
  c.setActionListener(() => calls++);
  c.setEventPolicy(() => false);
  c.press(id, 'root');
  assert.equal(calls, 0);
  c.setEventPolicy(a => a.context.x === 7);
  c.press(id, 'root');
  assert.equal(calls, 1);
});

test('1.0 slider uses interval counts and validates actual values', () => {
  const { c, start } = prepare('1.0', [
    { id: 'root', component: 'Slider', min: 10, max: 20, steps: 10, value: { '@path': '/speed' } }
  ], { dataModel: { speed: 12 } });
  assert.deepEqual(start(), []);
  assert(c.changeValue(id, 'root', 12.5).length);
  assert.deepEqual(c.changeValue(id, 'root', 13), []);
  assert.equal(c.resolve(id, 'root', 'value'), 13);
});

test('Basic Text resolves labels without exposing navigation, media, or nested UI', () => {
  const lines = CardText.parse('## 标题\n\n**强调**、*斜体*、~~删除~~和 `code`\n\n- [链接](https://example.org)\n- ![图片](https://img.invalid/x)');
  assert.equal(lines[0].level, 2);
  assert(lines[1].spans.some(s => s.code));
  assert(lines[1].spans.some(s => s.bold));
  assert(lines[1].spans.some(s => s.italic));
  assert(lines[1].spans.some(s => s.strike));
  assert.equal(lines[2].marker, '•');
  assert(lines.every(l => l.spans.every(s => !s.href && !s.image)));
  const raw = '```a2ui\n{}\n```';
  assert.equal(CardText.parse(raw)[0].spans[0].text, raw);
  assert.equal(CardText.parse('# 确认', true)[0].level, 0);
  assert.deepEqual([319, 320, 600, 840, 1440].map(A2uiBreakpoint.resolve), ['xs', 'sm', 'md', 'lg', 'xl']);
  assert(A2uiBreakpoint.stack(300, 3, true));
  assert(!A2uiBreakpoint.stack(300, 3, false));
});

test('literal event objects never turn their path or call properties into expressions', () => {
  const context = {
    literal: { path: '/token' },
    custom: {
      call: 'formatDate', '@@path': 'value', '@@type': 'text',
      options: [{ '@path': '/id' }, { '@call': 'formatString', args: { value: 'ID $' + '{/id}' } }]
    }
  };
  const button = { id: 'root', component: 'Button', child: 'title', action: { event: { name: 'select', context } } };
  const { start, c, send } = prepare('1.0', [button, { id: 'title', component: 'Text', text: 'Open' }], {
    dataModel: { id: 3, token: 'hidden' }
  });
  const events = [];
  assert.deepEqual(start(), []);
  c.setActionListener(a => events.push(a));
  c.press(id, 'root');
  assert.deepEqual(events[0].context, {
    literal: { path: '/token' }, custom: { call: 'formatDate', '@path': 'value', '@type': 'text', options: [3, 'ID 3'] }
  });
  assert.equal(JSON.stringify(events[0]).includes('hidden'), false);
  context.custom['@unexpected'] = 'x';
  assert(send('updateComponents', { components: [button] }).length);
  assert(send('updateComponents', { components: [{ id: 'title', component: 'Text', text: 'a', style: 'red' }] }).length);
  assert(send('updateComponents', { components: [{ id: 'title', component: 'Text', text: 'a', variant: 'h1' }] }).length);
  assert.equal(c.resolve(id, 'title', 'text'), 'Open');
});

test('a password cannot leak through a nested context, a formatted label, an edit event or a snapshot', () => {
  const button = { id: 'go', component: 'Button', child: 'title', action: { event: { name: 'next' } } };
  const { start, c, send } = prepare('1.0', [
    { id: 'root', component: 'Column', children: ['pwd', 'go'] },
    { id: 'pwd', component: 'TextField', label: 'Password', variant: 'obscured', value: { '@path': '/form/value' } },
    button, { id: 'title', component: 'Text', text: 'Next' }
  ], { sendDataModel: true, dataModel: { form: { value: '' } } });
  assert.deepEqual(start(), []);
  c.setModelPolicy(() => true);
  const events = [];
  c.setActionListener(e => events.push(e));
  assert.deepEqual(c.changeValue(id, 'pwd', 'fake-data-only'), []);
  assert.equal(events[0].type, 'change');
  assert.equal(events[0].value, undefined);
  assert.equal(c.modelMessage(), undefined);
  for (const event of [
    { context: { nested: [{ copy: { '@path': '/form' } }] } },
    { context: { result: { '@call': 'formatString', args: { value: 'value=$' + '{/form/value}' } } } },
    { userMessage: { '@call': 'formatString', args: { value: 'value=$' + '{/form/value}' } } }
  ]) {
    button.action.event = { name: 'next', ...event };
    assert.deepEqual(send('updateComponents', { components: [button] }), []);
    c.press(id, 'go');
    assert.equal(events.length, 1);
  }
  assert.equal(JSON.stringify(events).includes('fake-data-only'), false);
});

test('an unchanged component snapshot and unrelated deltas preserve the selected tab and open dialog', () => {
  const components = [
    { id: 'root', component: 'Column', children: ['name', 'tabs', 'dialog'] },
    { id: 'tabs', component: 'Tabs', tabs: [{ title: 'Day', child: 'day' }, { title: 'Night', child: 'night' }] },
    { id: 'day', component: 'Text', text: 'Day' }, { id: 'night', component: 'Text', text: 'Night' },
    { id: 'name', component: 'Text', text: { '@path': '/name' } },
    { id: 'dialog', component: 'Modal', trigger: 'open', content: 'summary' },
    { id: 'summary', component: 'Text', text: 'Preview' },
    {
      id: 'open', component: 'Button', child: 'label', action: { event: { name: 'preview' } },
      '@checks': [{ condition: { '@path': '/ready' } }]
    },
    { id: 'label', component: 'Text', text: 'Open' }
  ];
  const { start, c, send } = prepare('1.0', components, { dataModel: { name: 'Guest', ready: false } });
  assert.deepEqual(start(), []);
  assert.equal(c.buttonEnabled(id, 'open'), false);
  assert.deepEqual(send('updateDataModel', { path: '/ready', value: true }), []);
  assert.equal(c.buttonEnabled(id, 'open'), true);
  assert.deepEqual(c.selectOption(id, 'tabs', 1), []);
  assert.equal(c.openModal(id, 'dialog'), true);
  const before = c.version, modal = c.modalContent(id);
  assert.deepEqual(send('updateComponents', { components }), []);
  assert.deepEqual(send('updateDataModel', { path: '/ready', value: true }), []);
  assert.equal(c.version, before);
  assert.deepEqual(send('updateDataModel', { path: '/name', value: 'Lin' }), []);
  assert.deepEqual(send('updateComponents', { components: [{ id: 'name', component: 'Text', text: 'Visitor' }] }), []);
  assert.equal(c.modalContent(id), modal);
  assert.equal(c.resolve(id, 'tabs', 'value'), 1);
  assert.deepEqual(send('updateComponents', { components: [{ id: 'summary', component: 'Text', text: 'Other' }] }), []);
  assert.equal(c.modalContent(id), undefined);
});

test('bad literals, accessibility and enum values never replace a valid component', () => {
  const { c, start, send } = prepare('1.0', [{
    id: 'root', component: 'Text', text: 'Welcome',
    '@accessibility': { label: 'Start', description: { '@path': '/help' } }
  }], { dataModel: { help: 'Say hello' } });
  assert.deepEqual(start(), []);
  const before = c.roots(id)[0];
  assert.deepEqual(before.node.style.accessibilityDescription, { '@path': '/help' });
  for (const patch of [
    { component: 'Text', text: 3 }, { component: 'Text', text: ['x'] }, { component: 'Text', text: '', variant: 'h2' },
    { component: 'Text', text: 'Body', '@accessibility': { description: 3 } },
    { component: 'CheckBox', label: 'Remember me', value: 'true' },
    { component: 'Row', children: [], align: 'sideways' },
    { component: 'Image', url: 'https://example.org/1', fit: 'horizontal' },
    { component: 'Slider', value: '2', max: 10 },
    { component: 'TextField', value: '', label: 'Name', placeholder: false },
    { component: 'Button', child: 'caption', action: { event: { name: 'pick', userMessage: 1 } } }
  ]) {
    assert(send('updateComponents', { components: [{ id: 'root', ...patch }] }).length, JSON.stringify(patch));
    assert.equal(c.roots(id)[0], before);
  }
  assert.equal(c.version, 1);
  assert.equal(A2uiBreakpoint.stack(320, 2, false, true), true);
  assert.equal(A2uiBreakpoint.stack(600, 2, false, true), false);
  assert.equal(A2uiBreakpoint.stack(840, 3, false, true), false);
});

test('boolean and structured validation results update a button and use the path message first', () => {
  const { start, c, send } = prepare('1.0', [
    {
      id: 'root', component: 'Button', child: 'label', action: { event: { name: 'save' } },
      '@checks': [{ condition: { '@path': '/result' }, message: 'Check again' }]
    },
    { id: 'label', component: 'Text', text: 'Save' }
  ]);
  assert.deepEqual(start(), []);
  assert.equal(c.buttonEnabled(id, 'root'), false);
  for (const [v, m] of [[{ valid: false, message: 'Already booked' }, 'Already booked'], [{ valid: true }, ''],
  [false, 'Check again'], [true, ''], [{ valid: 'true' }, 'Check again']]) {
    assert.deepEqual(send('updateDataModel', { path: '/result', value: v }), []);
    assert.equal(c.validationError(id, 'root'), m);
    assert.equal(c.buttonEnabled(id, 'root'), !m);
  }
});

test('an outer button cannot send a list password, including after the editor is removed', () => {
  const root = { id: 'root', component: 'Column', children: ['rows', 'submit'] };
  const button = {
    id: 'submit', component: 'Button', child: 'label',
    action: { event: { name: 'save', context: { credentials: { '@path': '/users' } } } }
  };
  const field = { id: 'pwd', component: 'TextField', label: 'Secret', variant: 'obscured', value: { '@path': 'secret' } };
  const { start, c, send } = prepare('1.0', [root, button, field,
    { id: 'rows', component: 'List', children: { componentId: 'pwd', path: '/users' } },
    { id: 'label', component: 'Text', text: 'Save' }], { sendDataModel: true, dataModel: { users: [{}, {}] } });
  assert.deepEqual(start(), []);
  const sent = [];
  c.setActionListener(a => sent.push(a));
  c.setModelPolicy(() => true);
  c.press(id, 'submit');
  assert.equal(sent.length, 0);
  assert.deepEqual(c.changeValue(id, 'pwd', 'test-entry', '/users/1'), []);
  assert.equal(sent[0].value, undefined);
  c.press(id, 'submit');
  assert.equal(sent.length, 1);
  assert.deepEqual(send('updateComponents', { components: [{ id: 'pwd', component: 'Text', text: 'Accepted' }] }), []);
  assert.equal(c.modelMessage(), undefined);
  c.press(id, 'submit');
  assert.equal(sent.length, 1);
  assert.deepEqual(send('deleteSurface'), []);
  assert.deepEqual(send('createSurface', {
    components: [{ id: 'root', component: 'Text', text: 'New' }],
    sendDataModel: true, dataModel: { public: true }
  }), []);
  assert.deepEqual(c.modelMessage().surfaces[id], { public: true });
});

test('Basic choices default to check controls, preserve indices when filtered and support chips', () => {
  const options = [
    { value: 'train', label: '高铁' },
    { value: 'bike', label: { '@path': '/bikeLabel' } },
    { value: 'bus', label: 'Bus' }
  ];
  const item = {
    id: 'root', component: 'ChoicePicker', variant: 'multipleSelection',
    value: { '@path': '/modes' }, options, filterable: true
  };
  const { start, c, send, model } = prepare('1.0', [item], { dataModel: { bikeLabel: '单车', modes: ['train'] } });
  assert.deepEqual(start(), []);
  const root = c.roots(id)[0];
  assert.equal(root.node.style.choiceStyle, 'checkbox');
  assert.equal(root.node.style.filterable, true);
  assert.equal(c.optionLabel(id, root.node.options[1], ''), '单车');
  assert.deepEqual(c.selectOption(id, 'root', 1), []);
  assert.deepEqual(model().modes, ['train', 'bike']);
  assert.deepEqual(send('updateComponents', { components: [{ ...item, displayStyle: 'chips' }] }), []);
  assert.equal(c.roots(id)[0].node.style.choiceStyle, 'chips');
  assert.deepEqual(c.selectOption(id, 'root', 1), []);
  assert.deepEqual(model().modes, ['train']);
});

test('a fenced form stays read-only until stream end, including data export and custom events', async () => {
  const { initial, c } = prepare('1.0', [
    { id: 'root', component: 'Column', children: ['field', 'save'] },
    { id: 'field', component: 'TextField', label: 'Name', value: { '@path': '/name' } },
    { id: 'save', component: 'Button', child: 'caption', action: { event: { name: 'save' } } },
    { id: 'caption', component: 'Text', text: 'Save' }
  ], { sendDataModel: true, dataModel: { name: 'guest' } });
  const stream = new A2uiCardStream(c.catalog), ctrl = stream.controller, events = [];
  ctrl.setActionListener(a => events.push(a));
  ctrl.setModelPolicy(() => true);
  stream.feed(initial);
  assert(ctrl.pending(id));
  assert.equal(ctrl.modelMessage(), undefined);
  assert(ctrl.changeValue(id, 'field', 'another').length);
  ctrl.emitAction({ surfaceId: id, componentId: 'test', type: 'change' });
  ctrl.press(id, 'save');
  assert.equal(events.length, 0);
  assert.throws(() => stream.feed(']'));
  assert.throws(() => stream.end());
  assert(ctrl.pending(id));
  const valid = new A2uiCardStream(c.catalog);
  valid.feed(initial);
  valid.end();
  const next = valid.controller;
  assert.equal(next.pending(id), false);
  next.setActionListener(a => events.push(a));
  next.press(id, 'save');
  assert.equal(events.length, 1);
  assert.equal(await next.submit(events[0], async () => ({ name: 'guest' })), 'applied');
  assert(!next.isSubmitting(id));
  assert.equal(await next.submit(events[0], async () => ({ name: 'again' })), 'stale');
});
