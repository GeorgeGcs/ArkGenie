const { test } = require('node:test');
const assert = require('node:assert/strict');
const { createLoader, FakeClock } = require('./helpers/ets-loader.cjs');

function setup() {
  const clock = new FakeClock();
  const load = createLoader({ clock });
  const { ChatController } = load('core/src/main/ets/ChatController.ets');
  const requests = [];
  const transport = {
    send(request, callbacks) {
      const task = { request, callbacks, cancelled: false };
      requests.push(task);
      return { cancel() { task.cancelled = true; task.onCancel?.(); } };
    }
  };
  const controller = new ChatController(transport);
  controller.send('hello');
  return { clock, controller, transport, requests, assistant: controller.messages[1], ChatController };
}

for (const operation of ['send', 'retry', 'regenerate']) {
  test(operation + ' cannot dispatch across a synchronous session switch', () => {
    const { controller, requests, assistant } = setup();
    const original = controller.currentSessionId;
    requests[0].callbacks.onComplete('first');
    const second = controller.newSession();
    controller.send('private');
    requests[1].callbacks.onComplete('second');
    controller.switchSession(original);
    const event = operation === 'send' ? 'message.sent' : 'message.retry';
    const subscription = controller.eventBus.on(event, () => {
      subscription.unsubscribe();
      controller.switchSession(second);
      controller.send('continue');
    });
    if (operation === 'send') controller.send('one more');
    else if (operation === 'retry') controller.retry(assistant.id);
    else controller.regenerate();
    assert.equal(requests.length, 3);
    assert.deepEqual(requests[2].request.messages.map(m => m.content), ['private', 'second', 'continue']);
    requests[2].callbacks.onComplete('ok');
    assert.equal(controller.messages.at(-1).content, 'ok');
    controller.switchSession(original);
    assert.equal(controller.messages.at(-1).status, 'cancelled');
  });
}

test('initial persistence and message listeners can stop a request before transport starts', () => {
  for (const type of ['storage.error', 'message.sent']) {
    const { controller, requests, clock } = setup();
    controller.stop();
    const store = controller.sessionManager.store;
    const save = store.save;
    if (type === 'storage.error') store.save = () => { throw new Error('unavailable'); };
    controller.eventBus.on(type, () => { store.save = save; controller.stop(); });
    controller.send('cancel');
    assert.equal(requests.length, 1);
    assert.equal(controller.isGenerating, false);
    assert.equal(controller.messages.at(-1).status, 'cancelled');
    assert.equal(clock.tasks.size, 0);
  }
});

test('sent listeners cannot replace the wire snapshot or start a second send', () => {
  const { controller, requests } = setup();
  controller.stop();
  let nested;
  const subscription = controller.eventBus.on('message.sent', e => {
    subscription.unsubscribe();
    e.payload.attachments[0].name = 'changed';
    controller.messages.at(-2).content = 'changed';
    nested = controller.send('nested');
  });
  controller.sendWithAttachments('first', [{kind:'file', name:'original', uri:'sandbox:item'}]);
  assert.equal(nested, false);
  assert.equal(requests.length, 2);
  assert.equal(requests[1].request.messages.at(-1).content, 'first');
  assert.equal(requests[1].request.messages.at(-1).attachments[0].name, 'original');
  requests[1].callbacks.onComplete('done');
  assert.equal(controller.messages.some(m => m.isStreaming), false);
});

test('a cancellation listener cannot leave a stream running in a departing session', () => {
  const { controller, requests } = setup();
  let nested;
  controller.eventBus.on('message.cancelled', () => { nested = controller.send('old'); });
  controller.newSession();
  assert.equal(nested, false);
  assert.equal(controller.send('next'), true);
  assert.equal(requests.length, 2);
  assert.deepEqual(requests[1].request.messages.map(m => m.content), ['next']);
});

test('stopping from a chunk listener leaves the next stream its own timer', () => {
  const { controller, requests, clock } = setup();
  const sub = controller.eventBus.on('message.chunk', () => {
    sub.unsubscribe();
    controller.stop();
    controller.send('next');
  });
  requests[0].callbacks.onChunk('old');
  requests[1].callbacks.onChunk('new');
  clock.tick(50);
  assert.equal(controller.messages.at(-1).content, 'new');
});

test('send reports acceptance and rejects busy, empty or disabled input', () => {
  const { controller, requests } = setup();
  assert.equal(controller.send('next'), false);
  assert.equal(controller.sendWithAttachments('next', []), false);
  assert.equal(requests.length, 1);
  controller.stop();
  assert.equal(controller.send('   '), false);
  controller.inputEnabled = false;
  assert.equal(controller.send('next'), false);
  controller.inputEnabled = true;
  assert.equal(controller.send('next'), true);
  assert.equal(requests.length, 2);
});

