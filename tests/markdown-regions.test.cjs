const { test } = require('node:test');
const assert = require('node:assert/strict');
const { createLoader } = require('./helpers/ets-loader.cjs');
const load = createLoader();
const component = name => load('chat-ui/src/main/ets/components/' + name + '.ets');
const { MarkdownDocument } = component('MarkdownDocument');
const { MarkdownRuns } = component('MarkdownRuns');
const { MarkdownNavigation } = component('MarkdownOutline');
const { MarkdownInlineParser: Inline } = component('MarkdownInlineParser');
const { MarkdownExport } = component('MarkdownExport');
const { MarkdownRenderState } = load('rich-markdown/src/main/ets/MarkdownRenderState.ets');
const deny = () => false;

test('late definitions and disallowed images only affect their own blocks', () => {
  const doc = new MarkdownDocument(), groups = new MarkdownRuns();
  const intro = '## 骑行\r\n\r\n读这里[^a]\r\n\r\n$$\r\nE=mc^2\r\n$$\r\n\r\n';
  const tail = '![地图](https://example.invalid/a.png)\r\n\r\n[^a]: 一条注释\r\n';
  const input = intro + tail;
  const runs = groups.update(input, false, doc.update([input], false), deny);
  assert.deepEqual(runs.map(r => r.native), [false, true, false, true]);
  assert.equal(runs.map(r => r.text).join(''), input);
  for (const run of runs) assert.equal(input.replace(/\r\n/g, '\n').slice(run.start).startsWith(run.text.replace(/\r\n/g, '\n')), true);
  const ref = '[链接][s]';
  assert.equal(groups.update(ref, false, doc.update([ref, '[s]: https://example.org'], false), deny)[0].native, true);
  const safe = '图片 ![图](https://example.invalid/route.png)';
  assert.equal(groups.update(safe, false, doc.update([safe], false), () => true)[0].native, false);
  assert.equal(groups.update(safe, false, doc.update([safe], false), deny)[0].native, true);
});

test('local and ambiguous image destinations never reach the rich loader', () => {
  const doc = new MarkdownDocument(), groups = new MarkdownRuns();
  const first = '## 第一段\n\n';
  const last = '$$\nx = y\n$$';
  for (const target of ['(file:///a)', '  (ReSource://a)', '(data:image/png;base64,Zg==)',
    '(&#x66;ile:///a)', '(&#36;rawfile(a))', '(https://images.test/a =300x200)',
    '(https://images.test/a\nfile:///a)', '\n (data:,text)']) {
    const source = first + '![行程图]' + target + '\n\n' + last;
    const runs = groups.update(source, false, doc.update([source], false), () => true);
    assert.deepEqual(runs.map(r => r.native), [false, true, false], target);
    assert.equal(runs.map(r => r.text).join(''), source);
  }
  assert.equal(Inline.needsAltText('![地图] (https://other.test/a)', deny), true);
  assert.equal(Inline.needsAltText('![地图](file:///local =200x100)', deny), true);
});

test('cross-card navigation numbers repeated headings and leaves external actions isolated', () => {
  const doc = new MarkdownDocument(), events = [];
  const nav = new MarkdownNavigation(node => events.push(node?.key));
  const before = '## 说明\n\n[继续](#说明-1-1) [坏目标](#%ZZ) [来源](https://example.org)';
  const after = '## **说明**\n\n## 说明-1\n\n下划线 _A B_\n---';
  const refs = doc.update([before, after], false, 0, nav);
  assert.deepEqual(refs.outline.headings.map(h => h.key), ['说明', '说明-1', '说明-1-1', '下划线-a-b']);
  const anchor = refs.outline.get('说明-1-1');
  assert.equal(anchor.slot, 1);
  assert.equal(anchor.offset, after.indexOf('## 说明-1'));
  const spans = Inline.parse(before, refs);
  assert.equal(spans.filter(span => span.anchor).length, 1);
  assert.equal(spans.find(span => span.anchor).href, '');
  assert.equal(spans.filter(span => span.href).length, 1);
  assert.equal(refs.outline.fragment('#' + encodeURIComponent('说明')), '说明');
  nav.jump(anchor);
  nav.back();
  nav.back();
  assert.deepEqual(events, ['说明-1-1', undefined]);
  assert.equal(doc.update(['[找不到](#说明)'], false, 0, nav).outline.get('说明'), undefined);
  assert.equal(Inline.safeLink('#说明'), false);
});

