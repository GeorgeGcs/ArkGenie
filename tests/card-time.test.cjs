const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {loadChatContent} = require('./helpers/chat-content.cjs');
const {A2uiRendererController: Controller, DemoReplies, ChatContentParser}=loadChatContent();
const bind=path=>({path});
const marker='$'+'{';
const expr=s=>marker+s+'}';
const format=(id,call,args)=>({id,component:'Text',text:{call,args}});
const picker=(id,value,options={})=>({id,component:'DateTimeInput',enableDate:true,value,...options});
const nodes=(...components)=>({version:'v0.9',updateComponents:{surfaceId:'s',components}});
const data=value=>({version:'v0.9',updateDataModel:{surfaceId:'s',value}});
const apply=(c,...messages)=>c.applyJson(JSON.stringify(messages));
const ok=(c,...messages)=>assert.deepEqual(apply(c,...messages),[]);

test('date, time and combined pickers round-trip local wall time and preserve the explicit offset', () => {
  const c=new Controller();
  ok(c,nodes({id:'root',component:'Column',children:['date','time','both']},
    picker('date','2028-02-29'),picker('time',bind('/t'),{enableDate:false,enableTime:true,min:'07:15',max:'18:00'}),
    picker('both',bind('/start'),{enableTime:true,min:bind('/min')})),
    data({t:'08:00',start:'2028-02-29T13:20:30+08:00',min:'2028-02-29T05:00:00+08:00'}));
  const selected=new Date(2028,2,1,16,40);
  assert.equal(c.picker('s','date').encode(selected),'2028-03-01');
  assert.equal(c.picker('s','time').encode(selected),'16:40');
  assert.equal(c.picker('s','both').label,'2028-02-29 13:20');
  assert.equal(c.picker('s','both').encode(selected),'2028-03-01T16:40:00+08:00');
  assert.throws(()=>c.picker('s','time').encode(new Date(2028,0,1,19,1)));
  assert.equal(c.picker('s','missing'),undefined);
  const events=[];
  c.setActionListener(a=>events.push(a));
  assert.deepEqual(c.changeValue('s','date','2028-03-01'),[]);
  assert.equal(c.picker('s','date').label,'2028-03-01');
  for (const v of ['07:15','18:00','']) assert.deepEqual(c.changeValue('s','time',v),[]);
  assert.equal(c.picker('s','time').label,'选择时间');
  assert.equal(events.length,4);
  for (const v of ['07:14','18:01','12:61','24:00','bad',true,{},'2028-01-01T12:15']) {
    assert.ok(c.changeValue('s','time',v).length);
  }
  assert.equal(c.resolve('s','time','value'),'');
  assert.equal(events.length,4);
});

test('invalid dates, mismatched modes and reversed limits cannot replace the live model', () => {
  const c=new Controller();
  ok(c,nodes(picker('root',bind('/when'))),data({when:'2028-02-29'}));
  const v=c.version;
  for (const when of ['2027-02-29','2026-13-01','2026-04-31','2026-02-02T12:00Z','1900-01-01','2101-01-01',{}]) {
    assert.ok(apply(c,data({when})).length,JSON.stringify(when));
  }
  for (const options of [{min:'2026-03-03',max:'2026-01-01'},{enableTime:'false'},{enableDate:false},
    {min:42},{value:'not-a-date'},{value:undefined},{value:'2025-01-01T24:00',enableTime:true}]) {
    assert.ok(apply(c,nodes(picker('root','',options))).length,JSON.stringify(options));
  }
  assert.equal(c.version,v);
  assert.equal(c.picker('s','root').label,'2028-02-29');
});

test('scoped formatters keep each row separate and support bounded nested format arguments', () => {
  const c=new Controller();
  const sale=expr("formatCurrency(value: "+expr('price')+", currency: 'CNY', decimals: 1, grouping: false)");
  const passengers=expr("pluralize(value: "+expr('count')+", one: 'person', other: 'people')");
  const date=expr("formatDate(value: "+expr('when')+", format: 'E, MMM d')");
  const pattern=expr('title')+' / '+sale+' / '+passengers+' / '+date;
  ok(c,nodes({id:'root',component:'List',children:{path:'/rows',componentId:'row'}},
    format('row','formatString',{value:pattern})),
    data({rows:[{title:'A',price:1280.5,count:1,when:'2028-02-29T18:45:12Z'},
      {title:'B',price:10,count:3,when:'2027-01-02'}]}));
  assert.equal(c.resolve('s','row','text','/rows/0'),'A / CNY 1280.5 / person / Tue, Feb 29');
  assert.equal(c.resolve('s','row','text','/rows/1'),'B / CNY 10.0 / people / Sat, Jan 2');
  assert.equal(c.resolve('s','row','text','/rows/0'),'A / CNY 1280.5 / person / Tue, Feb 29');
});

test('date formats validate the calendar, accept quoted text, and leave UTC and offsets as written', () => {
  for (const [when,want] of [['2028-02-29T00:05:02Z','Tuesday, February 29, 2028 at 12:05:02 AM'],
    ['2028-02-29T12:10:40-05:00','Tuesday, February 29, 2028 at 12:10:40 PM'],
    ['2026-02-29',''],['2026-12-31T19:75',''],['0000-13-32',''],['2026-12-31x','']]) {
    const c=new Controller();
    ok(c,nodes(format('root','formatDate',{value:when,format:"EEEE, MMMM d, yyyy 'at' h:mm:ss a"})));
    assert.equal(c.resolve('s','root','text'),want,when);
  }
});

test('templates disallow arbitrary calls, recursion, invalid keys and excessive expansion', () => {
  const c=new Controller();
  const value=expr('/v');
  for(const text of [expr('foo()'),expr('expression + 1'),expr("formatString(value: "+value+")"),
    expr("formatDate(value: "+value+", value: "+value+", format: 'd')"),
    expr('formatNumber(value: '+expr('formatNumber(value: '+value+')')+')'),expr('a/constructor'),
    expr('formatNumber(value: '+value+', decimals: 90)'),expr('formatNumber(value: '+value+', constructor: true)'),
    expr('formatNumber(value: '+value+', )'),marker+'formatDate(value: '+value,value.repeat(65)]) {
    assert.ok(apply(c,nodes(format('root','formatString',{value:text}))).length,text);
  }
  ok(c,nodes(format('root','formatString',{value:value.repeat(3)})),data({v:'x'.repeat(9000)}));
  assert.equal(c.resolve('s','root','text').length,16384);
  assert.ok(apply(c,nodes(format('root','formatDate',{value:'2026-01-01',format:"'oops"}))).length);
  assert.ok(apply(c,nodes(format('root','formatDate',{value:'2026-01-01',format:'d'.repeat(129)}))).length);
});

test('offline ride card re-renders its summary with the selected date and return time', () => {
  const read=name=>fs.readFileSync(path.join(__dirname,'../entry/src/main/resources/rawfile/cards',name+'.json'),'utf8');
  const demo=new DemoReplies(...['packing','train','route','signup','schedule'].map(read));
  const raw=demo.reply({messages:[{role:'user',content:'集合时间'}]});
  const [part]=new ChatContentParser().update(raw,false);
  assert.equal(part.ready,true);
  const c=part.controller;
  assert.deepEqual(c.changeValue('schedule','depart','2027-01-03T09:30:00'),[]);
  assert.deepEqual(c.changeValue('schedule','return','17:00'),[]);
  assert.equal(c.resolve('schedule','summary','text'),'1 月 3 日 09:30 集合，17:00 返程');
});
