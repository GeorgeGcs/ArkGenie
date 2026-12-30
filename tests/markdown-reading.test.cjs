const { test } = require('node:test');
const assert = require('node:assert/strict');
const { createLoader } = require('./helpers/ets-loader.cjs');
const load = createLoader();
const component = name => load('chat-ui/src/main/ets/components/' + name + '.ets');
const { StreamingMarkdownParser: Parser, codeFenceReady } = component('StreamingMarkdownParser');
const { MarkdownInlineParser: Inline, MarkdownSpanCache } = component('MarkdownInlineParser');
const { MarkdownTableParser: Table, MarkdownTableWidths } = component('MarkdownTable');
const { MarkdownDocument } = component('MarkdownDocument');
const { MarkdownPreview } = component('MarkdownPreview');

test('only a confirmed closing line enables code actions during a mixed reply', () => {
  const parser = new Parser();
  const body = '~~~ts\r\n' + 'let x = 2;\r\n'.repeat(20);
  const closing = body + '~~~';
  assert.equal(codeFenceReady(parser.update(body)[0], false), false);
  const provisional = parser.update(closing)[0];
  assert.equal(codeFenceReady(provisional, true), false);
  assert.equal(codeFenceReady(provisional, false), true);
  assert.equal(codeFenceReady(parser.update(closing + 'more')[0], false), false);
  const confirmed = parser.update(closing + 'more\r\n~~~\r')[0];
  assert.ok(codeFenceReady(confirmed, true));
  assert.equal(confirmed.text, 'let x = 2;\n'.repeat(20) + '~~~more');
  assert.equal(parser.update(closing + 'more\r\n~~~\r\n\nnext')[0], confirmed);
  assert.equal(codeFenceReady(provisional, true), false);
});

test('row snapshots reuse the confirmed header and completed rows without mutating a partial row', () => {
  const parser = new Parser();
  const rows = Array.from({length: 240}, (_, i) => '|' + String(i+1).padStart(3, '0') +
    '|深圳|高铁二等座与换乘时间|¥159.00|\n');
  const text = '|编号|城市|说明|金额|\n|---:|:---|:---|---:|\n' + rows.join('');
  let splits = 0;
  const split = Table.splitRowCells;
  Table.splitRowCells = line => { splits++; return split(line); };
  const snapshots = [];
  try {
    for (let i = 0; i < text.length; i += 64) snapshots.push(parser.update(text.slice(0, i + 64)));
  } finally { Table.splitRowCells = split; }
  assert.ok(splits <= 500, String(splits));
  const header = snapshots[0][0].table.rows[0];
  const first = snapshots[1][0].table.rows[1];
  snapshots.forEach((blocks, i) => {
    assert.equal(blocks[0].table.rows[0], header);
    if (i) assert.equal(blocks[0].table.rows[1], first);
    assert.deepEqual(blocks, new Parser().update(text.slice(0, (i + 1) * 64)));
  });
  assert.deepEqual(parser.update(text.slice(0, -32) + 'x|y'), new Parser().update(text.slice(0, -32) + 'x|y'));
});

test('plain append keeps both block and inline scans linear and invalidates on structural changes', () => {
  const parser = new Parser(), spans = new MarkdownSpanCache();
  const parse = parser.parse.bind(parser), plain = Inline.plain;
  let units = 0;
  parser.parse = (value, start) => { units += value.length; return parse(value, start); };
  Inline.plain = value => { units += value.length; return plain(value); };
  const source = '中文技术文档内容'.repeat(8192);
  try {
    for (let n = 64; n <= source.length; n += 64) {
      const block = parser.update(source.slice(0, n))[0];
      const [token] = spans.update(block.text);
      assert.equal(token.text, source.slice(0, n));
      assert.ok(spans.key(token).length < 8);
    }
  } finally { Inline.plain = plain; }
  assert.ok(units + source.length < 4 * source.length, 'scanned ' + units);
  assert.equal(parser.update(source + '\n===')[0].kind, 'heading');
  assert.equal(spans.update('**正文**')[0].bold, true);
  assert.equal(spans.update('重写')[0].bold, false);
});