test('TSV keeps physical row and column counts, neutralizes formula prefixes and retains quoted text', () => {
  const source = '| 阶段 | 说明 |\n|---|---|\n| **桥** | 木桥 \\| 山路 |\n| `a|b` | "中文" |\n| =1+2 | @name |\n| +3 | -4 |';
  assert.equal(MarkdownExport.fromSource(source),
    '阶段\t说明\n桥\t木桥 | 山路\na|b\t"中文"\n\'=1+2\t\'@name\n\'+3\t\'-4');
  assert.equal(MarkdownExport.escapeCell('\t =SUM()\nA\rB'), "'\\t =SUM()\\nA\\rB");
  assert.equal(MarkdownExport.escapeCell('  \x01@name'), "'  \x01@name");
  assert.equal(MarkdownExport.fromSource('not a table'), '');
  assert.equal(MarkdownExport.fromSource(source + '\n\nnot a row'), '');
});

test('incomplete fences do not disable confirmed code or let instructions escape a tilde fence', () => {
  const doc = new MarkdownDocument(), groups = new MarkdownRuns();
  const first = '```ts\none()\n```\n\n';
  const update = (s, streaming = true) => groups.update(s, streaming, doc.update([s], streaming), deny);
  const start = update(first)[0];
  const rows = update(first + '```ts\ntwo(');
  assert.equal(rows[0], start);
  assert.deepEqual(rows.map(r => [r.native, r.streaming]), [[false, false], [true, true]]);
  assert.equal(update(first + '```ts\ntwo(\n```', true).at(-1).streaming, true);
  assert.equal(update(first + '```ts\ntwo(', false).at(-1).native, true);
  const final = update(first + first + '续文\n\n第二段\n\n第三段');
  assert.deepEqual(final.map(r => [r.text,r.streaming]), [[first + first,false],['续文\n\n第二段\n\n第三段',true]]);
  assert.equal(update('```ts\none(',false)[0].native,true);
  const tilde = '~~~~text\n```a2ui\n{}\n```\n~~~~\n';
  assert.equal(update(tilde, false).length, 1);
  assert.equal(update(tilde, false)[0].native, true);
  assert.equal(update('正文\n\n```md\n[^n]: 文本\n```\n', false)[0].native, false);
});

test('keep lists and multi-paragraph display math whole, bound the number of mounted regions', () => {
  const doc = new MarkdownDocument(), groups = new MarkdownRuns();
  const list = '- 甲\n- ![乙](https://img.invalid/b)\n- 丙\n\n';
  const math = '$$\nx=1\n\n+y\n$$\n\n';
  const text = list + math + '$rawfile(bad)\n\n';
  const update = s => groups.update(s, false, doc.update([s], false), deny);
  assert.deepEqual(update(text).map(r => r.text), [list, math, '$rawfile(bad)\n\n']);
  const many = text.repeat(20);
  assert.equal(update(many).length, 1);
  assert.equal(update(many)[0].text, many);
  assert.equal(update(many)[0].native, true);
});

test('a replaced chunk invalidates stale parser callbacks even if the message id stays unchanged', () => {
  const state = new MarkdownRenderState();
  const a = state.update('a', 'old', true);
  assert.equal(state.accepts(a), true);
  const b = state.update('a', 'new', true);
  assert.equal(state.accepts(a), false);
  assert.equal(state.fail(a), false);
  assert.equal(state.accepts(b), true);
  state.dispose();
  assert.equal(state.accepts(b), false);
});