for (const terminal of ['stop', 'complete', 'error']) {
  test(`storage failure cannot prevent ${terminal} from settling the request`, () => {
    const { clock, requests, assistant, controller } = setup();
    const events = [];
    controller.eventBus.onAny(event => events.push(event));
    const store = controller.sessionManager.store;
    const save = store.save.bind(store);
    store.save = () => { throw new Error('disk full'); };
    const callbacks = requests[0].callbacks;
    callbacks.onChunk('A'); clock.tick(50); callbacks.onChunk('tail');
    requests[0].onCancel = () => {
      callbacks.onChunk('cancel-late'); callbacks.onComplete('wrong');
    };
    assert.doesNotThrow(() => {
      if (terminal === 'stop') controller.stop();
      else if (terminal === 'complete') callbacks.onComplete('Atail');
      else callbacks.onError(new Error('network down'));
    });
    assert.equal(controller.isGenerating, false);
    assert.equal(assistant.status, { stop: 'cancelled', complete: 'done', error: 'error' }[terminal]);
    assert.equal(assistant.content, 'Atail');
    if (terminal === 'stop') assert.equal(requests[0].cancelled, true);
    assert.equal(clock.tasks.size, 0);
    assert.equal(events.filter(event => event.type === 'storage.error').length, 1);
    assert.match(events.find(event => event.type === 'storage.error').payload.message, /disk full/);
    callbacks.onChunk('late'); callbacks.onComplete('wrong'); callbacks.onError(new Error('late'));
    clock.tick(1000);
    assert.equal(assistant.content, 'Atail');
    store.save = save;
    controller.persistCurrent();
    assert.equal(store.load()[0].messages[1].content, 'Atail');
    assert.equal(controller.send('next'), true);
    callbacks.onComplete('stale');
    assert.equal(controller.isGenerating, true);
  });
}

test('cancel may synchronously switch sessions without losing the original persisted tail', () => {
  const { controller, requests, assistant, clock } = setup();
  const sessionId = controller.currentSessionId;
  const events = [];
  controller.eventBus.onAny(event => events.push(event));
  requests[0].callbacks.onChunk('tail');
  requests[0].onCancel = () => { controller.newSession(); };
  controller.stop();
  assert.notEqual(controller.currentSessionId, sessionId);
  assert.equal(assistant.status, 'cancelled');
  const saved = controller.sessionManager.store.load().find(session => session.id === sessionId);
  assert.equal(saved.messages[1].content, 'tail');
  assert.equal(saved.messages[1].status, 'cancelled');
  assert.equal(events.find(event => event.type === 'message.cancelled').sessionId, sessionId);
  assert.equal(clock.tasks.size, 0);
});

test('terminal events retain request session identity when listeners switch sessions', () => {
  const { controller, requests, assistant } = setup();
  const sessionId = controller.currentSessionId;
  const events = [];
  controller.eventBus.on('message.received', () => controller.newSession());
  controller.eventBus.onAny(event => events.push(event));
  requests[0].callbacks.onComplete('done');
  assert.notEqual(controller.currentSessionId, sessionId);
  for (const type of ['message.received', 'message.completed']) {
    const event = events.find(event => event.type === type);
    assert.equal(event.sessionId, sessionId);
    assert.equal(event.messageId, assistant.id);
  }
});

test('storage-error listener may start a new session without retargeting old completion', () => {
  const { controller, requests, assistant } = setup();
  const sessionId = controller.currentSessionId;
  const store = controller.sessionManager.store;
  const save = store.save.bind(store);
  store.save = () => { throw new Error('unavailable'); };
  const events = [];
  controller.eventBus.onAny(event => events.push(event));
  controller.eventBus.on('storage.error', () => {
    store.save = save;
    controller.newSession();
    controller.send('new question');
  });
  requests[0].callbacks.onComplete('done');
  assert.equal(controller.isGenerating, true);
  assert.notEqual(controller.currentSessionId, sessionId);
  assert.equal(controller.messages[0].content, 'new question');
  const event = events.find(event => event.type === 'message.completed');
  assert.equal(event.sessionId, sessionId);
  assert.equal(event.messageId, assistant.id);
  controller.stop();
});

test('initial save and error observer failures do not mask a synchronous transport failure', () => {
  const { controller } = setup();
  controller.stop();
  controller.sessionManager.store.save = () => { throw new Error('disk full'); };
  const events = [];
  controller.eventBus.onAny(event => events.push(event));
  controller.eventBus.on('storage.error', () => { throw new Error('observer failed'); });
  let attempts = 0;
  controller.setTransport({ send() { attempts++; throw new Error('transport failed'); } });
  assert.equal(controller.send('next'), true);
  assert.equal(attempts, 1);
  assert.equal(controller.isGenerating, false);
  assert.equal(controller.messages.at(-1).status, 'error');
  assert.deepEqual(events.map(event => event.type), ['storage.error', 'message.sent', 'storage.error', 'error']);
});