test('prefix equivalence survives a provisional next row, a definition, indentation, CRLF and retries', () => {
  const p = new Parser();
  for (const input of [
    '中文\n7. 第一项\n  2. 第二项\n    - [x] 三级\n> 引用\n> > 二级\n',
    '段落\n[Label]: https://example.org/a_(b) "标题"\n\n[^说明]: 第一个段落\n  补充内容\n\n尾部',
    'a|b\n-|-\n**说明**|2\n下行继续|`x|y`\n3|4|5\n\nc|d\n-|-:\n13|14\r\n> 结束',
    '|一|二|\r\n|:--|--:|\r\n|中😀文|x\\|y|\r\n\r\n~~~a2ui\r\n{}\r\n~~~\r\n正文',
    '正文\n# a\n| A | B |\n| :- | -: |\n| | | \nxx\n~~~a2ui\n[]\n~~~'
  ]) {
    for (let n = 0; n <= input.length; n++) {
      const text = input.slice(0, n);
      assert.deepEqual(p.update(text), new Parser().update(text), JSON.stringify(text));
    }
  }
  const blocks = p.update('7. 一级\n  2. 二级\n    - [x] 三级\n> 引用\n> > 二级');
  assert.deepEqual(blocks.map(b => b.depth), [0,1,2,1,2]);
  assert.equal(blocks[0].level, 7);
  assert.equal(blocks[1].level, 2);
  assert.equal(blocks[2].checked, true);
  assert.equal(blocks[4].text, '二级');
});

test('markdown-it emphasis pairing keeps link and code boundaries intact', () => {
  const tokens = Inline.parse('*斜体 **粗体** 尾部* 和 ***加粗斜体*** 和 ****四个****');
  assert.equal(tokens.map(s => s.text).join(''), '斜体 粗体 尾部 和 加粗斜体 和 四个');
  for (const text of ['粗体', '加粗斜体']) {
    assert.ok(tokens.some(s => s.text === text && s.bold && s.italic));
  }
  assert.deepEqual(Inline.parse('****a****').map(t => [t.text,t.bold,t.italic]), [['a',true,false]]);
  assert.equal(Inline.parse('abc_中文_def').map(t => t.text).join(''), 'abc_中文_def');
  const link = Inline.parse('[**帮助**](https://a.test/(v2) "第一条")')[0];
  assert.ok(link.bold && link.href === 'https://a.test/(v2)');
  assert.equal(Inline.parse('<hello+test@a.example>')[0].href, 'mailto:hello+test@a.example');
  assert.equal(Inline.parse('<https://a.test/b>')[0].href, 'https://a.test/b');
  assert.equal(Inline.parse('<https://a.test/\\x>')[0].href, '');
  assert.equal(Inline.parse('<javascript:alert(1)>')[0].href, '');
  assert.equal(Inline.parse('`<https://a.test>`')[0].href, '');
  for (const marker of ['*','_']) {
    const raw = marker.repeat(32000);
    assert.equal(Inline.parse(raw).map(s => s.text).join(''), raw);
  }
});

test('image alt text is separate from both links and optional HTTPS image requests', () => {
  for (const url of ['https://a.test/img.png','http://a.test/img.png','data:text/html,hi','file:///local']) {
    const [alt] = Inline.parse('![**地图**](' + url + ' "名称")');
    assert.equal(alt.text, '地图');
    assert.equal(alt.href, '');
    assert.equal(alt.image, url.startsWith('https:') ? url : undefined);
  }
});

test('image authorization uses the same checks in native text and the rich proxy',()=>{
  const seen=[];
  const allow=url=>{seen.push(url);return url==='https://images.test/a.png'};
  assert.equal(Inline.needsAltText('`![alt](https://b.test)`',allow),false);
  for(const url of ['data:text/html,A','file:///local','https://u@b.test/x','http://images.test/a.png']) {
    assert.ok(Inline.needsAltText('![X]('+url+')',allow));
    assert.equal(Inline.allowImage(url,allow),false);
  }
  assert.deepEqual(seen,[]);
  assert.equal(Inline.needsAltText('![地图](https://images.test/a.png "caption")',allow),false);
  assert.equal(Inline.needsAltText('![图](https://other.test/)',allow),true);
  assert.equal(Inline.allowImage('https://images.test/a.png',()=>{throw Error('denied')}),false);
  assert.deepEqual(seen,['https://images.test/a.png','https://other.test/']);
});

