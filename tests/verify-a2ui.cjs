// Run the official v0.9 Basic examples from a separate checkout.
// Prints event messages as JSON on stdout for independent schema validation.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const {createLoader} = require('./helpers/ets-loader.cjs');
const {loadChatContent} = require('./helpers/chat-content.cjs');
const api = loadChatContent();
const {A2uiRendererController: Controller,A2uiStream,A2uiClient,A2uiCardStream,ChatContentParser,ComponentCatalog} = api;
const {CardPreview} = createLoader({mocks:{'@arkgenie/genui':api,'./DemoReplies':{DemoReplies:api.DemoReplies}}})
  ('entry/src/main/ets/config/CardPreview.ets');
const root = process.argv[2];
if (!root) throw new Error('Usage: node tests/verify-a2ui.cjs <A2UI checkout>');
const dir = path.join(root,'catalogs/basic/v0_9/examples');
const extended = new ComponentCatalog();
extended.registerGrid();
extended.registerSlider();
const basic = A2uiClient.capabilities().components.filter(name=>!['Table','Markdown'].includes(name));
assert.equal(new Set(basic).size,18);

function verifyStreams(file, messages, id, catalog) {
  const lines = messages.map(m=>JSON.stringify(m)).join('\r\n');
  const prefix = '开始\n\n~~~a2ui\n';
  const body = prefix+lines+'\n~~~\n\n结束';
  const close = body.lastIndexOf('~~~')+4;
  const expected = ['markdown','card','markdown'];
  for (const n of [1,11,64,0]) {
    let seed = 0x123abcd;
    const step = () => n || 1 + ((seed=(Math.imul(seed,1664525)+1013904223)>>>0)%101);
    const card = new A2uiCardStream(catalog);
    const mixed = new ChatContentParser(catalog);
    for (let i=0,j;i<lines.length;i=j) {
      j = i+step();
      card.feed(lines.slice(i,j));
    }
    card.end();
    assert.equal(card.surfaceId,id,file);
    assert.equal(card.controller.roots(id)[0]?.node.id,'root',file);
    for(let i=step();i<body.length;i+=step()) {
      const parts = mixed.update(body.slice(0,i),true);
      if (i<close) assert.ok(!parts.some(p=>p.kind==='card' && p.ready),file+' enabled early '+i);
    }
    const parts=mixed.update(body,false);
    assert.deepEqual(parts.map(p=>p.kind),expected,file+' step '+n);
    assert.equal(parts[1].surfaceId,id,file);
    assert.equal(parts[1].ready,true,file);
    assert.equal(parts[0].text+parts[2].text,'开始\n\n\n结束',file);
  }
  const preview = new CardPreview();
  assert.ok(preview.render(lines, catalog ?? new ComponentCatalog()),file+' '+preview.error);
  assert.equal(preview.surfaceId,id,file);
  preview.detach();
  const source = JSON.stringify(messages);
  const direct = new ChatContentParser(catalog);
  assert.equal(direct.update(source,true,true)[0].ready,false,file);
  assert.equal(direct.update(source,false,true)[0].kind,'card',file);
}
const files = fs.readdirSync(dir).filter(name=>name.endsWith('.json')).sort();
assert.equal(files.length,44,'Expected the pinned v0.9 Basic catalog');
const examples = new Map();
const actions = [];
let instances = 0;
for (const file of files) {
  const name=file.slice(0,-5);
  const {messages} = JSON.parse(fs.readFileSync(path.join(dir,file),'utf8'));
  const catalog = name==='native-grid' ? extended : undefined;
  if (catalog) {
    const errors=new Controller().applyJson(JSON.stringify(messages));
    assert.match(errors.join('\n'),/Unsupported v0.9 component on grid-container/);
  }
  const c = new Controller(catalog);
  const extendedView = new Controller(extended);
  assert.deepEqual(extendedView.applyJson(JSON.stringify(messages)),[],file);
  const text = messages.map(m=>JSON.stringify(m)).join('\r\n');
  const stream = new A2uiStream(frame => assert.deepEqual(c.applyJson(frame),[],file));
  for (let i=0; i<text.length; i+=11) stream.feed(text.slice(i,i+11));
  stream.end();
  const id = messages.find(m=>m.updateComponents).updateComponents.surfaceId;
  assert.equal(extendedView.roots(id)[0]?.node.id,'root',file);
  verifyStreams(file,messages,id,catalog);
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

assert.equal(examples.size,44);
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
// Interaction cases adapted from the Lit A2UI Explorer v0.9 tests (Apache-2.0).
const form=examples.get('advanced-form-validator');
assert.match(form.read('welcome-text'), /December/);
const change=(field,v)=>assert.deepEqual(form.c.changeValue(form.id,field,v),[]);
const error=field=>form.c.validationError(form.id,field);
change('email-field','invalid-email');
change('phone-field','123');
change('zip-field','1111');
assert.equal(error('email-field'),'Invalid email format');
assert.equal(error('phone-field'),'Invalid phone format');
assert.equal(error('zip-field'),'Must be exactly 5 digits');
form.c.press(form.id,'submit-btn');
assert.equal(actions.length,4);
change('terms-checkbox',true);
assert.equal(error('submit-btn'),'','button checks presence only');
change('phone-field','');
change('email-field','');
assert.ok(error('submit-btn'));
change('email-field','test@example.org');
change('phone-field','+8613812345678');
change('zip-field','12345');
for (const field of ['email-field','phone-field','zip-field','submit-btn']) assert.equal(error(field),'');
form.c.press(form.id,'submit-btn');
assert.equal(actions.at(-1).action.name,'register');
assert.deepEqual(actions.at(-1).action.context,
  {data:{email:'test@example.org',phone:'+8613812345678',zip:'12345',agree:true}});

const movie=examples.get('movie-card');
const layout=movie.c.surface(movie.id).layout;
const dialog=layout.modal('trailer-modal','');
assert.ok(dialog.sharedTrigger);
const visible=[];
function visit(item) {
  if(item.node.type==='modal' && item.sharedTrigger)return;
  if(item.node.type==='button')visible.push(item);
  item.children.forEach(visit);
}
movie.c.roots(movie.id).forEach(visit);
assert.equal(visible.length,1);
assert.equal(visible[0].opensModal,dialog.node.id);
assert.equal(movie.c.openModal(movie.id,visible[0].opensModal),true);
assert.equal(movie.c.modalContent(movie.id).node.id,'trailer-video');
assert.equal(movie.c.resolve(movie.id,'trailer-video','url'),movie.c.surface(movie.id).data.trailerUrl);
movie.c.dismissModal(movie.id);
assert.equal(movie.c.modalContent(movie.id),undefined);
const podcast=examples.get('podcast-episode');
assert.equal(podcast.read('date'),'Dec 15, 2024');
assert.equal(podcast.c.resolve(podcast.id,'audio-player','url'),podcast.c.surface(podcast.id).data.audioUrl);
assert.equal(podcast.c.resolve(podcast.id,'audio-player','description'),podcast.read('episode-title'));
assert.equal(actions.length,5);
const grid=examples.get('native-grid');
assert.deepEqual(grid.c.changeValue(grid.id,'child-nested-native-slider',80),[]);
assert.match(grid.read('card-status'),/Contrast: 80%/);
assert.deepEqual(grid.c.changeValue(grid.id,'child-native-slider-1',75),[]);
assert.match(grid.read('card-status'),/Vol: 75%/);
grid.c.press(grid.id,'action-btn');
assert.equal(actions.at(-1).action.name,'grid_button_clicked');
assert.deepEqual(actions.at(-1).action.context,{vol:75,bright:30});
assert.equal(actions.length,6);
console.error('43/43 Basic, 44/44 with registered extensions,',instances,'instances,',
  actions.length,'events. JSON, JSONL, mixed Markdown at 1/11/64/random chunk sizes.');
console.log(JSON.stringify(actions,null,2));
