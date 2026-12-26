const { test } = require('node:test');
const assert = require('node:assert/strict');
const { createLoader } = require('./helpers/ets-loader.cjs');
const { SseParser } = createLoader()('core/src/main/ets/transport/SseParser.ets');

function parse(chunks, limit = 1048576) {
  const events = [], retries = [], comments = [];
  const parser = new SseParser({
    onEvent: event => events.push(event),
    onRetry: retry => retries.push(retry),
    onComment: comment => comments.push(comment)
  }, limit);
  for (const chunk of chunks) parser.feed(chunk);
  parser.end();
  return { events, retries, comments };
}

test('multiline SSE events preserve data whitespace, names, and event-local IDs', () => {
  const result = parse(['id: 42\nevent: token\ndata:  first  \ndata: second\n\n', 'data\n\n']);
  assert.deepEqual(result.events, [
    { id: '42', event: 'token', data: ' first  \nsecond' },
    { id: undefined, event: undefined, data: '' }
  ]);
});

test('every character split yields the same events across LF, CRLF and bare CR', () => {
  for (const eol of ['\n', '\r\n', '\r']) {
    const stream = ['\uFEFF: comment', 'retry: 250', 'id: a', 'event: update', 'data: 你好😀', 'data: b', '',
      'data: next', '', ''].join(eol);
    const expected = parse([stream]);
    assert.equal(expected.events.length, 2);
    for (let i = 0; i <= stream.length; i++) {
      assert.deepEqual(parse([stream.slice(0, i), stream.slice(i)]), expected, `split ${i}`);
    }
    assert.deepEqual(parse([...stream]), expected);
  }
});

test('unknown fields are ignored, only ASCII-digit safe retry values are accepted', () => {
  const result = parse(['ignored: x\nretry: -1\nretry: 1.2\nretry: １２\nretry: 999999999999999999999999\nretry: 0\n: keepalive\n\n']);
  assert.deepEqual(result.retries, [0]);
  assert.deepEqual(result.comments, ['keepalive']);
  assert.deepEqual(result.events, []);
});

test('EOF discards incomplete events and parser reset discards earlier data', () => {
  assert.deepEqual(parse(['data: unfinished\n']).events, []);
  assert.deepEqual(parse(['data: unfinished']).events, []);
  const events = [];
  const parser = new SseParser({ onEvent: event => events.push(event) });
  parser.feed('data: old\n'); parser.reset(); parser.feed('data: new\n\n');
  assert.deepEqual(events.map(event => event.data), ['new']);
});

test('BOM is removed only at stream start, invalid IDs are not emitted', () => {
  const result = parse(['\uFEFFid: bad\0id\ndata: a\n\n', 'data: \uFEFFb\n\n']);
  assert.equal(result.events[0].id, undefined);
  assert.equal(result.events[1].data, '\uFEFFb');
});

test('line and event buffer limits reject unbounded input but allow many separate events', () => {
  assert.throws(() => parse(['data: ', 'x'.repeat(50)], 30), /buffer limit/);
  assert.throws(() => parse(['data: abcdefghij\ndata: abcdefghij\ndata: abcdefghij\n\n'], 30), /buffer limit/);
  assert.equal(parse(['data: x\n\n'.repeat(100)], 30).events.length, 100);
  for (const limit of [0, -1, NaN, Infinity, 1.5]) {
    assert.throws(() => new SseParser({ onEvent() {} }, limit), /positive safe integer/);
  }
});

test('explicit legacy mode emits data lines without waiting for an event separator', () => {
  const events = [];
  const parser = new SseParser({ onEvent: event => events.push(event) }, 100, true);
  parser.feed('data: a\ndata: b');
  assert.equal(events.length, 1);
  parser.end();
  assert.deepEqual(events.map(event => event.data), ['a', 'b']);
});
