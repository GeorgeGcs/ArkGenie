// Google A2UI Basic v1.0. All examples and JSON Schemas are read from a separate checkout.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { loadChatContent } = require('./helpers/chat-content.cjs');
const { createLoader } = require('./helpers/ets-loader.cjs');
const { A2uiClient, ComponentCatalog, A2uiCardStream, A2uiRendererController: Controller, ChatContentParser } = loadChatContent();
const { CardText } = createLoader()('chat-ui/src/main/ets/components/CardText.ets');
const root = process.argv[2];
if (!root) throw new Error('Usage: node tests/verify-basic-v1.cjs <A2UI checkout>');
const dir = path.join(root, 'catalogs/basic/v1/examples');
const files = fs.readdirSync(dir).filter(item => item.endsWith('.json')).sort();
assert.equal(files.length, 43);
let count = 0, instances = 0, buttons = 0, definitions = 0, requested = 0;
const events = [], results = [], catalog = new ComponentCatalog('1.0');
assert.equal(A2uiClient.capabilities(catalog).components.length, 18);

function verifyStream(messages, id) {
  const source = messages.map(m => JSON.stringify(m)).join('\r\n');
  for (const n of [1, 11, 64, 0]) {
    const stream = new A2uiCardStream(catalog), parser = new ChatContentParser(catalog);
    let seed = 3107;
    const step = () => n || 1 + ((seed = (Math.imul(seed,1664525) + 1013904223) >>> 0) % 101);
    let text = '开始\n\n```a2ui\n';
    for (let i = 0, end; i < source.length; i = end) {
      end = i + step();
      stream.feed(source.slice(i, end));
      text += source.slice(i, end);
      assert(!parser.update(text, true).some(p => p.kind === 'card' && p.ready));
    }
    stream.end();
    assert.equal(stream.surfaceId, id);
    assert.equal(stream.controller.roots(id)[0]?.node.id, 'root');
    const parts = parser.update(text + '\n```\n\n结束', false);
    assert.deepEqual(parts.map(p => p.kind), ['markdown', 'card', 'markdown']);
    assert.equal(parts[1].ready, true);
    assert.equal(parts[1].surfaceId, id);
    assert.deepEqual(parts[1].controller.surface(id).data, stream.controller.surface(id).data);
  }
}

