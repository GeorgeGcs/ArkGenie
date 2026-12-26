const { test } = require('node:test');
const assert = require('node:assert/strict');
const { createLoader } = require('./helpers/ets-loader.cjs');
const { StreamingMarkdownParser } = createLoader()('chat-ui/src/main/ets/components/StreamingMarkdownParser.ets');

test('incremental Markdown equals fresh parsing for every streamed character including code fences', () => {
  const content = '# 标题\n\n段落😀\n第二行\n\n- 条目\n- 条目\n> 引用\n\n```ts\nlet a = 1;\n\n```\n\n末尾';
  const parser = new StreamingMarkdownParser();
  for (let i = 0; i <= content.length; i++) {
    const partial = content.slice(0, i);
    assert.deepEqual(parser.update(partial), new StreamingMarkdownParser().update(partial), `offset ${i}`);
  }
});

test('duplicate blocks have unique stable IDs and completed prefix objects are reused', () => {
  const parser = new StreamingMarkdownParser();
  const first = parser.update('same\n\nsame\n\nend');
  const next = parser.update('same\n\nsame\n\nending');
  assert.equal(new Set(next.map(block => block.id)).size, 3);
  assert.equal(first[0], next[0]);
  assert.equal(first[1], next[1]);
  assert.equal(first[2].id, next[2].id);
  assert.deepEqual(parser.update('replacement'), new StreamingMarkdownParser().update('replacement'));
  assert.deepEqual(parser.update(''), []);
});

test('fences match marker type and minimum length, and preserve shorter inner markers', () => {
  const parser = new StreamingMarkdownParser();
  const blocks = parser.update('````ts extra\n```\n~~~\nvalue\n````\n\nafter');
  assert.equal(blocks[0].kind, 'code');
  assert.equal(blocks[0].language, 'ts');
  assert.equal(blocks[0].text, '```\n~~~\nvalue');
  assert.equal(blocks[1].text, 'after');
  assert.equal(new StreamingMarkdownParser().update('~~~js\nx\n~~~text\ny\n~~~')[0].text, 'x\n~~~text\ny');
});

test('streamed fence variants equal full parsing at every character boundary', () => {
  for (const source of ['~~~js\nx\n~~~\n\nend', '````\n```\nx\n````\n\nend', '  ~~~\n  x\n y\n  ~~~\n\nend']) {
    const parser = new StreamingMarkdownParser();
    for (let i = 0; i <= source.length; i++) {
      assert.deepEqual(parser.update(source.slice(0, i)), new StreamingMarkdownParser().update(source.slice(0, i)), `offset ${i}`);
    }
  }
});

test('CR and CRLF normalize to newlines and fence indentation is removed from code', () => {
  assert.deepEqual(new StreamingMarkdownParser().update('a\r\nb\rc').map(b => b.text), ['a\nb\nc']);
  assert.equal(new StreamingMarkdownParser().update('  ~~~\n  x\n y\n  ~~~')[0].text, 'x\ny');
  assert.equal(new StreamingMarkdownParser().update('```a`b\nx')[0].kind, 'paragraph');
});

const { MarkdownInlineParser } = createLoader()('chat-ui/src/main/ets/components/MarkdownInlineParser.ets');

test('inline code matches exact backtick runs and normalizes interior newlines and spaces', () => {
  for (const [source, expected] of [['`x`', 'x'], ['``a ` b``', 'a ` b'], ['` a\nb `', 'a b']]) {
    const spans = MarkdownInlineParser.parse(source);
    assert.equal(spans.length, 1); assert.equal(spans[0].code, true); assert.equal(spans[0].text, expected);
  }
  assert.equal(MarkdownInlineParser.parse('`unfinished').map(s=>s.text).join(''), '`unfinished');
});

test('basic strong, emphasis and escapes retain native styling without changing code contents', () => {
  const spans = MarkdownInlineParser.parse('**bold *inner* end** \\*plain\\* `**code**` ***both*** snake_case');
  assert.ok(spans.some(s => s.text === 'bold ' && s.bold && !s.italic));
  assert.ok(spans.some(s => s.text === 'inner' && s.bold && s.italic));
  assert.ok(spans.some(s => s.text.includes('*plain*') && !s.italic));
  assert.ok(spans.some(s => s.text === '**code**' && s.code));
  assert.ok(spans.some(s => s.text === 'both' && s.bold && s.italic));
  assert.ok(spans.map(s=>s.text).join('').endsWith('snake_case'));
});

test('links preserve labels and only expose http, https and mailto targets', () => {
  const spans = MarkdownInlineParser.parse('[**site**](https://example.com/a_(b)?q=1) [mail](mailto:user@example.com) [bad](javascript:alert(1))');
  assert.ok(spans.some(s=>s.text==='site' && s.bold && s.href==='https://example.com/a_(b)?q=1'));
  assert.ok(spans.some(s=>s.text==='mail' && s.href==='mailto:user@example.com'));
  assert.ok(spans.some(s=>s.text==='bad' && s.href===''));
  for(const url of ['javascript:alert(1)','data:text/html,hi','file:///etc/passwd','https://example.com\n','https:\\evil','/relative']) {
    assert.equal(MarkdownInlineParser.safeLink(url),false,url);
  }
});

test('unclosed streamed markup remains visible and large input falls back to plain text', () => {
  assert.equal(MarkdownInlineParser.parse('**not finished').map(s=>s.text).join(''), '**not finished');
  const source='['.repeat(16000)+'`';
  assert.equal(MarkdownInlineParser.parse(source).map(s=>s.text).join(''),source);
  const huge='*'.repeat(131073);
  assert.deepEqual(MarkdownInlineParser.parse(huge), [{text:huge,bold:false,italic:false,code:false,href:''}]);
});
