const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {loadChatContent} = require('./helpers/chat-content.cjs');
const {A2uiRendererController: Controller, DemoReplies, ChatContentParser} = loadChatContent();
const wrap = (name, payload={}, surfaceId='s') => ({version:'v0.9',[name]:{surfaceId,...payload}});
const nodes = (...components) => wrap('updateComponents',{components});
const data = (value,path='/') => wrap('updateDataModel',{value,path});
const apply = (c, ...messages) => c.applyJson(JSON.stringify(messages));
const ok = (c, ...messages) => assert.deepEqual(apply(c,...messages),[]);
const read = name => fs.readFileSync(path.join(__dirname,'../entry/src/main/resources/rawfile/cards',name+'.json'),'utf8');

test('v0.9 supports implicit creation, data before components, forward references and incremental replacements', () => {
  const c = new Controller();
  ok(c,data({person:{name:'林',age:24},rows:[1,2]}),nodes({id:'name',component:'Text',text:{path:'/person/name'}}));
  assert.equal(c.roots('s').length,0);
  ok(c,nodes({id:'root',component:'Card',child:'body'},{id:'other',component:'Text',text:'hidden'}));
  assert.equal(c.roots('s')[0].children.length,0);
  ok(c,nodes({id:'body',component:'Column',children:['name']}));
  const layout = c.surface('s').layout;
  const revision = c.surface('s').revision;
  ok(c,data({person:{name:'李'},rows:[3]}));
  assert.equal(c.resolve('s','name','text'),'李');
  assert.deepEqual(c.surface('s').data,{person:{name:'李',age:24},rows:[3]});
  assert.equal(c.surface('s').layout,layout);
  assert.equal(c.surface('s').revision,revision);
  ok(c,data({name:'王'},'/person'));
  assert.deepEqual(c.surface('s').data.person,{name:'王'});
  ok(c,nodes({id:'name',component:'Text',text:'changed'}));
  assert.notEqual(c.surface('s').layout,layout);
  assert.equal(c.resolve('s','name','text'),'changed');
  ok(c,wrap('deleteSurface'));
  assert.equal(c.surface('s'),undefined);
});

test('legacy op retains empty-key pointers and root replacement even with a v0.9 version label', () => {
  const c = new Controller();
  ok(c,{op:'createSurface',version:'v0.9',surfaceId:'s',data:{a:1}},
    {op:'upsertComponent',surfaceId:'s',component:{id:'legacy',type:'text',props:{text:{path:'/'}}}},
    {op:'updateData',surfaceId:'s',path:'/',value:'key'});
  assert.deepEqual(c.surface('s').rootIds,['legacy']);
  assert.equal(c.resolve('s','legacy','text'),'key');
  ok(c,{op:'updateData',surfaceId:'s',path:'',value:{b:2}});
  assert.deepEqual(c.surface('s').data,{b:2});
});

test('invalid commands, mixed envelopes and unknown or duplicate components cannot mutate existing state', () => {
  const c = new Controller();
  ok(c,wrap('createSurface'),nodes({id:'root',component:'Text',text:'keep'}));
  const surface=c.surface('s'), version=c.version, layout=surface.layout, components=surface.components;
  for (const message of [
    {version:'v0.8',deleteSurface:{surfaceId:'s'}}, {version:'v0.9',createSurface:{surfaceId:'s'},deleteSurface:{surfaceId:'s'}},
    {version:'v0.9',op:'removeSurface',surfaceId:'s',deleteSurface:{surfaceId:'s'}},
    wrap('addScript'),wrap('updateComponents',{components:[]}),wrap('updateDataModel',{path:'/a'}),
    nodes({id:'root',component:'Text',text:'bad'},{id:'root',component:'Divider'}),
    nodes({id:'root',component:'Text',text:'bad'},{id:'bad',component:'Web',source:'https://example.com'}),
    nodes({id:'root',component:'Card',child:'it'},{id:'it',component:'Row',children:['root']}),
    nodes({id:'root',component:'Card',child:'a',children:['b']}),
    nodes({id:'root',component:'Button',action:{functionCall:{call:'a'},event:{name:'b'}}}),
    nodes({id:'root',component:'Text',text:{path:'/ok',call:'other'}}),
    nodes({id:'root',component:'Text',text:{call:'openUrl',args:{url:'https://example.com'}}}),
    nodes({id:'root',component:'Column',children:{path:'/constructor',componentId:'t'}}),
    nodes({id:'root',component:'CheckBox',value:{path:'__proto__'}}),
    nodes({id:'root',component:'Tabs',tabs:[{title:'a',child:'root'}]}),
    {op:'upsertComponent',surfaceId:'s',component:{id:'x',type:'row',children:[null]}},
    {op:'upsertComponent',surfaceId:'s',component:{id:'x',type:'text',props:['a']}}
  ]) {
    assert.ok(apply(c,message).length,JSON.stringify(message));
    assert.equal(c.version,version);
    assert.equal(surface.layout,layout);
    assert.equal(surface.components,components);
    assert.equal(c.resolve('s','root','text'),'keep');
  }
});

