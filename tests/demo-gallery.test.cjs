const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { createLoader, FakeClock } = require('./helpers/ets-loader.cjs');
const { loadChatContent } = require('./helpers/chat-content.cjs');

const content = loadChatContent();
const { A2uiClient, ChatContentParser, DemoReplies } = content;
const { cards, markdown, exampleTitle } = createLoader()('entry/src/main/ets/config/DemoExamples.ets');
const read = name => fs.readFileSync(path.join(__dirname, '../entry/src/main/resources/rawfile/cards', name + '.json'), 'utf8');
const demo = new DemoReplies(read('packing'), read('train'), read('route'), read('signup'), read('schedule'), '', {
  form: read('advanced-form'), grid: read('native-grid'), movie: read('movie'), podcast: read('podcast')
});
const reply = content => demo.reply({ messages: [{ role: 'user', content }] });

test('gallery prompts open the intended Markdown and card examples', () => {
  const examples = [...markdown, ...cards];
  assert.equal(new Set(examples.map(item => item.prompt)).size, 11);
  for (const item of examples) assert.equal(exampleTitle(item.prompt), item.title);
  assert.equal(exampleTitle('自由提问'), '对话');
  assert.match(reply(markdown[0].prompt), /\| 徒步路段 \| 里程 \|/);
  assert.match(reply(markdown[1].prompt), /```typescript\ninterface Stage/);
  const catalog = new content.ComponentCatalog();
  catalog.registerGrid();
  catalog.registerSlider();
  const expected = {
    短片和播客: ['movie','podcast'], 放映设置: ['native-grid'], 表单校验: ['advanced-form'],
    活动报名: ['signup'], 路线对比: ['route'], 集合时间: ['schedule'],
    徒步清单: ['packing'], 高铁车次: ['train'], 双卡片: ['packing', 'train']
  };
  for (const { title, prompt } of cards) {
    const parts = new ChatContentParser(catalog).update(reply(prompt), false);
    assert.deepEqual(parts.filter(p => p.kind === 'card' && p.ready).map(p => p.surfaceId), expected[title], prompt);
  }
  assert.equal(reply('双卡片'), reply(cards.find(item => item.title === '双卡片').prompt));
  assert.equal(reply('长代码'), reply(markdown[1].prompt));
});

test('applying the grid sends two settings and editing any slider resets the confirmation',()=>{
  const catalog=new content.ComponentCatalog();
  catalog.registerGrid();
  catalog.registerSlider();
  const c=new content.A2uiRendererController(catalog);
  const id='native-grid';
  assert.deepEqual(c.applyJson(read(id)),[]);
  const sent=[];
  c.setActionListener(action=>{
    if (action.type==='press') sent.push(A2uiClient.actionMessage(action).action.context);
    DemoReplies.handle('grid',action,c);
  });
  assert.deepEqual(c.changeValue(id,'volume',75),[]);
  assert.deepEqual(c.changeValue(id,'contrast',80),[]);
  c.press(id,'apply');
  assert.deepEqual(sent,[{vol:75,bright:30}]);
  assert.equal(c.resolve(id,'apply-caption','text'),'已应用');
  assert.deepEqual(c.changeValue(id,'contrast',61),[]);
  assert.equal(c.resolve(id,'apply-caption','text'),'应用设置');
});

test('returning to the gallery stops a stream and reuses one empty session without erasing history', async () => {
  const clock = new FakeClock();
  const load = createLoader({ clock });
  const core = {
    ...load('core/src/main/ets/ChatController.ets'),
    ...load('core/src/main/ets/session/SessionManager.ets')
  };
  const store = new core.InMemorySessionStore();
  const saved = new core.SessionManager(store);
  const previous = saved.create();
  const { ChatMessage, MessageRole } = load('core/src/main/ets/model/ChatMessage.ets');
  saved.replaceMessages(previous.id, [new ChatMessage('prior', MessageRole.USER, '旧对话')]);
  let cancelled = false;
  const transport = { send: () => ({ cancel: () => { cancelled = true; } }) };
  const { DemoRuntime } = createLoader({ clock, mocks: {
    '@arkgenie/core': { ...core, PreferencesSessionStore: { open: async () => store } },
    '@arkgenie/genui': { A2uiClient },
    '../pages/DemoCatalog': { createDemoCatalog: () => new content.ComponentCatalog() },
    './DemoConfig': { DemoConfig: { createTransport: () => transport } }
  } })('entry/src/main/ets/config/DemoRuntime.ets');
  await DemoRuntime.initialize({});
  const chat = DemoRuntime.getController();
  const home = chat.currentSessionId;
  assert.deepEqual(chat.messages, []);
  assert.equal(chat.switchSession(previous.id), true);
  assert.equal(chat.messages[0].content, '旧对话');
  DemoRuntime.showExamples();
  assert.equal(chat.currentSessionId, home);
  assert.equal(chat.send('活动报名'), true);
  DemoRuntime.showExamples();
  assert.equal(cancelled, true);
  assert.equal(chat.isGenerating, false);
  const nextHome = chat.currentSessionId;
  assert.notEqual(nextHome, home);
  assert.equal(chat.switchSession(home), true);
  assert.equal(chat.messages[0].content, '活动报名');
  DemoRuntime.showExamples();
  DemoRuntime.showExamples();
  assert.equal(chat.currentSessionId, nextHome);
  assert.equal(chat.sessionManager.sessions.length, 3);
});

test('reading theme is opt-in and leaves the light and dark bubble defaults independent', () => {
  const { ChatTheme } = createLoader()('chat-ui/src/main/ets/theme/ChatTheme.ets');
  const reading = ChatTheme.reading();
  assert.equal(reading.fullWidthReplies, true);
  assert.notEqual(reading.backgroundColor, reading.assistantBubbleColor);
  assert.equal(reading.backgroundColor, reading.composerBackground);
  reading.assistantBubbleColor = '#123456';
  assert.notEqual(ChatTheme.reading().assistantBubbleColor, reading.assistantBubbleColor);
  assert.equal(ChatTheme.default().fullWidthReplies, false);
  assert.equal(ChatTheme.dark().fullWidthReplies, false);
});

test('card input survives remounts but stays local to the message and resets on regeneration', () => {
  const core = createLoader()('core/src/main/ets/model/ChatMessage.ets');
  const { ChatCardCache } = createLoader({ mocks: {
    '@arkgenie/core': core, '@arkgenie/genui': content
  } })('chat-ui/src/main/ets/components/ChatCardCache.ets');
  const cache = new ChatCardCache();
  const message = new core.ChatMessage('one', core.MessageRole.ASSISTANT, reply('双卡片'));
  message.status = core.MessageStatus.DONE;
  const mount = item => cache.get(item).update(item.content, false).map(part => part.controller);
  const [packing, train] = mount(message);
  assert.deepEqual(packing.changeValue('packing', 'item', true, '/items/1'), []);
  const [again, other] = mount(message);
  assert.equal(again.resolve('packing', 'item', 'value', '/items/1'), true);
  assert.equal(other, train);
  const restored = core.ChatMessage.fromSnapshot(message.toSnapshot());
  assert.equal(mount(restored)[0].resolve('packing', 'item', 'value', '/items/1'), false);
  message.status = core.MessageStatus.SENDING;
  cache.get(message);
  message.status = core.MessageStatus.DONE;
  assert.equal(mount(message)[0].resolve('packing', 'item', 'value', '/items/1'), false);
});

test('a synchronous identical reply gets a new card even when the list skipped sending', () => {
  const load = createLoader();
  const core = load('core/src/main/ets/model/ChatMessage.ets');
  const { ChatController } = load('core/src/main/ets/ChatController.ets');
  const { ChatCardCache } = createLoader({mocks: {
    '@arkgenie/core': core, '@arkgenie/genui': content
  }})('chat-ui/src/main/ets/components/ChatCardCache.ets');
  const cache = new ChatCardCache();
  const chat = new ChatController({send(request, cb) {
    cb.onComplete(demo.reply(request));
    return {cancel() {}};
  }});
  chat.send('双卡片');
  const message = chat.messages[1];
  const mount = () => cache.get(message).update(message.content, false)[0].controller;
  for (const again of [() => chat.regenerate(), () => chat.retry(message.id)]) {
    const old = mount();
    old.changeValue('packing', 'item', true, '/items/1');
    assert.equal(mount(), old);
    again();
    assert.equal(message, chat.messages[1]);
    assert.notEqual(mount(), old);
    assert.equal(mount().resolve('packing', 'item', 'value', '/items/1'), false);
    assert.equal('generation' in message.toSnapshot(), false);
  }
});

test('offline source example puts two host references before a live checklist', () => {
  const {SOURCES_PROMPT} = content;
  const source = reply(SOURCES_PROMPT);
  const [text, card] = new ChatContentParser().update(source,false);
  assert.deepEqual(text.text.match(/\[ref_\d+\]/g), ['[ref_1]', '[ref_2]']);
  assert.match(text.text, /\| 休息点 \| 到达 \| 停留 \|/);
  assert.equal(card.surfaceId, 'packing');
  assert.equal(card.ready,true);
});
