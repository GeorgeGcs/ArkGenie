/** 所有路线和数据仅供离线演示。 */
export const TABLE_SAMPLE: string = [
  '## 周末骑行计划', '',
  '上午沿湖骑行，午后穿过林荫路。**全程约 26 公里**，预留两次休息。', '',
  '| 路段 | 距离 | 路面与补给 | 用时 | 到达 |',
  '| :--- | ---: | :--- | ---: | :--- |',
  '| 湖边栈道 | 6 km | 平路，入口有饮水点 | 25 分 | 09:25 |',
  '| 观鸟台 | 8 km | 木桥 \\| 林间坡道 | 40 分 | 10:15 |',
  '| 湖心亭 | 5 km | 缓坡，亭边休息 | 30 分 | 10:45 |',
  '| 绿道南门 | 7 km | 林荫道，地铁接驳 | 35 分 | 11:40 |',
  '', '> 横向滑动可查看预计用时和到达时间。', '',
  '### 出发前', '', '- [x] 检查车灯、刹车与胎压', '- [ ] 在南门集合', '  - 带水和补胎工具', '  - 确认返程路线'
].join('\n');

export const NOTE_SAMPLE: string = [
  '## 从原型到第一版', '',
  '先完成 *最小的 **可运行示例** 和测试*，再接入自己的消息源。[^test]', '',
  '1. 安装依赖', '   - [x] 加入三个基础包', '   - [ ] 选择增强渲染器',
  '2. 运行 [项目示例][repo]，试试流式回复', '',
  '> 每个片段都可能改变最后一行的含义。', '> > 例如，下一行的分隔符能把正文变为表格。', '',
  '联系 <demo@example.org>。未授权的图片只显示说明文字。', '',
  '![路线示意图](https://example.org/map.png)', '',
  '[repo]: https://github.com/GeorgeGcs/ArkGenie "ArkGenie"',
  '[^test]: 示例使用本地数据，无需连接模型服务。'
].join('\n');

export const FORMULA_SAMPLE: string = [
  '## 骑行速度怎么估算', '',
  '行程分为两段，分别用时 50 分钟和 80 分钟。', '',
  '$$', 'v = \\frac{6 + 20}{(50+80)/60} = 12\\;\\mathrm{km/h}', '$$', '',
  '计算时用总里程除以总时间。简单的算式也可以写在句子里，例如 $t = 26 / 13 = 2$ 小时。', '',
  '```typescript', 'function speed(km: number, minutes: number): number {',
  '  if (minutes <= 0) { throw new Error("时间需大于 0"); }', '  return km * 60 / minutes;', '}',
  '', 'const average = speed(26, 130);', '```', '',
  '### 费用', '', '两次补给分别为 $10 和 $20，价格保留原样。'
].join('\n');

export function longCode(): string {
  const lines = ['## 行程数据', '', '```typescript', 'const stages = ['];
  for (let i = 1; i <= 100; i++) {
    lines.push('  { name: "绿道路段 ' + i + '", kilometers: ' + ((i % 7) + 1) + ', minutes: ' + (15 + i % 25) + ' },');
  }
  lines.push('];', 'const total = stages.reduce((km, stage) => km + stage.kilometers, 0);', '```');
  return lines.join('\n');
}

export function longArticle(kib: number): string {
  const section = [
    '### 湖畔绿道', '', '沿湖骑行，前半程在水边，后半程进入树林。**观鸟台**附近下车慢行，过桥后沿左侧的路标前进。',
    '', '| 站点 | 里程 | 补给 |', '| :--- | ---: | :--- |', '| 湖畔 | 6 km | 饮水点 |', '| 栈桥 | 8 km | 休息区 |',
    '', '- [x] 确认路线', '- [ ] 装满水壶', '', '```ts', 'const km = 6 + 8;', '```', ''
  ].join('\n');
  let remaining = kib * 1024;
  let chapter = 1;
  const blocks: string[] = [];
  while (remaining > 0) {
    const block = '## 第 ' + chapter++ + ' 天\n\n' + section + '\n';
    const bytes = block.length + 2 * (block.match(/[^\x00-\x7f]/g)?.length ?? 0);
    if (remaining < bytes) {
      blocks.push('沿湖骑行'.repeat(Math.floor(remaining / 12)) + '.'.repeat(remaining % 12));
      break;
    }
    remaining -= bytes;
    blocks.push(block);
  }
  return blocks.join('');
}

export const READING_SAMPLE: string = [
  '## 沿湖骑行指南', '',
  '从北门到绿道南门，全程 **26 公里**。下滑查看计算过程，或直接跳到[返程交通](#返程交通)。[^route]', '',
  '### 骑行时间', '',
  '保持每小时 13 公里，骑完全程需要两小时。', '',
  '$$', 't=\\frac{26\\,\\mathrm{km}}{13\\,\\mathrm{km/h}}=2\\,\\mathrm{h}', '$$', '',
  '### 沿途补给', '',
  '| 停靠点 | 里程 | 补给 |', '| :--- | ---: | :--- |',
  '| 湖边栈道 | 6 km | 直饮水 |', '| 观鸟台 | 14 km | 小卖部 |', '| 湖心亭 | 19 km | 茶室 |', '',
  '### 到达时间', '',
  '```typescript', 'const rideMinutes = Math.round(distanceKm * 60 / speedKmh);',
  'const arrival = departure + rideMinutes + restMinutes;', '```', '',
  '> 同行的朋友如果落在后面，可以约在湖心亭集合。', '',
  '### 返程交通', '', '骑到绿道南门后，向东步行约五分钟到地铁口。可在南门停车点归还租用的自行车。', '',
  '### 出发清单', '', '- [x] 检查车灯和胎压', '- [x] 下载离线地图', '- [ ] 带上水壶与雨衣', '',
  '[^route]: 路线、里程和交通信息均为离线演示数据。'
].join('\n');

export function markdownSample(index: number): string {
  if (index === 7) { return READING_SAMPLE; }
  if (index === 0) { return TABLE_SAMPLE; }
  if (index === 1) { return NOTE_SAMPLE; }
  if (index === 2) { return FORMULA_SAMPLE; }
  if (index === 3) { return longCode(); }
  return longArticle(index === 4 ? 10 : (index === 5 ? 50 : 100));
}