test('nested templates resolve scalars, escaped tokens, relative, parent and root paths independently', () => {
  const c = new Controller();
  ok(c,nodes(
    {id:'root',component:'List',children:{path:'/days',componentId:'day'}},
    {id:'day',component:'Column',children:['name','list']},
    {id:'name',component:'Text',text:{path:'./name'}},
    {id:'list',component:'List',children:{path:'places',componentId:'row'}},
    {id:'row',component:'Row',children:['go','edit']},
    {id:'go',component:'Button',text:{path:'.'},enabled:{path:'/active'},action:{event:{name:'visit',
      context:{title:{path:'.'},day:{path:'../../name'},extra:{path:'/a~1b'},missing:{path:'/none'}}}}},
    {id:'edit',component:'TextField',value:{path:'.'}}
  ),data({active:true,'a/b':{n:2},days:[{name:'早',places:['甲','乙']},{name:'晚',places:['丙']}]}));
  const layout = c.surface('s').layout;
  const [a,b] = c.roots('s')[0].children;
  assert.equal(c.resolve('s','name','text',b.scope),'晚');
  const scope=a.children[1].children[1].scope;
  assert.equal(scope,'/days/0/places/1');
  const events=[];
  c.setActionListener(event=>events.push(event));
  c.press('s','go',scope);
  assert.deepEqual(events[0],{type:'press',name:'visit',componentId:'go',surfaceId:'s',scope,
    context:{title:'乙',day:'早',extra:{n:2}}});
  events[0].context.extra.n=99;
  assert.equal(c.surface('s').data['a/b'].n,2);
  assert.deepEqual(c.changeValue('s','edit','新',scope),[]);
  assert.equal(c.resolve('s','go','text',scope),'新');
  assert.equal(c.resolve('s','go','text',b.children[1].children[0].scope),'丙');
  assert.equal(c.surface('s').layout,layout);
  assert.ok(c.changeValue('s','edit','bad','/days/99').length);
  c.press('s','go','/days/99');
  ok(c,data(false,'/active'));
  c.press('s','go',scope);
  assert.equal(events.length,2);
  ok(c,data(['first'],'/days/0/places'));
  assert.notEqual(c.surface('s').layout,layout);
  assert.ok(c.changeValue('s','edit','bad',scope).length);
});

test('template expansion, tables, malformed data and combined scoped pointers are bounded before commit', () => {
  const c = new Controller();
  const table = {id:'item',component:'Table',columns:['x','y'],rows:Array(100).fill(['1','2'])};
  ok(c,nodes({id:'root',component:'List',children:{path:'/items',componentId:'item'}},table),data({items:[1]}));
  const before=c.surface('s').data, version=c.version;
  for(const items of [true,{},Array(129).fill(1),Array(21).fill(1)]) {
    assert.ok(apply(c,data(items,'/items')).length);
    assert.equal(c.surface('s').data,before);
    assert.equal(c.version,version);
  }
  for(const bad of [{...table,rows:[['one']]},{...table,rows:[[1,2]]},{...table,columns:[]},
    {...table,rows:Array(512).fill(['a','b'])},
    {id:'item',component:'Text',text:{path:'x'.repeat(4093)}}]) {
    assert.ok(apply(c,nodes(bad)).length);
    assert.equal(c.version,version);
  }
});

test('action arguments may share a binding but stay within the expanded data budget', () => {
  const c = new Controller(), actions = [];
  c.setActionListener(a=>actions.push(a));
  const context = {a:{path:'/detail'},b:{path:'/detail'}};
  ok(c,nodes({id:'root',component:'Button',action:{event:{name:'view',context}}}),data({detail:{title:'small'}}));
  c.press('s','root');
  const args = actions[0].context;
  assert.deepEqual(args.a,args.b);
  assert.notEqual(args.a,args.b);
  ok(c,data('x'.repeat(540000),'/detail/title'));
  c.press('s','root');
  assert.equal(actions.length,1);
});

test('function requests are inert until pressed and carry only the resolved data of this surface', () => {
  const c = new Controller(), actions=[];
  c.setActionListener(a=>actions.push(a));
  ok(c,nodes({id:'root',component:'Button',child:'label',
    action:{functionCall:{call:'openUrl',args:{url:{path:'/url'}}}}},
    {id:'label',component:'Text',text:'Details'}),
    data({url:'https://example.org'}));
  assert.deepEqual(actions,[]);
  c.press('s','root');
  assert.deepEqual(actions,[{surfaceId:'s',componentId:'root',type:'functionRequest',name:'openUrl',context:{url:'https://example.org'}}]);
});

test('row uses children over a stray child and scales design pixels without changing layout weights', () => {
  const c = new Controller();
  ok(c,nodes({id:'root',component:'Row',child:'ignored',children:['a','b']},
    {id:'a',component:'Text',text:'Alpha',styles:{'font-size':'36px','flex-grow':2}},
    {id:'b',component:'Text',text:'Beta',styles:{'font-size':'16fp','flex':1}}));
  const children = c.roots('s')[0].children;
  assert.deepEqual(children.map(child=>child.node.id),['a','b']);
  assert.deepEqual(children.map(child=>child.node.style.fontSize),[18,16]);
  assert.deepEqual(children.map(child=>child.node.style.weight),[2,1]);
});

