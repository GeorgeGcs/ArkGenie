const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { createLoader } = require('./helpers/ets-loader.cjs');
const load = createLoader();
const { submitComposerDraft } = load('chat-ui/src/main/ets/components/ComposerSubmission.ets');

test('busy and empty submissions preserve the exact draft without invoking send', () => {
  const send = () => assert.fail('send must not run');
  assert.equal(submitComposerDraft('  下一问题  ', true, send), '  下一问题  ');
  assert.equal(submitComposerDraft(' \n ', false, send), ' \n ');
});

test('only accepted submissions clear a draft and exceptions leave it intact', () => {
  let draft = '  下一问题  ';
  draft = submitComposerDraft(draft, false, text => {
    assert.equal(text, '下一问题'); return false;
  });
  assert.equal(draft, '  下一问题  ');
  assert.throws(() => { draft = submitComposerDraft(draft, false, () => { throw new Error('failed'); }); }, /failed/);
  assert.equal(draft, '  下一问题  ');
  draft = submitComposerDraft(draft, false, () => true);
  assert.equal(draft, '');
});

test('stale UI busy state still preserves a rejected draft and sends once after stop', () => {
  const { ChatController } = load('core/src/main/ets/ChatController.ets');
  let sends = 0;
  const controller = new ChatController({ send() { sends++; return { cancel() {} }; } });
  controller.send('first');
  let draft = 'next';
  const send = text => controller.send(text);
  draft = submitComposerDraft(draft, false, send);
  assert.equal(draft, 'next');
  assert.equal(sends, 1);
  controller.stop();
  draft = submitComposerDraft(draft, false, send);
  assert.equal(draft, '');
  assert.equal(sends, 2);
  draft = submitComposerDraft(draft, false, send);
  assert.equal(sends, 2);
  controller.stop();
});

test('Composer keyboard and button share the guarded submission path wired to controller acceptance', () => {
  // Source wiring checks only: ArkUI input-method and reactive behavior still require a device.
  const root = path.resolve(__dirname, '..');
  const composer = fs.readFileSync(path.join(root, 'chat-ui/src/main/ets/components/Composer.ets'), 'utf8');
  const view = fs.readFileSync(path.join(root, 'chat-ui/src/main/ets/ChatView.ets'), 'utf8');
  assert.match(composer, /\.onSubmit\(\(\) => \{\s*if \(this.submitOnEnter\) \{\s*this.handleSend\(\)/);
  assert.match(composer, /\.onClick\(\(\) => \{\s*this.handleSend\(\)/);
  assert.match(composer, /this.inputText = submitComposerDraft\(this.inputText, this.isGenerating/);
  assert.match(view, /trySend: \(text: string\): boolean => \{\s*return this.controller.send\(text\)/);
});
