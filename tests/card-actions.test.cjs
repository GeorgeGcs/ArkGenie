const {test} = require('node:test');
const assert = require('node:assert/strict');
const {createLoader} = require('./helpers/ets-loader.cjs');
const {loadChatContent} = require('./helpers/chat-content.cjs');
const api = loadChatContent();
const {A2uiRendererController: Controller, A2uiClient, ComponentCatalog, ChatContentParser} = api;

const components = (nodes, surfaceId = 's') =>
  ({version:'v0.9',updateComponents:{surfaceId,components:nodes}});
const data = (value, surfaceId = 's') => ({version:'v0.9',updateDataModel:{surfaceId,value}});
const apply = (controller,...messages) => controller.applyJson(JSON.stringify(messages));
const modal = {id:'root',component:'Modal',trigger:'show',content:'send'};
const show = {id:'show',component:'Button',text:'Open',action:{event:{name:'open'}}};
const send = {id:'send',component:'Button',text:'Save',
  action:{event:{name:'save',context:{value:{path:'/value'}}}}};
const form = components([modal,show,send]);
function setup() {
  const c = new Controller();
  assert.deepEqual(apply(c,form,data({value:'Lin'})),[]);
  const events = [];
  c.setActionListener(event => events.push(event));
  assert.equal(c.openModal('s','root'),true);
  c.press('s','send');
  assert.equal(events.length,1);
  return {c,events,event:events[0]};
}

test('modal waits for both references, respects checks, opens only once and detaches on replacement',()=>{
  const c = new Controller();
  const events = [];
  c.setActionListener(action => events.push(action));
  assert.deepEqual(apply(c,components([modal,send])),[]);
  assert.equal(c.openModal('s','root'),false);
  const checks = [{condition:{call:'required',args:{value:{path:'/value'}}},message:'Required'}];
  assert.deepEqual(apply(c,components([{...show,checks,enabled:{path:'/enabled'}}])),[]);
  assert.equal(c.openModal('s','root'),false);
  assert.deepEqual(apply(c,data({enabled:true})),[]);
  assert.equal(c.openModal('s','root'),false);
  assert.equal(c.validationError('s','show','',true),'Required');
  assert.deepEqual(apply(c,data({value:'yes'})),[]);
  assert.equal(c.openModal('s','root'),true);
  assert.equal(c.openModal('s','root'),false);
  assert.equal(c.modalContent('s').node.id,'send');
  assert.deepEqual(events,[]);
  assert.ok(apply(c,components([{...modal,content:'root'}])).length);
  assert.equal(c.modalContent('s').node.id,'send');
  assert.deepEqual(apply(c,components([show])),[]);
  assert.equal(c.modalContent('s'),undefined);
  for(const invalid of [{trigger:''},{trigger:'send'},{content:undefined},{child:'x'},{children:['x']}]) {
    assert.ok(apply(c,components([{...modal,...invalid}])).length);
  }
});

test('modal list rows preserve scope and lose their dialog when the bound row is replaced',()=>{
  const c = new Controller();
  const list = {id:'root',component:'List',children:{componentId:'item',path:'/rows'}};
  assert.deepEqual(apply(c,components([list,{...modal,id:'item'},
    {id:'show',component:'Text',text:'Open'}, {id:'send',component:'Text',text:{path:'value'}}]),
    data({rows:[{value:'one'},{value:'two'}]})),[]);
  assert.equal(c.openModal('s','item','/rows/2'),false);
  assert.equal(c.openModal('s','item','/rows/1'),true);
  const content = c.modalContent('s');
  assert.equal(c.resolve('s',content.node.id,'text',content.scope),'two');
  assert.deepEqual(apply(c,data({rows:[{value:'a'},{value:'b'}]})),[]);
  assert.equal(c.modalContent('s'),undefined);
});