test('style shorthand supports one to four sides and clamps extreme dimensions', () => {
  const c = new Controller();
  for (const [padding, sides] of [['12px',[6,6,6,6]],['12 16',[6,8,6,8]],['2vp 14 8',[2,7,4,7]],['2 4 6 100',[1,2,3,48]]]) {
    ok(c,nodes({id:'root',component:'Text',text:'test',styles:{padding,gap:'800px','font-size':900,
      'background-color':'rgba(10,20,30,0.5)',color:'url(file:///unsafe)'}}));
    const style=c.surface('s').components.get('root').style;
    assert.deepEqual(Object.values(style.padding),sides);
    assert.equal(style.color,undefined);
    assert.equal(style.background,'#800a141e');
    assert.equal(style.gap,48);
    assert.equal(style.fontSize,40);
  }
});

test('tabs and multi-select update one route card, including the Markdown bound to its recommendation', () => {
  const demo = new DemoReplies(read('packing'), read('train'), read('route'));
  const [card] = new ChatContentParser().update(demo.reply({messages:[{content:'比路线'}]}),false);
  const c=card.controller;
  c.setActionListener(a=>DemoReplies.handle('msg',a,c));
  assert.deepEqual(c.selectOption('route','details',1),[]);
  assert.equal(c.resolve('route','details','value'),1);
  assert.deepEqual(c.selectOption('route','preference',1),[]);
  assert.deepEqual(c.selectOption('route','preference',2),[]);
  assert.deepEqual(c.resolve('route','preference','value'),['lake','hill','photo']);
  c.press('route','submit');
  assert.match(c.resolve('route','status','content'),/沿湖骑行.*拍照/);
  assert.deepEqual(c.selectOption('route','preference',0),[]);
  assert.deepEqual(c.resolve('route','preference','value'),['hill','photo']);
  assert.ok(c.selectOption('route','details',7).length);
  assert.ok(c.changeValue('route','details',-1).length);
  assert.equal(c.resolve('route','details','value'),1);
  assert.deepEqual(c.surface('route').components.get('compare').table[0],['游览路线','步行里程']);
});

test('choice selection preserves scalar or array shape, isolates unbound values and rejects bad options', () => {
  const c = new Controller();
  const options=[{label:{path:'/name'},value:'a'},{label:'two',value:'b'}];
  const choice={id:'root',component:'ChoicePicker',options,value:['a']};
  ok(c,nodes(choice), data({name:'one'}));
  assert.equal(c.optionLabel('s',c.surface('s').components.get('root').options[0],''),'one');
  const events=[];
  c.setActionListener(a=>events.push(a));
  assert.deepEqual(c.selectOption('s','root',1),[]);
  events[0].value.push('spoof');
  assert.deepEqual(c.resolve('s','root','value'),['b']);
  ok(c,nodes({...choice,value:'a'}));
  c.selectOption('s','root',1);
  assert.equal(c.resolve('s','root','value'),'b');
  ok(c,nodes({...choice,value:['a','a'],variant:'multipleSelection'}));
  c.selectOption('s','root',1);
  assert.deepEqual(c.resolve('s','root','value'),['a','b']);
  for (const opts of [[],[options[0],options[0]],[{label:'bad',value:1}]]) {
    assert.ok(apply(c,nodes({...choice,options:opts})).length);
  }
});

test('bounded text formatting handles escaped templates and data-first updates without evaluating expressions', () => {
  const c = new Controller();
  const format = (id,call,args) => ({id,component:'Text',text:{call,args,returnType:'string'}});
  const marker='$'+'{';
  ok(c,data({who:'张三',count:2,amount:-1234.567}),nodes(
    {id:'root',component:'Column',children:['name','money','number','count']},
    format('name','formatString',{value:'你好 '+marker+'/who}，\\'+marker+'/literal} '+marker+'incomplete'}),
    format('money','formatCurrency',{value:{path:'/amount'},currency:'CNY'}),
    format('number','formatNumber',{value:19000.25,grouping:false,decimals:1}),
    format('count','pluralize',{value:{path:'/count'},one:'item',other:'items'})
  ));
  assert.equal(c.resolve('s','name','text'),'你好 张三，'+marker+'/literal} '+marker+'incomplete');
  assert.equal(c.resolve('s','money','text'),'CNY -1,234.57');
  assert.equal(c.resolve('s','number','text'),'19000.3');
  assert.equal(c.resolve('s','count','text'),'items');
  ok(c,data(1,'/count'));
  assert.equal(c.resolve('s','count','text'),'item');
  for(const bad of [format('name','formatNumber',{value:1,decimals:500}),
    format('name','formatString',{value:marker+'run()}'}),format('name','formatString',{value:marker+'/__proto__}'})]) {
    assert.ok(apply(c,nodes(bad)).length);
  }
});