test('a link definition cannot shadow a host citation number',()=>{
  const doc=new MarkdownDocument();
  const text='[ref_1]\n\n[ref_1]: https://other.test/';
  const refs=doc.update([text],false,1);
  assert.equal(Inline.parse('[ref_1]',refs)[0].citation,1);
  assert.equal(Inline.parse('[ref_1]',doc.update([text],false,0))[0].href,'');
});

test('references are message-local, first definition wins and only host citations can trigger onQuote', () => {
  const doc = new MarkdownDocument();
  const before = '看[手册][ doc ]、[^b]、[^a]、[ref_1]、[ref_3]、[不存在]和`[^c]`。';
  const after = '[DOC]: https://a.test/docs "中文"\n[doc]: https://b.test/\n[^a]: 一\n  补充\n[^b]: 二\n[^c]: 三';
  assert.equal(doc.update([before, '[doc]: https://a.test'], true).links.size, 0);
  const refs = doc.update([before, after], false, 2);
  assert.deepEqual(refs.order, ['B','A']);
  assert.equal(refs.notes.get('A'), '一\n补充');
  const spans = Inline.parse(before, refs);
  assert.equal(spans.find(s => s.href).href, 'https://a.test/docs');
  assert.deepEqual(spans.filter(t => t.note).map(t => [t.text,t.note]), [['[1]','B'],['[2]','A']]);
  assert.deepEqual(spans.filter(t => t.citation).map(t => t.citation), [1]);
  assert.match(spans.map(s => s.text).join(''), /\[ref_3\]、\[不存在\]/);
  assert.equal(Inline.parse('[doc][]', refs)[0].href, 'https://a.test/docs');
  assert.equal(Inline.parse('![图][doc]', refs)[0].image, 'https://a.test/docs');
  const other = doc.update(['~~~a2ui\n' + after + '\n~~~\n' + before], false);
  assert.equal(other.links.size + other.notes.size + other.citations, 0);
  assert.equal(Inline.parse(before, other).some(t => t.note || t.href || t.citation), false);
  assert.equal(doc.update(['[x]: javascript:alert(1)'], false).links.size, 0);
});

test('active delimiter and math previews never change the stopped original or enter code blocks', () => {
  const p = new MarkdownPreview();
  for (const [text, preview] of [
    ['| 起点 | 终点 |\n|:---|', '| 起点 | 终点 |\n|:---|---|'],
    ['$$\nx^2 + y', '$$\nx^2 + y\n$$'], ['$$x + y', '$$x + y$$'], ['$$\nx\n$', '$$\nx\n$$']
  ]) {
    assert.equal(p.render(text,true), preview);
    assert.equal(p.render(text,false), text);
  }
  for (const text of ['价格 $10 + $20', '\\$$x', '~~~\n$$\nx', '~~~a2ui\n|x|y|\n|:-|',
    '`$$x`', '$$\nx\n$$', 'a|b\n-|-\n1|2', '中文\n---', '$$\nx\n$$\n正文', '$$\nx\n\n']) {
    assert.equal(p.render(text,true), text);
  }
});

test('table sizing uses stable complete rows, respects narrow viewports and caps long text', () => {
  const metrics = new MarkdownTableWidths();
  const table = {rows: [['编号','简介','金额'],['1','中文说明'.repeat(80),'1.00'], ['2','短','10.01']],align:['left','left','right']};
  const w = metrics.measure(table, 250, true);
  assert.ok(w[1] > w[0] && w[1] <= 220 && w.reduce((x,y) => x+y) > 250);
  table.rows[2][0] = '未完成'.repeat(5);
  assert.equal(metrics.measure(table, 250, true), w);
  const wide = metrics.measure(table, 960, false);
  assert.equal(Math.round(wide.reduce((x,y) => x+y)), 960);
});

