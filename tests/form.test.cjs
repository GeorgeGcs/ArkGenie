const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {loadChatContent} = require('./helpers/chat-content.cjs');
const {A2uiRendererController: Controller, A2uiClient: Client, DemoReplies, ChatContentParser} = loadChatContent();
const read = name => fs.readFileSync(path.join(__dirname,'../entry/src/main/resources/rawfile/cards',name+'.json'),'utf8');
const demo = new DemoReplies(...['packing','train','route','signup'].map(read));
const reply = content => demo.reply({messages:[{role:'user',content}]});
const bind = path => ({path});
const call = (call,args) => ({call,args});
const check = (condition,message='invalid') => ({condition,message});
const submit = (condition,ctx={}) => ({
  id:'send',component:'Button',text:'提交',checks:[check(condition)],action:{event:{name:'send',context:ctx}}
});
const components = (...nodes) => ({version:'v0.9',updateComponents:{surfaceId:'s',components:nodes}});
const data = value => ({version:'v0.9',updateDataModel:{surfaceId:'s',value}});
const apply = (c,...messages) => c.applyJson(JSON.stringify(messages));
const mount = (...messages) => {
  const c = new Controller(), events = [];
  assert.deepEqual(apply(c,...messages),[]);
  c.setActionListener(a => events.push(a));
  return {c,events};
};

test('streamed sign-up checks run on submit, re-evaluate after edits and never send the whole model', () => {
  const parser = new ChatContentParser();
  const text = reply('活动报名');
  for (let n=1; n<text.length; n+=17) parser.update(text.slice(0,n),true);
  const [card] = parser.update(text,false);
  assert.ok(card.ready);
  const c = card.controller, events = [];
  c.setActionListener(action => {
    if (action.type==='press') events.push(Client.actionMessage(action,0));
    DemoReplies.handle('m',action,c);
  });
  const message = () => c.validationError('signup','submit','',true);
  const press = () => c.press('signup','submit');
  assert.equal(message(),'');
  press();
  assert.match(message(),/昵称/);
  assert.deepEqual(c.changeValue('signup','nickname','林'),[]);
  assert.match(c.validationError('signup','nickname','',true),/字符/);
  assert.deepEqual(c.changeValue('signup','nickname','林🌿'),[]);
  assert.equal(c.validationError('signup','nickname','',true),'');
  assert.match(message(),/勾选/);
  press();
  assert.deepEqual(events,[]);
  assert.deepEqual(c.selectOption('signup','time',1),[]);
  assert.deepEqual(c.changeValue('signup','agreed',true),[]);
  assert.equal(message(),'');
  press();
  assert.deepEqual(events,[{version:'v0.9',action:{
    name:'hike.signup',surfaceId:'signup',sourceComponentId:'submit',
    timestamp:'1970-01-01T00:00:00.000Z',context:{name:'林🌿',slot:'afternoon',agreed:true}
  }}]);
  assert.equal(c.resolve('signup','status','text'),'已确认 · 林🌿 · 下午 14:00');
  c.changeValue('signup','nickname','new');
  assert.doesNotMatch(c.resolve('signup','status','text'),/已确认/);
  DemoReplies.handle('m',{type:'press',surfaceId:'signup',componentId:'wrong',name:'hike.signup',
    context:{name:'Lin',slot:'morning',agreed:true}},c);
  assert.doesNotMatch(c.resolve('signup','status','text'),/已确认/);
});

test('nested template children scope validation and touch state to the current instance', () => {
  const {c,events} = mount(components(
    {id:'root',component:'List',children:{path:'/groups',componentId:'group'}},
    {id:'group',component:'List',children:{path:'people',componentId:'person'}},
    {id:'person',component:'Column',children:['email','send']},
    {id:'email',component:'TextField',value:bind('email'),checks:[check(call('email'))]},
    submit(call('and',{values:[
      call('email',{value:bind('./email')}),call('or',{values:[bind('../../active'),bind('/override')]})
    ]}),{email:bind('email')})
  ),data({groups:[{active:true,people:[{email:'a@example.org'},{email:''}]},
    {active:false,people:[{email:'b@example.org'}]}],override:false}));
  const first='/groups/0/people/0', second='/groups/0/people/1', other='/groups/1/people/0';
  c.press('s','send',second);
  assert.equal(c.validationError('s','send',second,true),'invalid');
  assert.equal(c.validationError('s','send',other,true),'');
  c.press('s','send',first);
  c.press('s','send',other);
  c.press('s','send','/groups/0/people/9');
  assert.equal(events.length,1);
  assert.equal(events[0].scope,first);
  assert.deepEqual(events[0].context,{email:'a@example.org'});
  assert.deepEqual(c.changeValue('s','email','xx..a@bad.org',second),[]);
  assert.equal(c.validationError('s','email',second,true),'invalid');
  assert.equal(c.validationError('s','email',first,true),'');
  c.changeValue('s','email','test+tag@sub.example.org',second);
  c.press('s','send',second);
  assert.deepEqual(events.at(-1).context,{email:'test+tag@sub.example.org'});
  assert.equal(c.resolve('s','email','value',first),'a@example.org');
});

