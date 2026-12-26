const { test } = require('node:test');
const assert = require('node:assert/strict');
const { createLoader } = require('./helpers/ets-loader.cjs');
const load = createLoader();
const { MarkdownPreview } = load('chat-ui/src/main/ets/components/MarkdownPreview.ets');
const { MarkdownInlineParser: Inline } = load('chat-ui/src/main/ets/components/MarkdownInlineParser.ets');
const { StreamingMarkdownParser: Parser } = load('chat-ui/src/main/ets/components/StreamingMarkdownParser.ets');

test('preview styles incomplete inline runs without changing the final or cancelled text', () => {
  const preview = new MarkdownPreview();
  for (const [source, expected] of [
    ['请看**重点', '请看**重点**'],
    ['**正在生成*', '**正在生成**'],
    ['~~取消', '~~取消~~'],
    ['*italic  ', '*italic*  '],
    ['**见 `value', '**见 `value`**'],
    ['代码 ``a`b`', '代码 ``a`b``'],
    ['a `abc   ', 'a `abc`   '],
    ['~~完成~~ 和 **新', '~~完成~~ 和 **新**'],
    ['段落\n\n**内容', '段落\n\n**内容**'],
    ['**[文档](https://exam', '**文档**'],
    ['[标签](https://example.org/path_(中文)', '标签'],
    ['![站点](https://ex', '站点']
  ]) {
    assert.equal(preview.render(source, true), expected, source);
    assert.equal(preview.render(source, false), source);
    assert.equal(preview.render(source, true), expected);
  }
});

test('partial link destinations never become clickable or replace complete links', () => {
  const p = new MarkdownPreview();
  const url = 'https://example.com/doc?q=(A)';
  const prefix = '[链接](';
  for (let n=0; n<=url.length; n++) {
    const text = p.render(prefix + url.slice(0,n), true);
    assert.equal(text, '链接');
    assert.equal(Inline.parse(text)[0].href, '');
  }
  const done = prefix + url + ')';
  assert.equal(p.render(done,true),done);
  assert.equal(Inline.parse(p.render(done,true))[0].href,url);
  assert.equal(p.render(done + ' [第二条](https://',true),done + ' 第二条');
  assert.equal(p.render('[危险](javascript:world)', true), '[危险](javascript:world)');
  assert.equal(Inline.parse('[危险](javascript:world)')[0].href,'');
});

test('preview leaves fences, completed blocks, word punctuation and escapes alone', () => {
  const p = new MarkdownPreview();
  for (const source of ['```ts\n**x', '~~~a2ui\n{"text":"[x](https://', '````\n```\n**x',
    '`title **abc`', 'A | B\n---|---\n**unfinished|C', '***', '---', '**', 'hello _', 'abc\\*test',
    'outer\\[test](https://', '1*2', '2**3', 'x_y', 'a * b', '中文_变量', '`', '``',
    'x\n```\n[link](https://', 'finished\n', '**abc\\', '    **indented', 'x'.repeat(8193)+' **long']) {
    assert.equal(p.render(source,true),source,source.slice(0,80));
  }
});

test('preview produces the same result at each split as a new parser and after a retry', () => {
  const p = new MarkdownPreview();
  for (const src of ['后端 **中文** 和 [帮助](https://example.org/(a))\n\n```ts\n```\n~test',
    'a|b\r\n-|-:\r\n1|2\r\n\r\n~~更改~~\n\n``foo ` bar``', '***片段***\n~~~\n**foo\n~~~\n**新']) {
    for (let n=0; n<=src.length; n++) {
      assert.equal(p.render(src.slice(0,n),true),new MarkdownPreview().render(src.slice(0,n),true));
    }
    assert.equal(p.render(src,false),src);
  }
});

test('native strike spans support nested emphasis, code, links and literal escape sequences', () => {
  const parts = Inline.parse('~~旧的 **重点** `x~~y` [站点](https://example.org)~~ 新的');
  assert.ok(parts.find(x=>x.strike && x.text==='重点' && x.bold));
  assert.ok(parts.find(x=>x.strike && x.text==='x~~y' && x.code));
  assert.ok(parts.find(x=>x.strike && x.href==='https://example.org'));
  assert.equal(parts.at(-1).strike,undefined);
  for (const value of ['~~ unfinished', 'a~b', '`~~literal~~`', '~~not closed', '\\~~x~~']) {
    assert.ok(Inline.parse(value).every(span=>!span.strike));
  }
});

test('native arithmetic keeps prices, escapes, code and complex TeX intact', () => {
  const render = s => Inline.parse(s).map(t=>t.text).join('');
  assert.equal(render('约 $t = 10 / 4 = 2.5$ 小时'),'约 t = 10 / 4 = 2.5 小时');
  for(const s of ['$10 or $20', '$10 + $20', '$5.00', '$5$', '$$1+1$$', '$\\sqrt{2}$', '$x=y$', 'a $t = 10']) {
    assert.equal(render(s),s);
  }
  assert.equal(render('\\$2+3\\$'),'$2+3$');
  assert.equal(render('`$2+3$`'),'$2+3$');
});

test('brackets outside a label never become part of a later link', () => {
  for (const prefix of ['[draft] ', '[', '['.repeat(6000)]) {
    const parts=Inline.parse(prefix+'[help](https://example.com)');
    assert.equal(parts[0].text,prefix);
    assert.equal(parts[0].href,'');
    assert.equal(parts[1].text,'help');
    assert.equal(parts[1].href,'https://example.com');
  }
  const parts=Inline.parse('[v[2] `]`](https://example.com/path_(v2))');
  assert.equal(parts.map(x=>x.text).join(''),'v[2] ]');
  assert.ok(parts.every(x=>x.href==='https://example.com/path_(v2)'));
});

test('headings and thematic breaks survive reclassification at every split', () => {
  for (const src of ['前文\n标题\n===\n\n## 内容 ##\n\n***\n\nC#',
    '市场\n---\n\n- - -\n\n_ _ _\n\n* * *\n\n---\nnext', 'text\n--x\nnext\n\n段落\n---|---\nx|y',
    '段落\n\n### C#\n\n- 复选\n- - -\n```\n===\n---\n```', 'text\n--\n-|--\n\ntext\n- - -more']) {
    const stream = new Parser();
    for(let n=0;n<=src.length;n++) {
      assert.deepEqual(stream.update(src.slice(0,n)),new Parser().update(src.slice(0,n)), src.slice(0,n));
    }
  }
  const blocks = new Parser().update('大标题\n====\n\n小标题\n---\n\n* * *\n\n## C# ###\n\n***abc');
  assert.deepEqual(blocks.map(b=>[b.kind,b.level,b.text]),[
    ['heading',1,'大标题'],['heading',2,'小标题'],['divider',0,''],['heading',2,'C#'],['paragraph',0,'***abc']]);
});