test('selection pages preserve contiguous Markdown blocks and isolate large code from the next page',()=>{
  const {selectionPages}=load('rich-markdown/src/main/ets/MarkdownRenderState.ets');
  const {longArticle}=load('entry/src/main/ets/config/MarkdownSamples.ets');
  const code='~~~ts\n'+('const x = 1;\n'.repeat(600))+'~~~\n';
  for (const text of ['Title\n\n'+code+'\nMore',longArticle(100),'前言\n\n'+'# a😀\n'.repeat(100)]) {
    const offsets=new Parser().update(text).map(b=>b.offset);
    const pages=selectionPages(text,offsets);
    assert.ok(pages.length > 1);
    assert.equal(pages.join(''),text);
    let end=0;
    for (const page of pages) {
      const blocks=new Parser().update(page);
      assert.ok(blocks.length>=1 && blocks.length<=40);
      assert.ok(blocks.every(b=>b.kind!=='code'||b.closed));
      if (page.length>6144) assert.equal(blocks.length,1);
      end+=page.length;
      assert.ok(end===text.length||offsets.includes(end));
    }
  }
  assert.deepEqual(selectionPages('short',[0]),['short']);
});

test('rich renderer ignores callbacks from an old generation and retries only on replacement', () => {
  const State = load('rich-markdown/src/main/ets/MarkdownRenderState.ets').MarkdownRenderState;
  const state = new State(), version = state.update('msg-1','start',true);
  assert.equal(state.update('msg-1','start **more**',true), version);
  assert.ok(state.fail(version));
  assert.equal(state.fail(version), false);
  assert.equal(state.update('msg-1','start **more**.',true), version);
  state.update('msg-1','stop',false);
  assert.equal(state.failed, true);
  const next = state.update('msg-2','new',true);
  assert.equal(state.fail(version), false);
  assert.equal(state.failed, false);
  state.dispose();
  assert.equal(state.fail(next), false);
});

test('local copy writes the unmodified payload once and notifies only after success', async () => {
  const log = [], events = [], writes = [];
  const ui = {getPromptAction: () => ({ showToast: opts => log.push(opts.message) })};
  const pasteboard = { MIMETYPE_TEXT_PLAIN:'text/plain', createData: (type,text) => ({type,text}),
    getSystemPasteboard: () => ({setData: async data => { writes.push(data); }})};
  const { MarkdownActions: actions } = createLoader({mocks:{'@kit.BasicServicesKit':{pasteboard}}})
    ('chat-ui/src/main/ets/components/MarkdownActions.ets');
  const copy = (kind,text) => actions.copy(ui,kind,text,(...args) => events.push(args));
  const payload = 'const x = 1;\n'.repeat(400);
  assert.deepEqual(writes, []);
  assert.ok(await copy('code',payload));
  assert.deepEqual(writes, [{type:'text/plain',text:payload}]);
  pasteboard.getSystemPasteboard = () => ({setData: async () => { throw new Error('denied'); }});
  assert.equal(await copy('table','|a|b|'), false);
  assert.deepEqual(events, [['code',payload]]);
  assert.deepEqual(log, ['已复制','复制失败，请重试']);
});

test('playground sizes are measured in UTF-8 bytes and all samples support chunked replay', () => {
  const {markdownSample} = load('entry/src/main/ets/config/MarkdownSamples.ets');
  for (let index = 0; index < 7; index++) {
    const text = markdownSample(index);
    if (index >= 4) assert.equal(Buffer.byteLength(text), [10,50,100][index-4] * 1024);
    if (index === 3) assert.ok(new Parser().update(text)[1].text.length >= 4096);
    const parser = new Parser();
    const preview = new MarkdownPreview();
    let last;
    const step = text.length > 4096 ? 512 : 12;
    for (let n = 0; n < text.length; n += step) {
      const prefix = text.slice(0,n + step);
      last = parser.update(preview.render(prefix,prefix.length < text.length));
    }
    assert.deepEqual(last, new Parser().update(text));
  }
});
