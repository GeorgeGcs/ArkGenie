const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { createLoader, getTypeScript } = require('./helpers/ets-loader.cjs');
const load = createLoader();
const { JsonPointer, A2uiBinding } = load('genui/src/main/ets/model/JsonPointer.ets');
const { A2uiSurfaceStore, A2uiOp } = load('genui/src/main/ets/model/A2uiMessage.ets');

function setup() {
  const store = new A2uiSurfaceStore();
  const results = store.applyJson(JSON.stringify([
    { op:'createSurface',surfaceId:'main',data:{user:{name:'Alice'},items:['a','b'],enabled:false} },
    { op:'upsertComponent',surfaceId:'main',component:{id:'name',type:'text',props:{text:{'@path':'/user/name'}},children:[]} },
    { op:'upsertComponent',surfaceId:'main',component:{id:'input',type:'input',props:{value:{path:'/user/name'}},children:[]} },
    { op:'upsertComponent',surfaceId:'main',component:{id:'button',type:'button',props:{enabled:{path:'/enabled'}},children:[]} }
  ]));
  assert.ok(results.every(r=>r.valid)); return store;
}

test('JSON Pointer handles root, empty keys, RFC6901 escapes and array indexes', () => {
  const object={ '':5,'a/b':{'~':3},array:[{name:'ok'}] };
  assert.equal(JsonPointer.get(object,''),object);
  assert.equal(JsonPointer.get(object,'/'),5);
  assert.equal(JsonPointer.get(object,'/a~1b/~0'),3);
  assert.equal(JsonPointer.get(object,'/array/0/name'),'ok');
  assert.equal(JsonPointer.get(object,'/array/00'),undefined);
  assert.equal(JsonPointer.get(object,'/toString'),undefined);
  assert.equal(JsonPointer.get(object,'/array/length'),undefined);
  for(const pointer of ['relative','/~2','/__proto__/polluted','/constructor/x','/prototype']) {
    assert.throws(()=>JsonPointer.get(object,pointer));
    assert.throws(()=>JsonPointer.set(object,pointer,'bad'));
  }
  assert.equal({}.polluted,undefined);
});

test('component bindings resolve literals, falsy values and missing paths without mutating props', () => {
  const store=setup();
  assert.equal(store.resolve('main','name','text'),'Alice');
  assert.equal(store.resolve('main','button','enabled'),false);
  assert.equal(A2uiBinding.resolve({'@path':'/missing'},store.get('main').data),undefined);
  assert.equal(A2uiBinding.resolve('literal',{}),'literal');
  assert.equal(A2uiBinding.resolve({'@path':'/constructor'},{}),undefined);
});

test('path updates refresh bindings while preserving components and sibling data', () => {
  const store=setup(), surface=store.get('main'), components=surface.components;
  assert.equal(store.apply({op:A2uiOp.UPDATE_DATA,surfaceId:'main',path:'/user/name',value:'Bob'}).valid,true);
  assert.equal(store.resolve('main','name','text'),'Bob');
  assert.equal(surface.components,components);
  assert.deepEqual(surface.data.items,['a','b']);
  assert.equal(store.apply({op:A2uiOp.UPDATE_DATA,surfaceId:'main',path:'/items/-',value:'c'}).valid,true);
  assert.deepEqual(surface.data.items,['a','b','c']);
  assert.equal(store.apply({op:A2uiOp.UPDATE_DATA,surfaceId:'main',path:'',value:{user:{name:'Root'}}}).valid,true);
  assert.equal(store.resolve('main','name','text'),'Root');
});

test('invalid updates preserve data identity and do not create a missing surface', () => {
  const store=setup(), before=store.get('main').data;
  for(const message of [
    {path:'/__proto__/polluted',value:true}, {path:'/items/9999999',value:'bad'},
    {path:'/user/name/x',value:'bad'}, {path:'',value:[]}, {path:'/user/name'},
    {data:JSON.parse('{"__proto__":{"polluted":true}}')}, {data:{bad:Infinity}}
  ]) {
    const result=store.apply({op:A2uiOp.UPDATE_DATA,surfaceId:'main',...message});
    assert.equal(result.valid,false,JSON.stringify(message));
    assert.equal(store.get('main').data,before);
  }
  assert.equal(store.apply({op:A2uiOp.UPDATE_DATA,surfaceId:'absent',path:'/bad/~3',value:'x'}).valid,false);
  assert.equal(store.get('absent'),undefined);
});

test('legacy data merge remains supported and stored data is isolated from caller changes', () => {
  const store=setup(); const incoming={user:{name:'Bob'}};
  assert.equal(store.apply({op:A2uiOp.UPDATE_DATA,surfaceId:'main',data:incoming}).valid,true);
  incoming.user.name='outside';
  assert.equal(store.resolve('main','name','text'),'Bob');
  assert.deepEqual(store.get('main').data.items,['a','b']);
});

test('oversized, cyclic and malformed bindings are rejected before state changes', () => {
  const store=setup(), before=store.get('main').data;
  const cycle={}; cycle.self=cycle;
  for(const value of [cycle,'x'.repeat(1048577),Array.from({length:10001},()=>0)]) {
    assert.equal(store.apply({op:A2uiOp.UPDATE_DATA,surfaceId:'main',path:'/bad',value}).valid,false);
    assert.equal(store.get('main').data,before);
  }
  for(const binding of [{'@path':42},{'@path':'/user',extra:true},{path:'/bad/~2'}]) {
    assert.equal(store.applyJson(JSON.stringify({op:'upsertComponent',surfaceId:'main',component:{id:'bad',type:'text',props:{text:binding},children:[]}}))[0].valid,false);
  }
});

function controller() {
  const ts=getTypeScript();
  const source=fs.readFileSync(path.resolve(__dirname,'../genui/src/main/ets/A2uiRenderer.ets'),'utf8').split('@ComponentV2')[0]
    .replace(/@ObservedV2\s*/g,'').replace(/@Trace\s*/g,'');
  const js=ts.transpileModule(source,{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText;
  const result={};
  new Function('require','exports',js)(name=>load('genui/src/main/ets/'+name+'.ets'),result);
  return new result.A2uiRendererController();
}

test('controller writes bound input before emitting its surface-scoped action', () => {
  const current=controller();
  assert.deepEqual(current.applyJson(JSON.stringify([
    {op:'createSurface',surfaceId:'main',data:{user:{name:'Alice'}}},
    {op:'upsertComponent',surfaceId:'main',component:{id:'input',type:'input',props:{value:{path:'/user/name'}},children:[]}}
  ])),[]);
  const actions=[];
  current.setActionListener(action=>{actions.push(action);assert.equal(current.surface('main').data.user.name,'Bob');});
  assert.deepEqual(current.changeValue('main','input','Bob'),[]);
  assert.deepEqual(actions,[{type:'change',surfaceId:'main',componentId:'input',value:'Bob'}]);
  assert.notDeepEqual(current.changeValue('absent','input','bad'),[]);
  assert.equal(actions.length,1);
});