test('submissions take a snapshot, block double presses and patch only the source surface',async()=>{
  const {c,events,event} = setup();
  assert.deepEqual(apply(c,components([modal,show,send],'other')),[]);
  let finish;
  let sent;
  const pending = c.submit(event,message=>{
    sent=message;
    return new Promise(resolve=>{finish=resolve;});
  });
  assert.equal(c.isSubmitting('s'),true);
  assert.equal(c.isSubmitting('s','send'),true);
  assert.equal(c.isSubmitting('s','show'),false);
  event.context.value='changed';
  assert.equal(sent.action.context.value,'Lin');
  assert.equal(sent.action.sourceComponentId,'send');
  c.press('s','send');
  assert.equal(events.length,1);
  assert.equal(await c.submit(event,()=>assert.fail()),'busy');
  assert.equal(c.openModal('other','root'),true);
  c.press('other','send');
  assert.equal(await c.submit(events[1],async()=>({result:2})),'applied');
  assert.equal(c.surface('other').data.result,2);
  assert.equal(c.isSubmitting('s'),true);
  finish({result:1});
  assert.equal(await pending,'applied');
  assert.equal(c.surface('s').data.result,1);
  assert.equal(c.surface('s').data.value,'Lin');
  assert.equal(c.isSubmitting('s'),false);
  assert.equal(c.modalContent('s'),undefined);
});

test('rejections and malformed responses keep the dialog open with a host-owned retry label',async()=>{
  const {c,event} = setup();
  assert.equal(await c.submit(event,async()=>{throw new Error('internal details');},'Try later'),'failed');
  assert.equal(c.submitError('s','send'),'Try later');
  assert.equal(c.submitError('s','show'),'');
  assert.equal(c.isSubmitting('s'),false);
  assert.ok(c.modalContent('s'));
  for (const patch of [null,[],{value:NaN},undefined]) {
    assert.equal(await c.submit(event,async()=>patch),'failed');
    assert.equal(c.surface('s').data.value,'Lin');
  }
  assert.equal(await c.submit(event,async()=>({value:'ok'})),'applied');
  assert.equal(c.submitError('s','send'),'');
  assert.equal(c.surface('s').data.value,'ok');
});

test('late responses cannot alter a dismissed, edited, replaced, deleted or retried card',async()=>{
  for(const invalidate of [
    c=>c.dismissModal('s'), c=>c.cancelSubmit('s'), c=>apply(c,data({value:'new'})), c=>apply(c,form),
    c=>apply(c,{version:'v0.9',deleteSurface:{surfaceId:'s'}}),
    c=>apply(c,{version:'v0.9',createSurface:{surfaceId:'s'}},form)
  ]) {
    const {c,event}=setup();
    let finish;
    const request=c.submit(event,()=>new Promise(resolve=>{finish=resolve;}));
    invalidate(c);
    finish({wrong:true});
    assert.equal(await request,'stale');
    assert.equal(c.surface('s')?.data.wrong,undefined);
    assert.equal(c.isSubmitting('s'),false);
  }
  const {c,event,events}=setup();
  let reject;
  const first=c.submit(event,()=>new Promise((_,fail)=>{reject=fail;}));
  c.dismissModal('s');
  assert.equal(c.openModal('s','root'),true);
  assert.equal(await c.submit(event,()=>assert.fail()),'stale');
  c.press('s','send');
  let finish;
  const second=c.submit(events.at(-1),()=>new Promise(resolve=>{finish=resolve;}));
  reject(new Error('late'));
  assert.equal(await first,'stale');
  assert.equal(c.isSubmitting('s'),true);
  assert.equal(c.submitError('s','send'),'');
  finish({result:'accepted'});
  assert.equal(await second,'applied');
});

test('a submission must originate from the current surface and the most recent button press',async()=>{
  const {c,events,event}=setup();
  const other=setup();
  let calls=0;
  const send=async()=>{calls++;return {ok:true};};
  assert.equal(await c.submit(other.event,send),'stale');
  assert.equal(await c.submit({...event},send),'stale');
  c.press('s','send');
  assert.equal(await c.submit(event,send),'stale');
  const current=events.at(-1);
  current.name='changed';
  assert.equal(await c.submit(current,send),'stale');
  current.name='save';
  assert.equal(await c.submit(current,send),'applied');
  assert.equal(await c.submit(current,send),'stale');
  assert.equal(calls,1);
});