test('scheduled storage errors are reported without stopping streaming', () => {
  const { clock, requests, controller, assistant } = setup();
  const errors = [];
  controller.eventBus.on('storage.error', event => errors.push(event));
  controller.sessionManager.store.save = () => { throw new Error('unavailable'); };
  requests[0].callbacks.onChunk('A');
  assert.doesNotThrow(() => clock.tick(550));
  assert.equal(errors.length, 1);
  assert.equal(controller.isGenerating, true);
  requests[0].callbacks.onChunk('B');
  assert.doesNotThrow(() => controller.stop());
  assert.equal(assistant.content, 'AB');
  assert.equal(requests[0].cancelled, true);
  assert.equal(clock.tasks.size, 0);
});

test('each 50ms window appends more chunks, including Chinese and emoji', () => {
  const { clock, requests, assistant } = setup();
  for (const [i, chunk] of ['A', '你好', '😀', 'B'].entries()) {
    requests[0].callbacks.onChunk(chunk);
    clock.tick(49);
    assert.equal(assistant.content, ['A', '你好', '😀', 'B'].slice(0, i).join(''));
    clock.tick(1);
  }
  assert.equal(assistant.content, 'A你好😀B');
});

test('bursts coalesce and completion cancels the outstanding timer', () => {
  const { clock, requests, assistant, controller } = setup();
  const cb = requests[0].callbacks;
  cb.onChunk('A'); cb.onChunk('B');
  assert.equal(clock.tasks.size, 1);
  cb.onComplete('AB'); clock.tick(100);
  assert.equal(assistant.content, 'AB');
  assert.equal(assistant.status, 'done');
  assert.equal(controller.isGenerating, false);
  assert.equal(clock.tasks.size, 0);
});

test('stop after an earlier flush preserves the unflushed tail and persists it', () => {
  const { clock, requests, assistant, controller } = setup();
  requests[0].callbacks.onChunk('A'); clock.tick(50);
  requests[0].callbacks.onChunk('B'); controller.stop();
  assert.equal(assistant.content, 'AB');
  assert.equal(assistant.status, 'cancelled');
  assert.equal(requests[0].cancelled, true);
  assert.equal(controller.sessionManager.current.toSnapshot().messages[1].content, 'AB');
  assert.equal(clock.tasks.size, 0);
});

test('transport cancellation callbacks cannot overwrite stopped content', () => {
  const { requests, assistant, controller } = setup();
  requests[0].callbacks.onChunk('A');
  requests[0].onCancel = () => {
    requests[0].callbacks.onChunk('late');
    requests[0].callbacks.onComplete('wrong');
  };
  controller.stop();
  assert.equal(assistant.content, 'A');
  assert.equal(assistant.status, 'cancelled');
});

test('error after an earlier flush preserves the buffered tail', () => {
  const { clock, requests, assistant, controller } = setup();
  const cb = requests[0].callbacks;
  cb.onChunk('A'); clock.tick(50); cb.onChunk('B'); cb.onError(new Error('offline'));
  assert.equal(assistant.content, 'AB');
  assert.equal(assistant.status, 'error');
  assert.equal(assistant.errorText, 'offline');
  assert.equal(controller.isGenerating, false);
  assert.equal(clock.tasks.size, 0);
});

test('stop then immediately send: a new request gets its own flush timer', () => {
  const { clock, requests, controller } = setup();
  requests[0].callbacks.onChunk('old'); clock.tick(20); controller.stop();
  controller.send('next');
  const next = controller.messages[3];
  requests[1].callbacks.onChunk('new');
  clock.tick(30); assert.equal(next.content, '');
  clock.tick(20); assert.equal(next.content, 'new');
  requests[0].callbacks.onChunk('late');
  requests[0].callbacks.onError(new Error('late'));
  requests[0].callbacks.onComplete('late');
  assert.equal(next.content, 'new');
  assert.equal(controller.isGenerating, true);
});

test('retrying the same message ignores stale callbacks and preserves only new text', () => {
  const { clock, requests, controller, assistant } = setup();
  requests[0].callbacks.onChunk('old'); controller.stop();
  controller.retry(assistant.id);
  requests[0].callbacks.onComplete('stale');
  requests[1].callbacks.onChunk('new'); clock.tick(50);
  assert.equal(assistant.content, 'new');
  requests[1].callbacks.onComplete('new');
  assert.equal(assistant.status, 'done');
});

