// Streaming consistency and a small native-span comparison using markdown-it's CommonMark fixtures.
const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const { createLoader } = require('./helpers/ets-loader.cjs');

const root = process.argv[2];
if (!root) throw new Error('Usage: node tests/verify-markdown.cjs <markdown-it checkout>');
const revision = '7963b5fbc017ae56a0439675433b39581fd83619';
const fixture = 'test/fixtures/commonmark/good.txt';
const source = execFileSync('git', ['-C', root, 'show', revision + ':' + fixture], { encoding: 'utf8' });
const cases = source.replace(/\r\n/g, '\n').split(/^~{20,}\n/gm).slice(1);
assert.equal(cases.length, 652);

const load = createLoader();
const dir = 'chat-ui/src/main/ets/components/';
const { StreamingMarkdownParser } = load(dir + 'StreamingMarkdownParser.ets');
const { MarkdownInlineParser } = load(dir + 'MarkdownInlineParser.ets');

function checkPrefixes(input, line) {
  const parser = new StreamingMarkdownParser();
  for (let end = 1; end <= input.length; end++) {
    const text = input.slice(0, end);
    assert.deepEqual(parser.update(text), new StreamingMarkdownParser().update(text),
      `CommonMark line ${line}, prefix ${end}`);
  }
}

// Only compare paragraphs expressible as spans. Never evaluate the fixture HTML.
function expectedSpans(html) {
  if (!/^<p>.*<\/p>$/.test(html) || !/<(?:em|strong|code|a href="[^"]+")>/.test(html)) return;
  const expected = [];
  let bold = 0, italic = 0, code = 0, href = '';
  const entities = { lt: '<', gt: '>', amp: '&', quot: '"' };
  for (const token of html.slice(3, -4).split(/(<[^>]*>)/g)) {
    switch (token) {
      case '<em>': italic++; break;
      case '</em>': italic--; break;
      case '<strong>': bold++; break;
      case '</strong>': bold--; break;
      case '<code>': code++; break;
      case '</code>': code--; break;
      case '</a>': href = ''; break;
      default: {
        if (/^<a href="(?:https?:\/\/|mailto:)[^"&]+">$/.test(token)) {
          href = token.slice(9, -2);
          break;
        }
        if (token.startsWith('<') || /&(?!(lt|gt|amp|quot);)/.test(token)) return;
        const text = token.replace(/&(lt|gt|amp|quot);/g, (_, name) => entities[name]);
        for (const ch of text) expected.push([ch, bold > 0, italic > 0, code > 0, href]);
      }
    }
  }
  assert.deepEqual([bold, italic, code, href], [0, 0, 0, '']);
  return expected;
}

let prefixes = 0, inline = 0, emphasis = 0;
const blocked = [];
for (const sample of cases) {
  const match = sample.match(/^src line: (\d+)\n\n\.\n([\s\S]*?)^\.\n([\s\S]*?)^\.\n*$/m);
  assert.ok(match, 'Unexpected fixture format');
  const [, line, raw, output] = match;
  const text = raw.replace(/\n$/, '');
  checkPrefixes(text, line);
  prefixes += text.length;
  if (text.includes('\n')) continue;
  const expected = expectedSpans(output.replace(/\n$/, ''));
  if (!expected) continue;
  const spans = MarkdownInlineParser.parse(text.replace(/^[ \t]+|[ \t]+$/g, ''));
  // Backslashes in a destination disable navigation, even when the reference renderer encodes them.
  if (/^<https?:\/\/[^<>]*\\[^<>]*>$/.test(text)) {
    assert.ok(spans.every(span => !span.href && !span.image), 'Unexpected link at ' + line);
    blocked.push(Number(line));
    continue;
  }
  const actual = spans.flatMap(span =>
    Array.from(span.text, ch => [ch, span.bold, span.italic, span.code, span.href]));
  assert.deepEqual(actual, expected, 'Span mismatch at CommonMark line ' + line);
  inline++;
  if (/<(em|strong)>/.test(output)) emphasis++;
}

assert.equal(prefixes, 14166);
assert.deepEqual(blocked, [579, 8853]);
assert.equal(inline, 106);
assert.equal(emphasis, 80);
console.log(`${cases.length} samples, ${prefixes} prefixes. ${inline} matching paragraphs, ` +
  `including ${emphasis} with emphasis. ${blocked.length} URLs kept as plain text.`);
