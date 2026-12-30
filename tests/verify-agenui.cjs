// Run against a separate checkout of AGenUI. The upstream fixtures are never copied into the app.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const {loadChatContent} = require('./helpers/chat-content.cjs');
const {A2uiRendererController,A2uiStream} = loadChatContent();

const root = process.argv[2];
if (!root) throw new Error('Usage: node tests/verify-agenui.cjs <AGenUI checkout>');
const samples = path.join(root,'samples/protocols');
const stories = path.join(root,'playground/resource/stories/A2UI Show');
const names = ['Button','Card','CheckBox','ChoicePicker','Column','Divider','Icon','Image',
  'List','Markdown','Modal','Row','Slider','Table','Tabs','Text','TextField'];
let checks = 0;
let actions = 0;

function verify(directory) {
  const files = ['createSurface','updateComponents','updateDataModel']
    .map(name => path.join(directory, name + '.json')).filter(file => fs.existsSync(file));
  const frames = files.map(file => fs.readFileSync(file,'utf8'));
  const text = frames.join('\r\n');
  const id = JSON.parse(fs.readFileSync(path.join(directory,'updateComponents.json'),'utf8')).updateComponents.surfaceId;
  const ctrl = new A2uiRendererController();
  const stream = new A2uiStream(frame => assert.deepEqual(ctrl.applyJson(frame),[],directory));
  for (let i=0;i<text.length;i+=7) stream.feed(text.slice(i,i+7));
  stream.end();
  const [root] = ctrl.roots(id);
  assert.equal(root?.node.id,'root',directory);
  ctrl.setActionListener(action => {
    assert.equal(action.surfaceId,id);
    assert.ok(action.componentId);
    if (action.type!=='change') assert.ok(action.name);
    actions++;
  });
  let count = 0;
  function visit({node,scope,children}) {
    count++;
    for (const name of node.props.keys()) {
      const value = ctrl.resolve(id,node.id,name,scope);
      if (name==='text' && node.props.get('text')?.path) {
        assert.notEqual(value,undefined,directory + ' unbound text ' + node.id + ' ' + scope);
      }
    }
    if (node.type==='button') ctrl.press(id,node.id,scope);
    if (node.type==='modal') {
      assert.equal(ctrl.openModal(id,node.id,scope),true);
      assert.equal(ctrl.modalContent(id),children[1]);
      ctrl.dismissModal(id);
      assert.equal(ctrl.modalContent(id),undefined);
    }
    if (node.options) {
      node.options.forEach(option => assert.ok(ctrl.optionLabel(id,option,scope)));
      assert.deepEqual(ctrl.selectOption(id,node.id,node.options.length-1,scope),[]);
    }
    children.forEach(visit);
  }
  visit(root);
  checks++;
  console.log(path.basename(directory),count,'nodes');
}

for (const name of fs.readdirSync(samples)) {
  const directory=path.join(samples,name);
  if (fs.existsSync(path.join(directory,'updateComponents.json'))) verify(directory);
}
assert.ok(checks>=12,'Expected the public protocol examples');
for (const name of names) verify(path.join(stories,name));
for (const name of ['datamodel_before_components', 'textfield_sync', 'checkbox_sync']) {
  const file = path.join(root,'tests/integration/fixtures/test_fixtures/interaction',name+'.json');
  const {surfaceId,messages,expect} = JSON.parse(fs.readFileSync(file,'utf8'));
  const ctrl = new A2uiRendererController();
  assert.deepEqual(ctrl.applyJson(JSON.stringify(messages)),[]);
  assert.deepEqual([...ctrl.surface(surfaceId).components.keys()],expect.componentIds);
  for (const text of expect.textContent ?? []) {
    assert.ok(ctrl.resolve(surfaceId,text.componentId,'text').includes(text.contains));
  }
  const input = expect.interaction;
  if (input) {
    const changes = input.cases ? input.cases.map(c=>c.toggleTo) : [input.inputValue];
    const values = [];
    ctrl.setActionListener(action => {
      assert.equal(action.surfaceId,surfaceId);
      assert.equal(action.componentId,input.componentId);
      values.push(action.value);
      actions++;
    });
    for (const value of changes) {
      assert.deepEqual(ctrl.changeValue(surfaceId,input.componentId,value),[]);
      assert.equal(ctrl.resolve(surfaceId,input.componentId,'value'),value);
    }
    assert.deepEqual(values,changes);
  }
  checks++;
  console.log(name,expect.componentCount,'nodes');
}
console.log(checks,'samples passed,',actions,'local events');
