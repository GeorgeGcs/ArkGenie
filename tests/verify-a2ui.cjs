// Run the official v0.9 Basic examples from a separate checkout.
// Prints event messages as JSON on stdout for independent schema validation.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const {loadChatContent} = require('./helpers/chat-content.cjs');
const {A2uiRendererController: Controller,A2uiStream,A2uiClient} = loadChatContent();
const root = process.argv[2];
if (!root) throw new Error('Usage: node tests/verify-a2ui.cjs <A2UI checkout>');
const dir = path.join(root,'catalogs/basic/v0_9/examples');
const excluded = new Map([
  ['advanced-form-validator',/Unsupported check function/],
  ['movie-card',/Unsupported v0.9 component on trailer-video/],
  ['native-grid',/Unsupported v0.9 component on grid-container/],
  ['podcast-episode',/Unsupported v0.9 component on audio-player/]
]);
const files = fs.readdirSync(dir).filter(name=>name.endsWith('.json')).sort();
assert.equal(files.length,44,'Expected the pinned v0.9 Basic catalog');
const examples = new Map();
const actions = [];
let instances = 0;
for (const file of files) {
  const name=file.slice(0,-5);
  const {messages} = JSON.parse(fs.readFileSync(path.join(dir,file),'utf8'));
  const c = new Controller();
  if (excluded.has(name)) {
    const errors=c.applyJson(JSON.stringify(messages));
    assert.match(errors.join('\n'),excluded.get(name),name);
    continue;
  }
  const text = messages.map(m=>JSON.stringify(m)).join('\r\n');
  const stream = new A2uiStream(frame => assert.deepEqual(c.applyJson(frame),[],file));
  for (let i=0; i<text.length; i+=11) stream.feed(text.slice(i,i+11));
  stream.end();
  const id = messages.find(m=>m.updateComponents).updateComponents.surfaceId;
  const [tree] = c.roots(id);
  assert.equal(tree?.node.id,'root',file);
  function walk({node,scope,children}) {
    instances++;
    for (const key of node.props.keys()) c.resolve(id,node.id,key,scope);
    if (node.textFormat) assert.ok(c.resolve(id,node.id,'text',scope),file+' '+node.id);
    for(const option of node.options ?? []) c.optionLabel(id,option,scope);
    if(node.checks) c.validationError(id,node.id,scope);
    for(const child of children) walk(child);
  }
  walk(tree);
  c.setActionListener(action => {
    if(action.type==='press') actions.push(A2uiClient.actionMessage(action,0));
  });
  examples.set(name,{c,id,read:(key,scope='')=>c.resolve(id,key,'text',scope)});
}

assert.equal(examples.size,40);
const modal=examples.get('modal');
assert.equal(modal.c.openModal(modal.id,'modal-comp'),true);
assert.equal(modal.c.modalContent(modal.id).node.id,'modal-content');
modal.c.dismissModal(modal.id);
assert.equal(modal.c.modalContent(modal.id),undefined);
assert.equal(actions.length,0);
const {c,id}=examples.get('login-form');
assert.equal(c.resolve(id,'password-field','obscured'),true);
assert.equal(c.validationError(id,'email-field'),'Email is required');
c.press(id,'login-btn');
assert.equal(c.validationError(id,'login-btn','',true),'Please fix errors before signing in');
assert.deepEqual(c.changeValue(id,'email-field','invalid'),[]);
assert.deepEqual(c.changeValue(id,'password-field','short'),[]);
c.press(id,'login-btn');
assert.deepEqual(c.changeValue(id,'email-field','test@example.org'),[]);
c.press(id,'login-btn');
assert.equal(actions.length,0);
assert.deepEqual(c.changeValue(id,'password-field','sample-123'),[]);
c.press(id,'login-btn');
assert.equal(actions.length,1);
assert.deepEqual(actions[0].action.context,{email:'test@example.org'});
assert.equal(actions[0].action.name,'login');
for(const [name,button,expected] of [
  ['login-form','signup-link','signup'],
  ['scaffold-interactive-button','action_button','button_clicked'],
  ['email-compose','send-btn','send']
]) {
  const {c,id}=examples.get(name);
  c.press(id,button);
  assert.equal(actions.at(-1).action.name,expected);
}
assert.equal(actions.length,4);
const coffee=examples.get('coffee-order');
assert.equal(coffee.read('item-price','/items/0'),'USD 6.45');
assert.equal(coffee.read('item-price','/items/1'),'USD 4.25');
assert.equal(examples.get('flight-status').read('departure-time'),'10:15 AM');
assert.equal(examples.get('event-detail').read('time-text'),'Fri, Dec 19 • 2:00 PM - 3:30 PM');
const invite=examples.get('live-invitation-builder');
assert.deepEqual(invite.c.changeValue(invite.id,'date-input','2028-02-29T09:20:00Z'),[]);
assert.equal(invite.read('invite-date-text'),'Tuesday, February 29, 2028 at 9:20 AM');
assert.equal(examples.get('step-counter').read('goal-text'),'84% of 10,000.00 goal');
console.error(examples.size,'examples parsed,',instances,'instances,',excluded.size,
  'known exclusions,',actions.length,'local events');
console.log(JSON.stringify(actions,null,2));