test('adding, rewriting and removing definitions across slots only revisits dependent decisions', t => {
  const groups = new MarkdownRuns(), doc = new MarkdownDocument(), calls = [];
  const source = '开头 [指南][a]\n\n![线路](https://example.org/r)\n\n旁注[^ B ]\n\n结尾 [说明][c]';
  const update = extra => groups.update(source, false, doc.update([source, extra], false), policy);
  const policy = url => { calls.push(url); return true; };
  const one = '[a]: https://example.org/a\n';
  const first = update(one);
  assert.deepEqual(first.map(r => r.native), [true, false, false]);
  const parse = t.mock.method(Inline, 'parse');
  const seen = () => parse.mock.calls.filter(c => c.arguments[0].includes('旁注') || c.arguments[0].includes('结尾') ||
    c.arguments[0].includes('开头')).map(c => c.arguments[0]);
  const note = one + '\n[^b]: 说明\n';
  const second = update(note);
  assert.equal(first[0], second[0]);
  assert.deepEqual(second.map(r => r.native), [true, false, true, false]);
  assert.deepEqual(seen(), ['旁注[^ B ]']);
  update(note.replace('说明', '更新'));
  update(note + '\n[unrelated]: https://example.org/u\n');
  assert.deepEqual(seen(), ['旁注[^ B ]']);
  assert.equal(update(one).length, 3);
  assert.deepEqual(seen(), ['旁注[^ B ]', '旁注[^ B ]']);
  assert.deepEqual(calls, ['https://example.org/r']);
  assert.deepEqual(update('[c]: https://example.org/c').map(r => r.native), [false, false, true]);
  assert.deepEqual(seen().slice(-2), ['开头 [指南][a]', '结尾 [说明][c]']);
  const replaced = '![新图](https://example.org/v) [c]';
  groups.update(replaced, false, doc.update([replaced, one], false), policy);
  assert.equal(Array.from(groups.mentions.values()).every(blocks => Array.from(blocks).every(b => b.text === replaced)), true);
});

test('emphasis cannot merge fragment or reference spans with adjacent plain text', () => {
  const doc = new MarkdownDocument(), nav = new MarkdownNavigation(() => {});
  const before = '沿湖骑行 **26 公里**。查看[路段明细](#路段明细)与补给点。[^estimate]';
  const after = '### 路段明细\n\n[^estimate]: 同一条回复\n\n[r]: https://example.org';
  const refs = doc.update([before, after], false, 0, nav);
  const spans = Inline.parse(before, refs);
  const anchor = spans.find(s => s.anchor);
  assert.equal(anchor.text, '路段明细');
  assert.equal(refs.outline.get(anchor.anchor).slot, 1);
  assert.equal(spans.at(-2).text, '与补给点。');
  assert.equal(spans.at(-1).note, 'ESTIMATE');
  const next = Inline.parse('**路线**[站点](#路段明细)[说明](#路段明细)终点', refs);
  assert.deepEqual(next.filter(s => s.anchor).map(s => s.text), ['站点', '说明']);
  assert.deepEqual(Inline.parse('**查**看[资料][r]。', refs).filter(p => p.reference).map(p => p.text), ['资料']);
});

test('finishing images, code and tables preserves the renderer, replacing the message invalidates it', () => {
  const state = new MarkdownRenderState();
  const image = '![greenway](https://img.invalid/ride.svg) ';
  const initial = state.update('photo', image, true);
  assert.equal(state.update('photo', image + 'more', true), initial);
  assert.equal(state.update('photo', image + 'more.', false), initial);
  assert.equal(state.update('photo', image + 'more.', false), initial);
  assert.equal(state.accepts(initial), true);
  const changed = state.update('photo', image + 'edit', false);
  assert.notEqual(changed, initial);
  assert.equal(state.fail(initial), false);
  for (const source of ['| a |\n|---|\n| 1 |', '```ts\none()\n```']) {
    const open = state.update('same', source, true);
    assert.equal(state.update('same', source, false), open);
    const changed = state.update('same', source + ' revised', false);
    assert.notEqual(changed, open);
    assert.equal(state.fail(open), false);
  }
  const active = state.update('same', image, true);
  assert.notEqual(state.update('other', image, false), active);
});

