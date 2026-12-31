const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {createLoader,FakeClock} = require('./helpers/ets-loader.cjs');
const {loadChatContent} = require('./helpers/chat-content.cjs');

const clock = new FakeClock();
const api = loadChatContent(clock);
const {A2uiCardStream, A2uiStream, ChatContentParser, ComponentCatalog, DemoReplies} = api;
const {CardPreview} = createLoader({clock,mocks:{'@arkgenie/genui':api,'./DemoReplies':{DemoReplies}}})
  ('entry/src/main/ets/config/CardPreview.ets');
const read = name => fs.readFileSync(path.join(__dirname,'../entry/src/main/resources/rawfile/cards',name+'.json'),'utf8');
const catalog = new ComponentCatalog();
catalog.registerGrid();
catalog.registerSlider();
catalog.registerComponent('FareBadge',{builder(){}},['seat','price']);
const journey = read('journey');
const basic = read('basic');
const finish = () => { clock.tick(1600); return new Promise(resolve=>setImmediate(resolve)); };

test('all shipped examples share the same parser for JSON, JSONL, preview and chat',()=>{
  const cards = path.join(__dirname,'../entry/src/main/resources/rawfile/cards');
  for (const file of fs.readdirSync(cards).filter(file => file.endsWith('.json'))) {
    const name = path.basename(file, '.json');
    const raw=read(name);
    const jsonl=JSON.parse(raw).map(x=>JSON.stringify(x)).join('\r\n');
    const selected=name==='invite' ? new ComponentCatalog('1.0') : catalog;
    const stream=new A2uiCardStream(selected);
    for (let i=0;i<jsonl.length;i+=13) stream.feed(jsonl.slice(i,i+13));
    stream.end();
    stream.end();
    assert.throws(()=>stream.feed('{}'));
    const preview = new CardPreview();
    assert.ok(preview.render(raw,selected),name+' '+preview.error);
    const [part]=new ChatContentParser(selected).update('~~~a2ui\n'+jsonl+'\n~~~',false);
    assert.equal(part.kind,'card',name);
    assert.equal(part.surfaceId,stream.surfaceId);
    assert.equal(preview.surfaceId,stream.surfaceId);
    assert.deepEqual(preview.controller.surface(part.surfaceId).data,part.controller.surface(part.surfaceId).data);
    assert.deepEqual(stream.controller.surface(part.surfaceId).data,part.controller.surface(part.surfaceId).data);
  }
});

test('separate tabs preserve invalid drafts, last good previews and event histories on pause',()=>{
  const visit=new CardPreview(), train=new CardPreview();
  assert.equal(visit.render(basic,catalog),true);
  visit.controller.selectOption('visit','slot',1);
  visit.edit('draft');
  assert.equal(visit.render(visit.source,catalog),false);
  visit.pause();
  assert.equal(train.render(journey,catalog),true);
  train.controller.press('journey','next');
  train.pause();
  assert.equal(visit.source,'draft');
  assert.equal(visit.editing,true);
  assert.match(visit.error,/JSON/);
  assert.equal(visit.surfaceId,'visit');
  assert.deepEqual(visit.controller.resolve('visit','slot','value'),['afternoon']);
  assert.equal(train.controller.resolve('journey','depart','text'),'10:05');
  assert.match(visit.events[0],/change/);
  assert.match(train.events[0],/journey.next/);
  assert.equal(visit.render(basic,catalog),true);
  assert.equal(visit.editing,false);
  assert.equal(visit.error,'');
  assert.equal(visit.events.length,0);
});

test('invalid edits keep the last valid preview, local inputs and event history without logging values',()=>{
  const preview=new CardPreview();
  assert.ok(preview.render(read('signup'),catalog));
  const original=preview.controller;
  assert.deepEqual(original.changeValue('signup','nickname','private-name'),[]);
  const deleted=JSON.stringify({version:'v0.9',deleteSurface:{surfaceId:'signup'}});
  const partial=JSON.parse(journey);
  partial[0].updateComponents.components=partial[0].updateComponents.components.filter(x=>x.id!=='open');
  const many=JSON.stringify(Array(257).fill(JSON.parse(basic)[0]));
  for (const bad of ['', '[]', '{', 'bad', basic+'\n{}', basic+'\n'+journey,deleted,many,
    ' '.repeat(A2uiStream.MAX_LENGTH+1), JSON.stringify(partial), JSON.stringify(JSON.parse(basic)[0])]) {
    assert.equal(preview.render(bad,catalog),false);
    assert.ok(preview.error.length>0 && preview.error.length<=128);
    assert.equal(preview.controller,original);
    assert.equal(preview.surfaceId,'signup');
    assert.equal(preview.events.length,1);
    assert.equal(preview.events[0].includes('private-name'),false);
  }
  for(let i=0;i<25;i++) original.changeValue('signup','nickname','private-'+i);
  assert.equal(preview.events.length,20);
  assert.ok(preview.events.every(s=>!s.includes('private-')));
  assert.equal(preview.render(basic,catalog),true);
  assert.equal(preview.error,'');
  assert.equal(preview.events.length,0);
  original.changeValue('signup','nickname','detached');
  assert.equal(preview.events.length,0);
});

