const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {FakeClock} = require('./helpers/ets-loader.cjs');
const {loadChatContent} = require('./helpers/chat-content.cjs');
const clock = new FakeClock();
const {ChatContentParser, A2uiStream, DemoReplies, MockTransport} = loadChatContent(clock);
const read = name => fs.readFileSync(path.join(__dirname, '../entry/src/main/resources/rawfile/cards', name + '.json'), 'utf8');
const demo = new DemoReplies(read('packing'), read('train'), read('route'));
const reply = content => demo.reply({messages: [{role:'user', content}]});
const fence = (body, marker = '~~~') => marker + 'a2ui\n' + body + '\n' + marker;
const one = JSON.stringify({version:'v0.9', updateComponents:{surfaceId:'main',components:[
  {id:'root',component:'Text',text:'[ }] " \\ 你好😀'}
]}});

test('stream preserves quotes, escape pairs, adjacent frames and CRLF across every possible split', () => {
  const list = '[' + one + ',' + one + ']';
  const text = '\n ' + one + one + '\t\r\n' + list + '  \r\n';
  for (let i=0;i<=text.length;i++) {
    const frames = [];
    const stream = new A2uiStream(frame => frames.push(frame));
    stream.feed(text.slice(0,i));
    stream.feed(text.slice(i));
    stream.end();
    assert.deepEqual(frames, [one,one,list], 'split ' + i);
    assert.throws(() => stream.feed(' '), /closed/);
  }
});

test('only complete frames are delivered and input, frame and nesting limits fail closed', () => {
  for (const text of ['', '  ', '[}', '{"a":"x}', '{', '[]plain', '['.repeat(49),
    ' '.repeat(A2uiStream.MAX_LENGTH+1), '{}'.repeat(A2uiStream.MAX_FRAMES+1)]) {
    const frames = [];
    const stream = new A2uiStream(frame => frames.push(JSON.parse(frame)));
    assert.throws(() => { stream.feed(text); stream.end(); });
    assert.ok(frames.length <= A2uiStream.MAX_FRAMES);
    assert.throws(() => stream.feed(one), /closed/);
  }
  const stream = new A2uiStream(() => { throw new Error('rejected'); });
  assert.throws(() => stream.feed(one), /rejected/);
  assert.throws(() => stream.feed(one), /closed/);
});

test('mixed Markdown and a streamed card reuse the controller while receiving a closing fence', () => {
  for (const marker of ['\x60\x60\x60', '~~~~']) {
    const parser = new ChatContentParser();
    const source = ('开头 **保留**\n\n' + fence(one,marker) + '\n\n收尾').replaceAll('\n','\r\n');
    const controllers = new Set();
    let preview = false;
    for (let i=0;i<source.length;i++) {
      const parts = parser.update(source.slice(0,i),true);
      assert.ok(!parts.some(p => p.kind==='code'));
      for (const part of parts.filter(p => p.kind==='card')) {
        controllers.add(part.controller);
        if (!part.ready) preview = true;
      }
    }
    const parts = parser.update(source,false);
    assert.deepEqual(parts.map(p => p.kind), ['markdown','card','markdown']);
    assert.equal(parts[0].text, '开头 **保留**\n\n');
    assert.equal(parts[2].text.trim(), '收尾');
    assert.equal(parts[1].ready, true);
    assert.ok(preview);
    assert.equal(controllers.size, 1);
    assert.ok(controllers.has(parts[1].controller));
  }
});

test('raw JSON, other languages and fences inside a longer code block stay Markdown', () => {
  for (const text of [one, ' \n~~~json\n'+one+'\n~~~', '~~~~txt\n'+fence(one)+'\n~~~~',
    '    ~~~a2ui\n'+one+'\n    ~~~', 'plain ~~~a2ui\n'+one+'\n~~~', fence(one).replace('a2ui','a2ui-other')]) {
    const parts = new ChatContentParser().update(text,false);
    assert.deepEqual(parts.map(p=>p.kind),['markdown']);
    assert.equal(parts[0].text,text);
  }
});

test('fences in a list, a note or a quotation are examples, and the next top-level card works', () => {
  const indented = fence(one).split('\n').map(line => '  ' + line).join('\n');
  for (const text of ['- 示例\n'+indented, '1. 示例\n'+indented.replace(/^/gm,' '),
    '[^chapter]: 示例\n'+indented, '[^part]:\n'+indented, '[^n]: 一段\n  后续\n'+indented,
    '- 一级\n  - 二级\n'+indented, '1. 一级\n   - 二级\n'+indented.replace(/^/gm,' '),
    '[^n]: 示例\n    '+fence(one).replace(/\n/g,'\n    '), fence(one).replace(/^/gm,'> ')]) {
    const parser = new ChatContentParser();
    const source = text + '\n\n下一张\n\n' + fence(one);
    for (let i = 1; i <= text.length; i++) {
      assert.deepEqual(parser.update(text.slice(0,i),true).map(p => p.kind), ['markdown']);
    }
    const result = parser.update(source,false);
    assert.deepEqual(result.map(p=>p.kind), ['markdown','card']);
    assert.ok(result[0].text.startsWith(text));
  }
});

