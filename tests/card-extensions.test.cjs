const {test} = require('node:test');
const assert = require('node:assert/strict');
const {loadChatContent} = require('./helpers/chat-content.cjs');
const {A2uiRendererController:Controller, A2uiCardStream, A2uiClient, ComponentCatalog} = loadChatContent();
const components = nodes => ({version:'v0.9',updateComponents:{surfaceId:'s',components:nodes}});
const data = value => ({version:'v0.9',updateDataModel:{surfaceId:'s',value}});
const apply = (c,...frames)=>c.applyJson(JSON.stringify(frames));
const grid = {id:'root',component:'CustomGrid',children:['volume'],title:'设置'};
const slider = {id:'volume',component:'CustomSlider',value:{path:'/v'},min:1,max:10};
const registered = () => {
  const catalog = new ComponentCatalog();
  catalog.registerGrid();
  catalog.registerSlider();
  return catalog;
};

test('the grid and slider are opt-in aliases, a leaf registration never acquires a layout',()=>{
  const catalog = new ComponentCatalog();
  const c = new Controller(catalog);
  const frame = components([grid,slider]);
  assert.ok(apply(c,frame).length);
  catalog.registerComponent('CustomGrid',{builder(){}},['title']);
  catalog.registerSlider();
  assert.ok(apply(c,frame).length);
  catalog.registerGrid();
  assert.deepEqual(apply(c,frame),[]);
  assert.equal(c.roots('s')[0].node.type,'grid');
  assert.equal(c.roots('s')[0].children[0].node.type,'slider');
  const declaration = A2uiClient.instruction(['apply'],catalog);
  assert.match(declaration,/CustomGrid\(title, description, children\)/);
  assert.match(declaration,/CustomSlider\(label, value, min, max\).*双向绑定/);
  assert.doesNotMatch(A2uiClient.instruction(),/CustomGrid|CustomSlider/);
  catalog.unregister('CustomGrid');
  assert.ok(apply(c,frame).length);
  assert.throws(()=>catalog.registerGrid('Column'));
  assert.throws(()=>catalog.registerSlider('grid'));
  assert.ok(apply(c,{op:'upsertComponent',surfaceId:'s',component:{id:'root',type:'grid',children:['volume']}}).length);
  const alternate = registered();
  alternate.registerGrid('Tiles'); alternate.registerSlider('Level');
  assert.deepEqual(apply(new Controller(alternate),components([
    {...grid,component:'Tiles'},{...slider,component:'Level'}
  ])),[]);
});

test('grid shape, leaf properties and bad children fail closed without replacing a live surface',()=>{
  const c = new Controller(registered());
  assert.deepEqual(apply(c,components([grid,slider]),data({v:3})),[]);
  const before = c.roots('s')[0];
  for (const invalid of [
    {...grid,children:[]},{...grid,children:['volume','volume']},{...grid,children:['root']},
    {...grid,children:['x','y','z','u','v']},{...grid,children:{path:'/rows',componentId:'volume'}},
    {...grid,children:['']},{...grid,action:'run'},{...slider,children:['root']},{...slider,script:'x'},
    {...grid,title:false},{...grid,description:3},{...slider,label:true},
    {...slider,min:10,max:2},{...slider,min:'a'},{...slider,value:-1}
  ]) {
    assert.ok(apply(c,components([invalid])).length, JSON.stringify(invalid));
    assert.equal(c.roots('s')[0],before);
  }
  const card = new A2uiCardStream(registered());
  card.feed(JSON.stringify(components([grid])));
  assert.throws(()=>card.end(),/Incomplete grid/);
  const complete = new A2uiCardStream(registered());
  complete.feed(JSON.stringify(components([grid])));
  complete.feed(JSON.stringify(components([slider])));
  assert.doesNotThrow(()=>complete.end());
  for (const value of [0,11,Infinity,NaN,false,'10']) {
    assert.ok(c.changeValue('s','volume',value).length);
    assert.equal(c.resolve('s','volume','value'),3);
  }
  assert.ok(apply(c,data({v:11})).length);
  assert.equal(c.resolve('s','volume','value'),3);
  assert.deepEqual(c.changeValue('s','volume',9),[]);
  assert.equal(c.resolve('s','volume','value'),9);
});

test('list row scopes separate slider writes and shared modal triggers',()=>{
  const c = new Controller(registered());
  const nodes = [
    {id:'root',component:'List',children:{path:'/rows',componentId:'row'}},
    {...grid,id:'row',children:['volume','open','modal']},
    {...slider,value:{path:'v'}},
    {id:'open',component:'Button',text:'查看',action:{event:{name:'open'}}},
    {id:'modal',component:'Modal',trigger:'open',content:'video'},
    {id:'video',component:'Video',url:{path:'src'}}
  ];
  assert.deepEqual(apply(c,components(nodes),data({rows:[
    {v:4,src:'https://a.test/1.mp4'},{v:7,src:'https://a.test/2.mp4'}
  ]})),[]);
  assert.deepEqual(c.changeValue('s','volume',9,'/rows/1'),[]);
  assert.ok(c.changeValue('s','volume',1,'/rows/2').length);
  assert.ok(c.changeValue('s','volume',1,'').length);
  assert.deepEqual(c.surface('s').data.rows.map(row=>row.v),[4,9]);
  for (const path of ['../0/v','/rows/0/v','../../external','/rows/10/v']) {
    assert.ok(apply(c,components([{...slider,value:{path}}])).length, path);
    assert.deepEqual(c.surface('s').data.rows.map(row=>row.v),[4,9]);
  }
  const rows = c.roots('s')[0].children;
  for (const row of rows) {
    assert.equal(row.children[1].opensModal,'modal');
    assert.equal(row.children[2].sharedTrigger,true);
  }
  const presses=[];
  c.setActionListener(action=>presses.push(action));
  c.press('s','open','/rows/1');
  assert.deepEqual(presses,[]);
  const movie=c.modalContent('s');
  assert.equal(movie.scope,'/rows/1');
  assert.equal(c.resolve('s',movie.node.id,'url',movie.scope),'https://a.test/2.mp4');
  c.dismissModal('s');
  assert.deepEqual(apply(c,components([{...nodes[1],children:['volume','modal']}])),[]);
  assert.ok(!c.roots('s')[0].children[0].children[1].sharedTrigger);
});

test('media nodes require a URL, keep dynamic descriptions and do not expose arbitrary resources',()=>{
  for (const component of ['Video','AudioPlayer']) {
    const node = {id:'root',component,url:{path:'/src'},description:{path:'/name'}};
    const c=new Controller();
    assert.deepEqual(apply(c,components([node]),data({src:'https://a.test/1',name:'一'})),[]);
    assert.equal(c.resolve('s','root','url'),'https://a.test/1');
    assert.deepEqual(apply(c,data({src:'https://a.test/2',name:'二'})),[]);
    assert.equal(c.resolve('s','root','description'),'二');
    assert.equal(c.resolve('s','root','url'),'https://a.test/2');
    for(const invalid of [{url:null},{url:''},{url:{rawfile:'file'}},{description:[]},{children:['x']},{checks:[]}]) {
      assert.ok(apply(c,components([{...node,...invalid}])).length);
    }
  }
});