test('journey gallery uses a registered fare, local confirmation, timeout and retry with the chosen train',async()=>{
  const demo=new DemoReplies(...['packing','train','route','signup','schedule','journey'].map(read));
  const reply=demo.reply({messages:[{content:'武汉到长沙有哪些高铁？'}]});
  const card=new ChatContentParser(catalog).update(reply,false).find(p=>p.kind==='card');
  assert.ok(card.ready);
  assert.equal(card.surfaceId,'journey');
  assert.ok(new ChatContentParser().update(reply,false).some(p=>p.kind==='code'));
  const c=card.controller;
  const id=card.surfaceId;
  c.setActionListener(action=>DemoReplies.handle('message',action,c));
  c.press(id,'confirm');
  assert.equal(c.isSubmitting(id),false);
  c.press(id,'next');
  assert.equal(c.resolve(id,'depart','text'),'10:05');
  assert.equal(c.resolve(id,'fare','price'),159);
  assert.equal(c.openModal(id,'review'),true);
  assert.deepEqual(c.changeValue(id,'simulate',true),[]);
  c.press(id,'confirm');
  c.press(id,'confirm');
  assert.equal(c.isSubmitting(id),true);
  await finish();
  assert.match(c.submitError(id,'confirm'),/模拟超时/);
  assert.ok(c.modalContent(id));
  c.press(id,'confirm');
  await finish();
  assert.equal(c.modalContent(id),undefined);
  assert.match(c.resolve(id,'status','text'),/已确认.*10:05/);
  assert.equal(c.openModal(id,'review'),false);
  c.press(id,'next');
  assert.equal(c.resolve(id,'depart','text'),'08:10');
  assert.equal(c.resolve(id,'fare','price'),164.5);
  assert.equal(c.openModal(id,'review'),true);
  c.press(id,'confirm');
  await finish();
  assert.match(c.resolve(id,'status','text'),/已确认.*08:10/);
});

test('switching templates cancels pending work and leaves the next preview independent',async()=>{
  const preview=new CardPreview();
  assert.ok(preview.render(journey,catalog));
  const c=preview.controller;
  assert.ok(c.openModal('journey','review'));
  c.press('journey','confirm');
  assert.match(preview.events[0],/journey.confirm/);
  assert.equal(c.isSubmitting('journey'),true);
  assert.ok(preview.render(basic,catalog));
  await finish();
  assert.equal(c.isSubmitting('journey'),false);
  assert.equal(c.modalContent('journey'),undefined);
  assert.doesNotMatch(c.resolve('journey','status','text'),/已确认/);
  assert.equal(preview.events.length,0);
  assert.deepEqual(preview.controller.selectOption('visit','slot',1),[]);
  preview.controller.press('visit','confirm');
  assert.match(preview.events[0],/visit.confirm/);
  assert.match(preview.events[1],/change/);
});

test('the Basic 1.0 invitation uses the same guest in the editor, preview and event',()=>{
  const preview=new CardPreview();
  assert.ok(preview.render(read('invite'),new ComponentCatalog('1.0')),preview.error);
  const c=preview.controller;
  const actions=[];
  c.setActionListener(a=>{ if(a.type==='press')actions.push(a); });
  assert.deepEqual(c.changeValue('invite','guest',''),[]);
  assert.equal(c.buttonEnabled('invite','send'),false);
  c.press('invite','send');
  assert.equal(actions.length,0);
  assert.deepEqual(c.changeValue('invite','guest','小薛'),[]);
  assert.deepEqual(c.selectOption('invite','slot',1),[]);
  assert.equal(c.resolve('invite','title','text'),'### 小薛，一起去听音乐吧');
  assert.equal(c.resolve('invite','body','text'),'**周日下午** 在湖畔公园东门见。');
  c.press('invite','send');
  assert.equal(actions.length,1);
  assert.deepEqual(actions[0].context,{guest:'小薛',slot:'周日下午'});
});