test('leaving and returning to the same chat invalidates a pending action before view recycling',async()=>{
  const {ChatController}=createLoader()('core/src/main/ets/ChatController.ets');
  const chat=new ChatController({send:()=>({cancel(){}})});
  const original=chat.currentSessionId;
  const {c,event}=setup();
  const revision=chat.sessionRevision;
  c.setActionGuard(()=>chat.sessionRevision===revision);
  const pending=c.submit(event,async()=>({wrong:true}));
  chat.newSession();
  chat.switchSession(original);
  c.setActionGuard(()=>true);
  assert.equal(await pending,'stale');
  assert.equal(c.surface('s').data.wrong,undefined);
  assert.equal(c.modalContent('s'),undefined);
  const recovered=chat.sessionRevision;
  chat.switchSession(original);
  assert.equal(chat.sessionRevision,recovered);
  chat.clear();
  assert.ok(chat.sessionRevision>recovered);
});

test('scoped custom builders receive declared scalar fields only, without sharing the surface data',()=>{
  const catalog=new ComponentCatalog();
  const builder={builder(){}};
  const fields=['price','seat','more'];
  catalog.registerComponent('FareBadge',builder,fields);
  fields.push('secret');
  catalog.allowedProps('FareBadge').push('moreSecret');
  assert.equal(catalog.getBuilder('FareBadge').builder,builder);
  assert.ok(!A2uiClient.capabilities().components.includes('FareBadge'));
  assert.ok(A2uiClient.capabilities(catalog).components.includes('FareBadge'));
  assert.match(A2uiClient.instruction([],catalog),/FareBadge\(price, seat, more\)/);
  const nodes=[{id:'root',component:'List',children:{componentId:'price',path:'/rows'}},
    {id:'price',component:'FareBadge',price:{path:'fare'},seat:'B',more:{path:'/private'}}];
  const json=JSON.stringify([components(nodes),data({rows:[{fare:3},{fare:7}],private:{secret:'value'}})]);
  const [part]=new ChatContentParser(catalog).update(json,false,true);
  assert.equal(part.kind,'card');
  const c=part.controller;
  const [first,second]=c.roots('s')[0].children;
  const context=c.componentContext('s',second);
  assert.equal(context.scope,'/rows/1');
  assert.deepEqual(context.props,{price:7,seat:'B'});
  context.props.price=99;
  assert.equal(c.componentContext('s',second).props.price,7);
  assert.equal(c.componentContext('s',first).props.price,3);
  assert.deepEqual(apply(c,data({rows:[{fare:5},{fare:8}]})),[]);
  assert.equal(c.componentContext('s',second).props.price,8);
  for(const extra of [{secret:'bad'},{moreSecret:1},{price:{call:'fetch'}},{child:'child'},{children:[]},
    {action:'anything'},{checks:[]}]){
    assert.ok(apply(c,components([{...nodes[1],...extra}])).length);
  }
  assert.equal(new ChatContentParser().update(json,false,true)[0].kind,'code');
  catalog.unregister('FareBadge');
  assert.equal(new ChatContentParser(catalog).update(json,false,true)[0].kind,'code');
});

test('catalog rejects built-in aliases and untrusted registration fields',()=>{
  const catalog=new ComponentCatalog();
  const register=(name,fields=[])=>catalog.registerComponent(name,{builder(){}},fields);
  for (const name of ['Text','text','Modal','modal','constructor','__proto__','bad name','a\nb','']) {
    assert.throws(()=>register(name));
  }
  for(const field of ['id','children','child','action','__proto__','constructor','styles','checks']) {
    assert.throws(()=>register('Badge',[field]));
  }
  register('Badge');
  const c=new Controller(catalog);
  assert.ok(apply(c,components([{id:'root',component:'Badge',extra:'not allowed'}])).length);
  assert.deepEqual(apply(c,components([{id:'root',component:'Badge'}])),[]);
});