test('numeric, required, email, length and obscured fields have predictable bounds', () => {
  const {c} = mount(components({id:'root',component:'Column',children:['num','word','mail','terms']},
    {id:'num',component:'TextField',value:bind('/num'),checks:[
      check(call('required'),'required'),check(call('numeric',{min:0,max:10}),'range')]},
    {id:'word',component:'TextField',variant:'obscured',value:bind('/word'),
      checks:[check(call('length',{min:2,max:2}))]},
    {id:'mail',component:'TextField',value:'',checks:[check(call('email'))]},
    {id:'terms',component:'CheckBox',value:false,checks:[check(call('required'))]}
  ),data({num:'',word:'🌿'}));
  assert.equal(c.resolve('s','word','obscured'),true);
  assert.equal(c.validationError('s','terms'),'');
  assert.equal(c.validationError('s','num'),'required');
  for (const [v,msg] of [['0',''],['10',''],['+1e1',''],['.1',''],['-1','range'],['10.01','range'],
    ['NaN','range'],['0x1','range'],['1e2000','range'],['  ','range']]) {
    assert.deepEqual(c.changeValue('s','num',v),[]);
    assert.equal(c.validationError('s','num'),msg,v);
  }
  for (const v of ['.abc@test.org','a@@ex.org','a@-ex.org','a@ex','a@ex..org','a'.repeat(65)+'@ex.org']) {
    c.changeValue('s','mail',v);
    assert.equal(c.validationError('s','mail'),'invalid',v);
  }
  assert.equal(c.validationError('s','word'),'invalid');
  c.changeValue('s','word','🌿a');
  assert.equal(c.validationError('s','word'),'');
  c.changeValue('s','word','🌿ab');
  assert.equal(c.validationError('s','word'),'invalid');
});

test('missing booleans cannot pass through negation, disabled buttons stay inert', () => {
  const {c,events} = mount(components({...submit(call('not',{value:bind('/locked')})),id:'root',enabled:bind('/enabled')}),
    data({enabled:true}));
  c.press('s','root');
  assert.equal(events.length,0);
  assert.deepEqual(apply(c,data({enabled:false,locked:false})),[]);
  c.press('s','root');
  assert.equal(events.length,0);
  assert.deepEqual(apply(c,data({enabled:true})),[]);
  c.press('s','root');
  assert.equal(events.length,1);
});

test('invalid validators are rejected before replacing an existing component', () => {
  const {c} = mount(components({id:'root',component:'Text',text:'keep'}));
  let deep=true;
  for(let i=0;i<8;i++) deep=call('not',{value:deep});
  const many = call('and',{values:Array(16).fill(call('or',{values:Array(5).fill(true)}))});
  for (const condition of [deep,many,bind('/__proto__'),bind('/bad~escape'),call('runScript',{}),
    call('and',{values:[]}),call('or',{values:Array(17).fill(true)}),call('required'),
    call('email',{value:bind('/x'),min:1}),call('length',{value:'abc',mni:5}),
    call('numeric',{value:0,min:2,max:1}),call('length',{value:'abc',max:-1}),
    call('not',{value:true,extra:1}),{...call('email',{value:bind('/x')}),returnType:'string'}]) {
    assert.ok(apply(c,components({...submit(condition),id:'root'})).length,JSON.stringify(condition));
  }
  for(const checks of [Array(17).fill(check(true)),[check(true,' ')],[check(true,'x'.repeat(257))],true]) {
    assert.ok(apply(c,components({...submit(true),id:'root',checks})).length);
  }
  assert.equal(c.resolve('s','root','text'),'keep');
});

test('action serialization snapshots event context and refuses changes or function requests', () => {
  const event={type:'press',name:'test',surfaceId:'s',componentId:'ok',context:{item:{id:1}}};
  const encoded=Client.actionMessage(event,0);
  event.context.item.id=2;
  assert.deepEqual(encoded.action.context,{item:{id:1}});
  for(const arg of [{type:'change'},{type:'functionRequest'},{name:' '},{name:'bad\nname'},
    {componentId:''},{context:[]},{context:{x:Infinity}}]) {
    assert.throws(()=>Client.actionMessage({...event,...arg}));
  }
  for(const time of [-1,NaN,Infinity,1e18]) assert.throws(()=>Client.actionMessage(event,time));
});

test('catalog instructions use supported names and emit a parseable example', () => {
  const caps=Client.capabilities();
  assert.equal(caps.components.length,17);
  caps.components.length=0;
  assert.ok(Client.capabilities().components.includes('Button'));
  const readOnly=Client.instruction();
  assert.doesNotMatch(readOnly,/Button/);
  const prompt=Client.instruction(['hike.signup']);
  assert.match(prompt,/hike\.signup/);
  const card = new ChatContentParser().update(prompt,false).find(p=>p.kind==='card');
  assert.ok(card.ready);
  assert.equal(card.controller.resolve('todo','root','value'),false);
  for(const events of [['a\nb'],['a b'],['9'],['a'.repeat(65)],Array(33).fill('ok')]) {
    assert.throws(()=>Client.instruction(events));
  }
  const parts=new ChatContentParser().update(reply('双卡片'),false).filter(p=>p.ready);
  assert.deepEqual(parts.map(p=>p.surfaceId),['packing','train']);
});
