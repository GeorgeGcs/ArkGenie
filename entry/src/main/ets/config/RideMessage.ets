import { ridePlan, RidePlan, RideOptions, RIDE_CATALOG, RIDE_ID } from './RidePlan';
import { BASIC_V1 } from '@arkgenie/genui';

interface RideData {
  speed: number;
  rest: boolean;
  canConfirm: boolean;
  plan: RidePlan;
}

const INTRO: string = [
  '## 周末骑行计划', '',
  '09:00 出发，全程 **26 公里**。[路段明细](#路段明细) [^estimate]', ''
].join('\n');

const ROUTE: string = [
  '',
  '### 路段明细',
  '',
  '| 路段 | 距离 | 路面与补给 |',
  '| :--- | ---: | :--- |',
  '| 湖边栈道 | 6 km | 平路，入口有饮水点 |',
  '| 观鸟台 | 8 km | 木桥 \\| 林间坡道 |',
  '| 湖心亭 | 5 km | 缓坡，亭边休息 |',
  '| 绿道南门 | 7 km | 林荫道，地铁接驳 |',
  '',
  '### 计算示例', '',
  '按时速 12 公里算，骑行 $t = 26 / 12$ 小时。',
  '',
  '```typescript',
  'const minutes = Math.round(distanceKm * 60 / speedKmh);',
  '```',
  '',
  '[^estimate]: 示例路线。每段按累计里程估算，到达时间按分钟取整。选择休息时，在第一段和第三段结束后分别停留 10 和 20 分钟。'
].join('\n');

const BASIC_SUMMARY: string = [
  '{"id":"eta","component":"Text","text":{"@call":"formatString","args":{"value":"## 预计 ${/plan/eta} 到达绿道南门"}}}',
  '{"id":"duration","component":"Text","text":{"@call":"formatString","args":{"value":"骑行 **${/plan/ridingMinutes} 分钟**，休息 ${/plan/restMinutes} 分钟"}}}'
].join(',');

const CHART_SUMMARY: string = '{"id":"summary","component":"RideSummary","eta":{"@path":"/plan/eta"},"minutes":{"@path":"/plan/ridingMinutes"},"rest":{"@path":"/plan/restMinutes"}}';

const CONTROLS: string = [
  '{"id":"speed","component":"Slider","label":"平均时速（公里/小时）","min":10,"max":20,"steps":10,"value":{"@path":"/speed"}}',
  '{"id":"rest","component":"CheckBox","label":"途中休息两次，共 30 分钟","value":{"@path":"/rest"}}',
  '{"id":"divider","component":"Divider"}',
  '{"id":"details","component":"Text","text":"正在整理路段明细…","variant":"caption"}',
  '{"id":"review","component":"Modal","trigger":"review_btn","content":"review_body"}',
  '{"id":"review_btn","component":"Button","child":"review_btn_label","variant":"primary","action":{"event":{"name":"open_review","context":{}}},"@checks":[{"condition":{"@path":"/canConfirm"},"message":"已选用这份计划，调整后可重新确认"}]}',
  '{"id":"review_btn_label","component":"Text","text":"核对行程"}',
  '{"id":"review_body","component":"Column","align":"stretch","children":["review_title","review_summary","accept_btn"]}',
  '{"id":"review_title","component":"Text","text":"### 核对行程"}',
  '{"id":"review_summary","component":"Text","text":{"@call":"formatString","args":{"value":"09:00 出发，预计 ${/plan/eta} 抵达。\\n时速 ${/speed} 公里，休息 ${/plan/restMinutes} 分钟。"}}}',
  '{"id":"accept_btn","component":"Button","child":"accept_btn_label","variant":"primary","action":{"event":{"name":"select_plan","context":{"speed":{"@path":"/speed"},"rest":{"@path":"/rest"},"eta":{"@path":"/plan/eta"}}}},"@checks":[{"condition":{"@path":"/canConfirm"},"message":"已选用这份计划，调整后可重新确认"}]}',
  '{"id":"accept_btn_label","component":"Text","text":"确认选用"}',
  '{"id":"status","component":"Text","text":{"@path":"/plan/status"},"variant":"caption"}'
].join(',');

const CHARTS: string = [
  '{"id":"graphs","component":"Tabs","tabs":[{"title":"分段","child":"bar"},{"title":"累计","child":"line"},{"title":"占比","child":"donut"}]}',
  '{"id":"bar","component":"RideChart","kind":"bar","speed":{"@path":"/speed"}}',
  '{"id":"line","component":"RideChart","kind":"line","speed":{"@path":"/speed"}}',
  '{"id":"donut","component":"RideChart","kind":"donut","speed":{"@path":"/speed"}}'
].join(',');

const STOPS: string = [
  '{"id":"labels","component":"Row","justify":"spaceBetween","children":["ln","ld","lm","lt"]}',
  '{"id":"ln","component":"Text","text":"路段","weight":1.7}',
  '{"id":"ld","component":"Text","text":"里程","weight":1}',
  '{"id":"lm","component":"Text","text":"用时","weight":1}',
  '{"id":"lt","component":"Text","text":"到达","weight":1}',
  '{"id":"legs","component":"List","direction":"vertical","children":{"componentId":"leg","path":"/plan/rows"}}',
  '{"id":"leg","component":"Row","justify":"spaceBetween","children":["leg_name","distance","minutes","time"]}',
  '{"id":"leg_name","component":"Text","text":{"@path":"name"},"weight":1.7}',
  '{"id":"distance","component":"Text","text":{"@path":"distance"},"weight":1}',
  '{"id":"minutes","component":"Text","text":{"@path":"duration"},"weight":1}',
  '{"id":"time","component":"Text","text":{"@path":"eta"},"weight":1}'
].join(',');

/** First commit a useful shell, then replace the pending section. Both
 * forms use the same data and can be replayed by the chat fence parser. */
export function rideMessage(charts: boolean, options: RideOptions = new RideOptions()): string[] {
  const journey = ridePlan(options.speed, options.rest);
  if (options.accepted) { journey.status = '已选用这份计划'; }
  const model: RideData = {
    speed: options.speed, rest: options.rest, canConfirm: !options.accepted, plan: journey
  };
  const data = JSON.stringify(model);
  const header = charts ? '"summary"' : '"eta","duration"';
  const catalog = charts ? RIDE_CATALOG : BASIC_V1;
  const sections = header + ',"speed","rest","divider","details","review","status"';
  const plan = '{"id":"plan","component":"Column","align":"stretch","children":[' + sections + ']}';
  const start = '{"version":"1.0","createSurface":{"surfaceId":"' + RIDE_ID + '","catalogId":"' + catalog +
    '","sendDataModel":false,"dataModel":' + data + ',"components":[' +
    '{"id":"root","component":"Card","child":"plan"},' + plan + ',' +
    (charts ? CHART_SUMMARY : BASIC_SUMMARY) + ',' + CONTROLS + ']}}';
  const details = '{"id":"details","component":"Column","children":[' +
    (charts ? '"graphs",' : '') + '"labels","legs"]}';
  const rows = details + ',' + STOPS + (charts ? ',' + CHARTS : '');
  const finish = '{"version":"1.0","updateComponents":{"surfaceId":"' + RIDE_ID + '","components":[' + rows + ']}}';
  return [INTRO + '\n', '```a2ui\n' + start + '\n', finish + '\n', '```\n' + ROUTE];
}