test('malformed, stopped, mixed-surface and oversized cards fall back to inert code', () => {
  for (const text of ['~~~a2ui\n'+one, fence(one + '\n{'),fence(one + '\n' + one.replace('main','foreign')),
    fence('[]'),fence(''),fence('x'.repeat(A2uiStream.MAX_LENGTH+1)),fence(one.replace('Text','WebView')),
    fence('[' + Array(257).fill(one).join(',') + ']')]) {
    const parts = new ChatContentParser().update(text,false);
    assert.equal(parts.length,1);
    assert.equal(parts[0].kind,'code');
    assert.equal(parts[0].controller,undefined);
  }
});

test('each fence and replacement owns its state, repeated reads keep host changes', () => {
  const parser = new ChatContentParser();
  const source = Array(9).fill(fence(one)).join('\n\n');
  const parts = parser.update(source,false);
  assert.equal(parts.filter(p=>p.kind==='card').length,8);
  assert.equal(parts[8].kind,'code');
  assert.equal(new Set(parts.slice(0,8).map(p=>p.controller)).size,8);
  parts[0].controller.apply({op:'updateData',surfaceId:'main',data:{local:5}});
  const second = parser.update(source,false);
  assert.equal(second[0].controller.surface('main').data.local,5);
  assert.equal(second[1].controller.surface('main').data.local,undefined);
  const replacement = parser.update(fence(one),false);
  assert.notEqual(replacement[0].controller,parts[0].controller);
});

test('typed JSON card messages support deletion, arrays and incremental legacy operations', () => {
  const parser = new ChatContentParser();
  const preview = parser.update(one,true,true);
  assert.equal(preview[0].ready,false);
  const del = {version:'v0.9', deleteSurface:{surfaceId:'main'}};
  assert.deepEqual(parser.update(one+JSON.stringify(del),false,true),[]);
  const legacy = JSON.stringify([{op:'createSurface',surfaceId:'other'},
    {op:'upsertComponent',surfaceId:'other',component:{id:'a',type:'text',props:{text:'ok'}}}]);
  const result = parser.update(legacy,false,true);
  assert.equal(result[0].controller.resolve('other','a','text'),'ok');
  assert.equal(parser.update(legacy,false)[0].kind,'markdown');
});

test('demo mock streams both actual resources, writes checklist inputs and routes only known train actions', () => {
  for (const prompt of ['徒步清单','高铁车次','徒步安排']) {
    const parser = new ChatContentParser();
    const request = {messages:[{role:'user',content:prompt}]};
    let text = '', final, chunks = 0;
    const controllers = new Set();
    const mock = new MockTransport(10, req => demo.reply(req));
    mock.send(request,{
      onChunk(delta) {
        text += delta;
        chunks++;
        for (const p of parser.update(text,true)) if (p.controller) controllers.add(p.controller);
      },
      onComplete(full) { assert.equal(full,text); final = parser.update(full,false); },
      onError(error){ throw error; }
    });
    clock.tick(10000);
    assert.equal(text,reply(prompt));
    assert.ok(chunks>2);
    if (prompt==='徒步安排') {
      assert.ok(final[0].text.includes('东湖绿道'));
      continue;
    }
    const card = final.find(p=>p.kind==='card');
    assert.ok(card.ready);
    assert.equal(controllers.size,1);
    const ctrl = card.controller;
    ctrl.setActionListener(action=>DemoReplies.handle('message',action,ctrl));
    if (card.surfaceId==='train') {
      assert.deepEqual(final.map(p=>p.kind),['markdown','card','markdown']);
      ctrl.press('train','next');
      assert.equal(ctrl.resolve('train','depart','text'),'10:05');
      ctrl.press('train','select');
      assert.equal(ctrl.resolve('train','status','text'),'已选 10:05 出发');
      ctrl.emitAction({surfaceId:'train',type:'functionRequest',name:'unrecognized',componentId:'next'});
      assert.equal(ctrl.resolve('train','status','text'),'已选 10:05 出发');
    } else {
      assert.deepEqual(ctrl.changeValue('packing','item',true,'/items/1'),[]);
      assert.equal(ctrl.resolve('packing','summary','text'),'已装好 2 / 3 件');
      ctrl.press('packing','confirm');
      assert.equal(ctrl.resolve('packing','summary','text'),'还有 1 件没装好');
      ctrl.changeValue('packing','item',true,'/items/2');
      ctrl.press('packing','confirm');
      assert.equal(ctrl.resolve('packing','summary','text'),'装备齐了，可以出发');
    }
  }
});

test('custom mock preserves Unicode and cancellation stops all future callbacks', () => {
  const mock = new MockTransport(10,()=> 'a'.repeat(31) + '😀' + 'b'.repeat(40));
  const chunks = [];
  const task = mock.send({messages:[]}, {onChunk:s=>chunks.push(s),onComplete:()=>assert.fail(),onError:()=>assert.fail()});
  clock.tick(10);
  task.cancel();
  clock.tick(100);
  assert.deepEqual(chunks,['a'.repeat(31)+'😀']);
});