test('switching sessions cancels the old request and keeps the tail in the old session', () => {
  const { clock, requests, controller, assistant } = setup();
  const oldId = controller.currentSessionId;
  requests[0].callbacks.onChunk('A'); clock.tick(50); requests[0].callbacks.onChunk('B');
  controller.newSession();
  requests[0].callbacks.onChunk('late'); clock.tick(100);
  assert.equal(controller.messages.length, 0);
  assert.equal(assistant.content, 'AB');
  controller.switchSession(oldId);
  assert.equal(controller.messages[1].content, 'AB');
});

test('clear cancels pending flushes and late completion cannot resurrect messages', () => {
  const { clock, requests, controller } = setup();
  requests[0].callbacks.onChunk('A'); controller.clear();
  requests[0].callbacks.onComplete('A'); clock.tick(100);
  assert.deepEqual(controller.messages, []);
  assert.equal(clock.tasks.size, 0);
});

test('synchronous transport completion and thrown send both settle the controller', () => {
  const { ChatController, clock } = setup();
  const instant = new ChatController({ send(_request, cb) {
    cb.onChunk('A'); cb.onComplete('A'); return { cancel() {} };
  } });
  instant.send('test');
  assert.equal(instant.messages[1].content, 'A');
  assert.equal(instant.isGenerating, false);
  assert.equal(clock.tasks.size, 0);
  const broken = new ChatController({ send() { throw new Error('failure'); } });
  broken.send('test');
  assert.equal(broken.messages[1].status, 'error');
  assert.equal(broken.isGenerating, false);
});

test('retry history excludes later turns while preserving local messages', () => {
  const { controller, requests, assistant } = setup();
  requests[0].callbacks.onComplete('first');
  controller.send('future question'); requests[1].callbacks.onComplete('future answer');
  const ids = controller.messages.map(m => m.id);
  controller.retry(assistant.id);
  assert.deepEqual(requests[2].request.messages.map(m => m.content), ['hello']);
  assert.deepEqual(controller.messages.map(m => m.id), ids);
  assert.equal(controller.messages[3].content, 'future answer');
});

test('context budgets keep whole recent turns and system prompt without trimming local history', () => {
  const { controller, requests } = setup();
  requests[0].callbacks.onComplete('first');
  controller.send('second'); requests[1].callbacks.onComplete('answer');
  controller.setContextPolicy({ maxRounds: 2, maxCharacters: 100 });
  controller.send('third');
  assert.deepEqual(requests[2].request.messages.map(m => m.content), ['second', 'answer', 'third']);
  requests[2].callbacks.onComplete('third answer');
  controller.setContextPolicy({ maxCharacters: 1 });
  controller.send('latest oversized question');
  assert.deepEqual(requests[3].request.messages.map(m => m.content), ['latest oversized question']);
  assert.equal(controller.messages.length, 8);
  assert.throws(() => controller.setContextPolicy({ maxRounds: 0 }), /positive integers/);
  const withSystem = new controller.constructor({ send(request, cb) {
    assert.deepEqual(request.messages.map(m => m.content), ['system', 'question']);
    cb.onComplete('ok'); return { cancel() {} };
  } }, 'system');
  withSystem.setContextPolicy({ maxCharacters: 1 }); withSystem.send('question');
});

test('stream UI updates are independent of snapshot frequency, and stop persists the full tail', () => {
  const { controller, requests, clock } = setup();
  const store = controller.sessionManager.store;
  let saves = 0;
  const save = store.save.bind(store);
  store.save = snapshot => { saves++; save(snapshot); };
  for (let i = 0; i < 10; i++) {
    requests[0].callbacks.onChunk('字'); clock.tick(50);
  }
  assert.equal(controller.messages[1].content, '字'.repeat(10));
  assert.equal(saves, 0);
  clock.tick(50); assert.equal(saves, 1);
  requests[0].callbacks.onChunk('尾部'); controller.stop();
  assert.equal(store.load()[0].messages[1].content, '字'.repeat(10) + '尾部');
  assert.equal(store.load()[0].messages[1].status, 'cancelled');
  assert.equal(clock.tasks.size, 0);
});

test('explicit controller persist includes buffered content before the next UI tick', () => {
  const { controller, requests, clock } = setup();
  requests[0].callbacks.onChunk('buffered');
  controller.persistCurrent();
  assert.equal(controller.sessionManager.store.load()[0].messages[1].content, 'buffered');
  controller.newSession(); clock.tick(1000);
  const old = controller.sessionManager.sessions.find(s => s.messages.length > 0);
  assert.equal(old.messages[1].content, 'buffered');
});