test('number a pending footnote without enabling it until its definition arrives beyond the card', () => {
  const doc = new MarkdownDocument(), groups = new MarkdownRuns();
  const first = '说明[^estimate]\n\n```ts\n[^estimate]\n```\n\n公式 $a=2$';
  const pending = doc.update([first], false, 0, undefined, false, true);
  const read = refs => Inline.parse('说明[^estimate]',refs);
  assert.equal(read(pending).map(s=>s.text).join(''),'说明[1]');
  assert(!read(pending).some(s=>s.note));
  const a = groups.update(first,false,pending,deny);
  assert.deepEqual(a.map(r=>r.native),[true,false]);
  const final = doc.update([first,'[^estimate]: 区间细则'],false);
  assert.equal(read(final).find(s=>s.note).text,'[1]');
  const b = groups.update(first,false,final,deny);
  assert.equal(a[1],b[1]);
  const stopped = doc.update([first],false);
  assert.equal(read(stopped).map(s=>s.text).join(''),'说明[^estimate]');
  assert.equal(groups.update(first,false,stopped,deny)[0].native,false);
});

test('a long enhanced article renders the first chapter without splitting math, code or quoted headings', () => {
  const doc = new MarkdownDocument(), groups = new MarkdownRuns();
  const initial = '开篇\r\n\r\n'+'段落\r\n\r\n'.repeat(236);
  const opaque = '```md\r\n\r\n## not a title\r\n```\r\n\r\n$$\r\n\r\n## inside math\r\n$$\r\n\r\n> ## quote\r\n\r\n';
  const next = '## 次日\r\n\r\n'+'正文\r\n\r\n'.repeat(4000);
  const source = initial + opaque + next;
  const parts = groups.update(source,false,doc.update([source],false),deny);
  assert.equal(parts.length,2);
  assert.deepEqual(parts.map(r=>r.text),[initial+opaque,next]);
  assert.ok(parts.every(r=>!r.native && !r.streaming));
  assert.equal(parts[1].start,(initial+opaque).replace(/\r\n/g,'\n').length);
  const single = '```md\n' + 'a\n\n## hi\n'.repeat(3000) + '```';
  assert.equal(groups.update(single,false,doc.update([single],false),deny).length,1);
});

test('keep the confirmed prefix mounted while more code arrives and when the stream closes', () => {
  const state = new MarkdownRenderState();
  const image = '![图](https://example.org/img.svg)\n\n';
  const code = '```ts\nconst a = 42;\n```\n\n';
  const start = state.update('reply', image, true, true);
  const ready = state.update('reply', image + code, false, true);
  assert.equal(ready, start);
  assert.ok(state.accepts(ready));
  let source = image + code;
  for (let i = 0; i < 8; i++) {
    source += '追加说明\n\n' + code;
    assert.equal(state.update('reply', source, false, true), ready);
  }
  assert.equal(state.update('reply', source + '结束', false, false), ready);
  const edit = state.update('reply', source + '结束后编辑', false, false);
  assert.notEqual(edit, ready);
  assert.notEqual(state.update('reply', code, false, true), edit);
  assert.ok(state.fail(state.update('reply', code, false, true)));
  state.update('reply', code + code, false, true);
  assert.equal(state.failed, false);
  const prose = state.update('reply', 'inline ``` marker\n\n', false, true);
  assert.equal(state.update('reply', 'inline ``` marker\n\n' + code, false, true), prose);
});

