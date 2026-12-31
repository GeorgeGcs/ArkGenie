const { test } = require('node:test');
const assert = require('node:assert/strict');
const { createLoader, FakeClock } = require('./helpers/ets-loader.cjs');
const { loadChatContent } = require('./helpers/chat-content.cjs');
const genui = loadChatContent();
const { ComponentCatalog, ChatContentParser } = genui;
Object.assign(genui, createLoader()('genui/src/main/ets/model/A2uiProfile.ets'));
const clock = new FakeClock();
const read = createLoader({ clock, mocks: { '@arkgenie/genui': genui } });
const base = 'entry/src/main/ets/config/';
const { ridePlan, rideSeries, RIDE_ID: id, RIDE_CATALOG } = read(base + 'RidePlan.ets');
const { rideMessage } = read(base + 'RideMessage.ets');
const { RideSession } = read(base + 'RideSession.ets');

function demo(charts, send) {
  const catalog = new ComponentCatalog('1.0', charts ? RIDE_CATALOG : '');
  if (charts) {
    catalog.registerComponent('RideSummary', {}, ['eta', 'minutes', 'rest']);
    catalog.registerComponent('RideChart', {}, ['kind', 'speed']);
  }
  const session = new RideSession(send);
  const parser = new ChatContentParser(catalog);
  const parts = rideMessage(charts);
  const first = parser.update(parts[0] + parts[1], true);
  const pending = first.find(p => p.kind === 'card');
  assert.equal(pending?.ready, false);
  const c = pending.controller;
  const val = (key, prop = 'text', scope = '') => c.resolve(id, key, prop, scope);
  assert.equal(val('details'), '正在整理路段明细…');
  assert.ok(c.pending(id));
  assert.equal(c.buttonEnabled(id, 'review_btn'), false);
  assert.equal(c.openModal(id, 'review'), false);
  assert.ok(c.changeValue(id, 'speed', 20).length);
  assert.equal(c.surface(id).data.speed, 12);
  const speed = c.surface(id).layout.input('speed', '');
  const content = parts.join('');
  const result = parser.update(content, false);
  assert.deepEqual(result.map(p => p.kind), ['markdown', 'card', 'markdown']);
  assert.equal(result[1].controller, c);
  assert.ok(result[1].ready);
  assert.equal(c.pending(id), false);
  assert.equal(c.buttonEnabled(id, 'review_btn'), true);
  assert.equal(c.surface(id).layout.input('speed', ''), speed);
  assert.equal(c.surface(id).components.get('details').type, 'column');
  assert.match(result[0].text, /\]\(#路段明细\)/);
  assert.match(result[2].text, /### 路段明细/);
  const tasks = [];
  c.setActionListener(action => tasks.push(session.handle(action, c)));
  const settle = async () => {
    clock.tick(100);
    await Promise.all(tasks.splice(0));
  };
  return {
    c, session, settle, val, read: () => c.surface(id).data, change: (k, v) => c.changeValue(id, k, v),
    open: () => c.openModal(id, 'review'), press: () => c.press(id, 'accept_btn')
  };
}

test('all 22 combinations use cumulative rounding, with a bounded series and four stable stops', () => {
  for (let s = 10; s <= 20; s++)for (const rest of [true, false]) {
    const plan = ridePlan(s, rest);
    const sum = Math.round(26 * 60 / s);
    const chart = rideSeries('bar', s);
    assert.equal(plan.ridingMinutes, sum);
    assert.equal(plan.restMinutes, rest ? 30 : 0);
    assert.equal(plan.rows.length, 4);
    assert.equal(plan.eta, plan.rows[3].eta);
    assert.deepEqual(chart, rideSeries('donut', s));
    assert.deepEqual(chart, plan.rows.map(r => parseInt(r.duration, 10)));
    assert.equal(chart.reduce((a, b) => a + b), sum);
    assert.deepEqual(rideSeries('line', s), [6, 14, 19, 26].map(n => Math.round(60 * n / s)));
  }
  for (const s of [9, 21, 13.5, NaN, '12', null]) assert.deepEqual(rideSeries('bar', s), []);
  assert.deepEqual(rideSeries('eval', 12), []);
  assert.equal(new ChatContentParser(new ComponentCatalog('1.0')).update(rideMessage(true).join(''), false)[1].kind, 'code');
});

for (const charts of [true, false]) {
  test('mixed reply preserves the draft and rejects stale changes, charts=' + charts, async () => {
    const { read, settle, session, change, c, open, val } = demo(charts);
    assert.equal(read().plan.eta, '11:40');
    assert.deepEqual(change('speed', 13), []);
    assert.equal(open(), false);
    await settle();
    assert.equal(val('time', 'text', '/plan/rows/3'), '11:30');
    change('speed', 15);
    change('speed', 13);
    change('rest', false);
    await settle();
    assert.equal(read().plan.eta, '11:00');
    if (charts) {
      assert.deepEqual(c.selectOption(id, 'graphs', 2), []);
      assert.equal(val('graphs', 'value'), 2);
      change('rest', true);
      await settle();
      assert.equal(val('graphs', 'value'), 2);
      assert.equal(val('donut', 'speed'), 13);
    } else {
      assert.match(val('eta'), /11:00/);
    }
    const lastPlan = read().plan;
    assert.equal(lastPlan.eta, charts ? '11:30' : '11:00');
    change('speed', 18);
    session.close();
    await settle();
    assert.deepEqual(read().plan, lastPlan);
  });
}

test('cancel, retry, double click and late success send only the confirmed parameters', async () => {
  const requests = [];
  let fail = true;
  const { c, open, press, read, settle, change } = demo(true, async message => {
    requests.push(message);
    if (fail) throw new Error('interrupted');
  });
  change('speed', 13);
  change('rest', false);
  await settle();
  assert.ok(open());
  c.dismissModal(id);
  assert.equal(requests.length, 0);
  assert.ok(open());
  press();
  press();
  await settle();
  assert.ok(c.modalContent(id));
  assert.ok(c.submitError(id, 'accept_btn'));
  assert.equal(requests.length, 1);
  fail = false;
  press();
  press();
  await settle();
  assert.deepEqual(requests[1].action.context, { speed: 13, rest: false, eta: '11:00' });
  assert.equal(requests[1].version, '1.0');
  assert.equal(requests[1].action.name, 'select_plan');
  assert.equal(requests.length, 2);
  assert.equal(c.modalContent(id), undefined);
  assert.equal(read().plan.status, '已选用这份计划');
  assert.equal(open(), false);
  change('speed', 14);
  await settle();
  assert.equal(open(), true);
  press();
  c.dismissModal(id);
  await settle();
  assert.equal(read().plan.status, '待确认');
});

test('switching between charts and Basic keeps the last speed, breaks and confirmation', async () => {
  const { session, change, open, press, settle } = demo(true, async () => { });
  const model = () => JSON.parse(rideMessage(false, session.options)[1].split('\n')[1]).createSurface.dataModel;
  change('speed', 13);
  change('rest', false);
  assert.equal(model().plan.eta, '11:00');
  await settle();
  assert(open());
  press();
  await settle();
  assert.equal(model().canConfirm, false);
  assert.equal(model().plan.status, '已选用这份计划');
  change('speed', 13);
  await settle();
  assert.equal(model().canConfirm, false);
  change('rest', true);
  await settle();
  assert.equal(model().canConfirm, true);
  assert.equal(model().plan.eta, '11:30');
  assert.equal(model().speed, 13);
  assert.equal(model().rest, true);
});
