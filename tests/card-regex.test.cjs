const {test} = require('node:test');
const assert = require('node:assert/strict');
const {createLoader} = require('./helpers/ets-loader.cjs');
const load = createLoader();
const {A2uiChecks} = load('genui/src/main/ets/model/A2uiChecks.ets');
const {A2uiRendererController} = load('genui/src/main/ets/A2uiRendererController.ets');
const {A2uiClient} = load('genui/src/main/ets/A2uiClient.ets');
const rule = (pattern, props = {}) => ({
  condition: {call:'regex', args:{pattern, ...props}}, message:'格式错误'
});
const check = (pattern, props) => new A2uiChecks([rule(pattern,props)], true);

test('limited regex checks retain search and Unicode semantics on current values and bindings', () => {
  const phone = check('^\\+?[0-9]{10,15}$');
  for (const [value,ok] of [['+8613812345678',true],['1234567890',true],['123456789012345',true],
    ['123',false],['1234567890123456',false],['',false]]) {
    assert.equal(phone.firstError(()=>undefined,value),ok?'':'格式错误');
  }
  const lookup = check('测试', {value:{path:'details/text'}});
  assert.deepEqual(lookup.paths,['details/text']);
  assert.equal(lookup.firstError(v=>v.path==='details/text'?'前测试后':undefined),'');
  assert.equal(check('^.$').firstError(()=>undefined,'🛶'),'');
  assert.equal(check('^$').firstError(()=>undefined,undefined),'');
  assert.equal(check('^12$').firstError(()=>undefined,12),'');
  assert.ok(A2uiClient.capabilities().checks.includes('regex'));
});

test('the A2UI portable regex subset rejects unsafe patterns before accepting a surface', () => {
  for (const pattern of [undefined, false, {path:'/pattern'}, '[', '(a+)+$', '(.+)\\1',
    '(?<=ab)c', '(a|aa)+', 'x'.repeat(257), '😀'.repeat(257)]) {
    assert.throws(()=>check(pattern),/regex/i,JSON.stringify(pattern));
  }
  assert.doesNotThrow(()=>check('😀'.repeat(256)));
  const max = check('.');
  assert.equal(max.firstError(()=>undefined,'😀'.repeat(4096)),'');
  assert.ok(max.firstError(()=>undefined,'😀'.repeat(4097)));
  assert.throws(()=>check('x',{flags:'i'}),/argument/);
  assert.throws(()=>new A2uiChecks([rule('x')],false),/value/);
  const c = new A2uiRendererController();
  const apply = p => c.applyJson(JSON.stringify({version:'v0.9',updateComponents:{surfaceId:'s',components:[
    {id:'root',component:'TextField',value:{path:'/zip'},checks:[rule(p)]}
  ]}}));
  assert.deepEqual(apply('^[0-9]{5}$'),[]);
  assert.deepEqual(c.changeValue('s','root','12345'),[]);
  assert.match(apply('(a+)+$').join(),/regex/i);
  assert.equal(c.resolve('s','root','value'),'12345');
  assert.equal(c.validationError('s','root'),'');
  assert.deepEqual(c.changeValue('s','root','123'),[]);
  assert.equal(c.validationError('s','root'),'格式错误');
});