test('streaming a long article only rebuilds its leading renderer for the chapter split', () => {
  const { longArticle } = load('entry/src/main/ets/config/MarkdownSamples.ets');
  const doc = new MarkdownDocument(), groups = new MarkdownRuns();
  const source = longArticle(100);
  const state = new MarkdownRenderState();
  let first;
  for (let i = 1024; i < source.length + 1024; i += 1024) {
    const text = source.slice(0, i);
    const receiving = text.length !== source.length;
    const runs = groups.update(text, receiving, doc.update([text], receiving), deny);
    assert.equal(runs.map(run => run.text).join(''), text);
    const prefix = runs[0];
    assert.equal(prefix.native, false);
    const version = state.update('article', prefix.text, prefix.streaming, receiving);
    if (!first) first = version;
    if (receiving) assert.equal(version, first);
    else assert.equal(version, first + 1);
  }
});

test('keep image paragraphs mounted when more fences trigger lazy groups', () => {
  const doc = new MarkdownDocument(), runs = new MarkdownRuns();
  const allow = () => true;
  const photo = '## 相册\n\n![路线](https://example.org/park.svg) 沿湖\n\n';
  const update = (text, pending) => runs.update(text, pending, doc.update([text], pending), allow);
  const first = update(photo, true)[0];
  let source = photo;
  for (let n = 0; n < 10; n++) {
    source += '```ts\nconst step = ' + n + ';\n```\n\n说明\n\n';
    const batch = update(source, true);
    assert.equal(batch[0], first);
    assert.equal(first.text, photo);
    assert.equal(batch.map(r => r.text).join(''), source);
    assert.ok(batch.every(r => !r.native));
  }
  assert.equal(update(source, false)[0], first);
  assert.equal(first.text, photo);
  const gallery = photo.repeat(40);
  const parts = update(gallery, false);
  assert.ok(parts.length <= 5 && parts.every(r => !r.native));
  assert.equal(parts.map(r => r.text).join(''), gallery);
  const mixed = (photo + '注解\n\n[^i]: 说明\n\n').repeat(8);
  const full = update(mixed, false);
  assert.equal(full.length, MarkdownRuns.LIMIT);
  assert.equal(full.map(r => r.text).join(''), mixed);
  assert.ok(full.some(r => !r.native));
});

test('a group at the top is only a placeholder until the requested heading has settled', () => {
  const { FakeClock } = require('./helpers/ets-loader.cjs');
  const clock = new FakeClock();
  const { MarkdownViewport } = createLoader({ clock })('chat-ui/src/main/ets/components/MarkdownViewport.ets');
  let y = 15, row = 512, reads = 0;
  const viewport = new MarkdownViewport({
    currentOffset: () => ({ yOffset: y }),
    scrollTo: p => { y = p.yOffset; },
    scrollBy: (_, dy) => { y += dy; }
  });
  const rect = (top, height) => ({ windowOffset: { y: 200 + top * 2 }, size: { height } });
  const ui = {
    px2vp: px => px / 2,
    getComponentUtils: () => ({
      getRectangleById(id) {
        if (id === viewport.id) return rect(0, 500);
        if (id === 'placeholder') return rect(180 - y, 800);
        reads++;
        if (clock.now < 120) throw new Error('not mounted');
        return rect(row - y, clock.now < 240 ? 0 : 55);
      }
    })
  };
  const nav = viewport.connect(ui);
  const target = { key: 'day-10', slot: 0, offset: 1809, group: 'placeholder' };
  nav.jump(target);
  clock.tick(200);
  assert.equal(y, 168);
  clock.tick(100);
  assert.equal(y, 500);
  row += 52;
  clock.tick(50);
  assert.equal(y, 552);
  clock.tick(115);
  assert.equal(clock.tasks.size, 0);
  nav.back();
  assert.equal(y, 15);
  nav.jump(target);
  nav.back();
  const final = reads;
  clock.tick(1000);
  assert.equal(y, 15);
  assert.equal(reads, final);
});
