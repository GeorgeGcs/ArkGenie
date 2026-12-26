const {test} = require('node:test');
const assert = require('node:assert/strict');
const {createLoader} = require('./helpers/ets-loader.cjs');
const load = createLoader();
const {StreamingMarkdownParser: Parser} = load('chat-ui/src/main/ets/components/StreamingMarkdownParser.ets');
const {MarkdownTableParser: Table} = load('chat-ui/src/main/ets/components/MarkdownTable.ets');
const {MarkdownInlineParser: Inline} = load('chat-ui/src/main/ets/components/MarkdownInlineParser.ets');
const parse = s => new Parser().update(s);

test('ArkMark-style pipe splitting keeps escapes, exact code spans and empty cells', () => {
  const input = '| first | a\\|b | \x60a|b\x60 | \x60\x60a\x60|b\x60\x60 | |';
  const row = Table.splitRowCells(input);
  assert.deepEqual(row,['first','a\\|b','\x60a|b\x60','\x60\x60a\x60|b\x60\x60','']);
  assert.equal(Inline.parse(row[1])[0].text,'a|b');
  assert.equal(Inline.parse(row[3])[0].text,'a\x60|b');
  assert.deepEqual(Table.splitRowCells('a\\\\|b|c'),['a\\\\','b','c']);
  assert.deepEqual(Table.splitRowCells('||a||'),['','a','']);
});

test('table alignment, missing cells, extra columns and following blocks retain the original content', () => {
  const blocks = parse('intro\n| A | B | C |\n| :-- | :-: | -: |\n| 1 | 2 |\n1|2|3|4\n\n- [X] ok\n> | note |');
  assert.deepEqual(blocks.map(b=>b.kind),['paragraph','table','paragraph','list','quote']);
  assert.deepEqual(blocks[1].table,{align:['left','center','right'],rows:[['A','B','C'],['1','2','']]});
  assert.equal(blocks[2].text,'1|2|3|4');
  assert.equal(blocks[3].checked,true);
  assert.equal(blocks[3].text,'ok');
  assert.equal(blocks[1].offset,6);
  assert.equal(new Set(blocks.map(x=>x.id)).size,blocks.length);
});

test('task markers require list syntax and a boundary, preserving ordinary bracketed text', () => {
  const blocks = parse('- [ ] milk\n1. [x] walk\n+ [X] done\n* [a] odd\n- [x]no\n- [x](url)\n\n[ ] plain');
  assert.deepEqual(blocks.map(b=>b.checked),[false,true,true,undefined,undefined,undefined,undefined]);
  assert.deepEqual(blocks.map(b=>b.text),['milk','walk','done','[a] odd','[x]no','[x](url)','[ ] plain']);
  assert.equal(blocks[1].level,1);
});

test('table and task recognition survives all prefix boundaries including a delimiter that later changes', () => {
  for (const source of [
    'intro\nA|B\n-|->\nnext', 'p\nA|B\n-|-|---\nnext', 'p\nA|B\n-|-\n1|2\n3|4\n\nfooter',
    'a|b\n-|-\na|b\nc|d|e\n- [x] test\n- [ ] follow\n# heading',
    '|列一|列二|\r\n|:-|--:|\r\n|😀|a\\|b|\r\n\r\n2) [X] **中文**',
    'a|b\n-|-\nabc\x60|\x60|a\n~~~a2ui\n{"x":"a|b"}\n~~~\n\n- [ ] next',
    '前文\n\n~~~a2ui\n{}\n~~~ tail\n~~~\n\n后文', 'a|b\n-|-:\n# 标题 | 标题\n\none|two\n-|-'
  ]) {
    const parser = new Parser();
    for (let i=1; i<=source.length; i++) {
      const s=source.slice(0,i);
      assert.deepEqual(parser.update(s),parse(s),JSON.stringify(s));
    }
  }
});

test('oversized tables stop allocating cells and leave the remaining rows visible as text', () => {
  const tooWide = Array(25).fill('cell').join('|')+'\n'+Array(25).fill('---').join('|');
  assert.equal(parse(tooWide)[0].kind,'paragraph');
  const blocks = parse('a|b\n-|-\n' + '1|2\n'.repeat(520));
  assert.equal(blocks[0].table.rows.length*2,Table.MAX_CELLS);
  assert.equal(blocks[1].text.split('\n').length,9);
  assert.equal(parse('~~~txt\na|b\n-|-\n1|2\n~~~')[0].kind,'code');
});