for (const file of files) {
  const name = file.slice(0, -5);
  const { messages } = JSON.parse(fs.readFileSync(path.join(dir, file)));
  const c = new Controller(catalog), id = messages[0].createSurface.surfaceId;
  const apply = m => assert.deepEqual(c.applyJson(JSON.stringify(m)), [], name);
  const get = (key, scope = '') => c.resolve(id, key, 'text', scope);
  const change = (key, value) => assert.deepEqual(c.changeValue(id, key, value), [], name);
  for (const message of messages) {
    apply(message);
    count++;
    definitions += (message.updateComponents ?? message.createSurface)?.components?.length ?? 0;
  }
  const surface = c.surface(id);
  assert.equal(surface.version, '1.0');
  assert.equal(c.pending(id), false, name);
  if (surface.sendDataModel) requested++;
  assert.equal(c.modelMessage(), undefined);
  assert.equal(c.roots(id)[0].node.id, 'root');
  verifyStream(messages, id);
  const nodes = [], sent = [];
  function visit(item) {
    nodes.push(item);
    const {node,scope} = item;
    for (const key of node.props.keys()) c.resolve(id, node.id, key, scope);
    if (node.type === 'text') {
      const value = get(node.id,scope);
      if (node.textFormat) assert(value, name + '/' + node.id);
      if (typeof value === 'string') {
        const lines = CardText.parse(value);
        if (/^#{1,6} /.test(value)) assert(lines[0].level > 0, name);
        assert(lines.every(l => l.spans.every(s => !s.image && !s.href)));
      }
    }
    for (const option of node.options ?? []) c.optionLabel(id, option, scope);
    if (node.checks) c.validationError(id, node.id, scope);
    item.children.forEach(visit);
  }
  c.roots(id).forEach(visit);
  instances += nodes.length;
  c.setActionListener(action => {
    if (action.type === 'press') {
      const envelope = A2uiClient.actionMessage(action, 0);
      assert.equal(envelope.version, '1.0');
      sent.push(envelope.action);
      events.push(envelope);
    }
  });
  if (name === 'login-form') {
    assert.equal(c.resolve(id, 'password_field', 'obscured'), true);
    c.press(id, 'login_btn');
    assert(c.validationError(id, 'login_btn', '', true));
    change('email_field', 'test@example.org');
    change('password_field', 'sample-123');
    assert.equal(sent.length, 0);
    c.setModelPolicy(() => true);
    assert.equal(c.modelMessage(), undefined);
  }
  if (name === 'advanced-form-validator') {
    change('email_field', 'not-an-email');
    change('phone_field', '123');
    change('zip_field', '123');
    c.press(id, 'submit_btn');
    assert.equal(sent.length, 0);
    for (const k of ['email_field','phone_field','zip_field']) assert(c.validationError(id,k));
    change('terms_checkbox', true);
    change('email_field', 'test@example.org');
    change('phone_field', '+8613812345678');
    change('zip_field', '12345');
    for (const k of ['email_field','phone_field','zip_field','submit_btn']) assert.equal(c.validationError(id,k),'');
  }
  if (name === 'coffee-order') {
    assert.equal(get('item_price', '/items/0'), 'USD 6.45');
    assert.equal(get('item_price', '/items/1'), 'USD 4.25');
  }
  if (name === 'live-invitation-builder') {
    const input = surface.layout.input('guest_input',''), revision = c.version;
    change('guest_input', '小陈');
    assert.equal(c.version, revision + 1);
    assert(get('invite_guest_name').includes('小陈'));
    change('date_input','2028-02-29T09:20:00Z');
    assert.equal(get('invite_date_text'), 'Tuesday, February 29, 2028 at 9:20 AM');
    assert.equal(surface.layout.input('guest_input',''),input);
    assert.equal(c.resolve(id, 'guest_input', 'value'), '小陈');
  }
  if (name === 'flight-status') assert.equal(get('departure_time'), '10:15 AM');
  if (name === 'step-counter') assert.equal(get('goal_text'), '84% of 10,000.00 goal');
  if (name === 'event-detail') assert.equal(get('time_text'), 'Fri, Dec 19 • 2:00 PM - 3:30 PM');
  if (name === 'incremental-dashboard') assert(nodes.some(n => n.node.id === 'log_template'));
  if (name === 'podcast-episode') assert.equal(c.resolve(id, 'audio_player', 'url'), surface.data.audioUrl);
  for (const button of surface.components.values()) {
    if (button.type !== 'button') continue;
    buttons++;
    const item = nodes.find(n => n.node === button);
    assert(item, name + ' missing ' + button.id);
    const scope = item.scope, before = sent.length;
    const modal = nodes.find(n => n.node.type === 'modal' && n.children[0]?.node.id === button.id);
    if (modal) {
      assert(c.openModal(id, modal.node.id, scope));
      assert.equal(c.modalContent(id).node.id, modal.children[1].node.id);
      c.dismissModal(id);
      assert.equal(c.modalContent(id), undefined);
      assert.equal(sent.length, before);
      continue;
    }
    c.press(id, button.id, scope);
    if (name === 'scaffold-simple-login-form') {
      assert.equal(sent.length, before, 'password-bearing context blocked');
    } else {
      assert.equal(sent.length, before + 1, name + '/' + button.id);
      assert.equal(sent.at(-1).name, button.props.get('action'));
      if (name === 'login-form' && button.id === 'login_btn') assert.deepEqual(sent.at(-1).context, {email:'test@example.org'});
    }
  }
  results.push({name, nodes:nodes.length, events:sent.map(e=>e.name)});
}
assert.equal(count,126);
assert.equal(definitions,577);
assert.equal(buttons,30);
assert.equal(instances,684);
assert.equal(events.length,27);
assert.equal(requested,37);
console.error('1.0 Basic:',files.length,'examples,',count,'messages,',definitions,'definitions,',instances,
  'instances,',buttons,'buttons,',events.length,'outbound events.');
console.log(JSON.stringify({results,events}, null, 2));
