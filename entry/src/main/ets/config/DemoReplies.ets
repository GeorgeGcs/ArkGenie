import { ChatRequest } from '@arkgenie/core';
import { A2uiAction, A2uiActionType, A2uiClient, A2uiClientMessage, A2uiOp, A2uiRendererController } from '@arkgenie/genui';

export const SOURCES_PROMPT: string = '周末带孩子徒步，怎么安排休息？';
export const SOURCES_REPLY: string = '### 把长路拆成两段\n\n' +
  '上午沿湖步行，先到观鸟台休息。[ref_1] 午后走林荫道，出发前补水。[ref_2]\n\n' +
  '| 休息点 | 到达 | 停留 |\n| :--- | :--- | ---: |\n' +
  '| 观鸟台 | 10:15 | 15 分钟 |\n| 湖心亭 | 11:30 | 30 分钟 |\n\n';

const MARKDOWN: string = '### 周六徒步安排\n\n' +
  '| 徒步路段 | 里程 |\n| :--- | ---: |\n' +
  '| 上午 · 东湖绿道 | 6 km |\n| 下午 · 磨山 | 4 km |\n\n' +
  '- [x] 确认集合地点\n- [ ] 检查天气预报\n\n' +
  '按每小时 **4 公里** 估算，步行时间为 $t = 10 / 4 = 2.5$ 小时。\n\n' +
  '```typescript\nconst hours = (6 + 4) / 4;\n```';

const CODE_SAMPLE: string = [
  '### 估算徒步时间', '', '```typescript',
  'interface Stage {',
  '  name: string;',
  '  km: number;',
  '}', '',
  'const route: Stage[] = [',
  '  { name: "东湖绿道", km: 6 },',
  '  { name: "磨山", km: 4 }',
  '];', '',
  'function hours(kph: number) {',
  '  let km = 0;',
  '  for (const stage of route) {',
  '    km += stage.km;',
  '  }',
  '  if (kph <= 0) {',
  '    throw new Error("速度必须大于零");',
  '  }',
  '  return km / kph;',
  '}', '',
  'console.info(hours(4));', '```'
].join('\n');

function frames(json: string): string {
  const commands = JSON.parse(json) as Object[];
  return '```a2ui\n' + commands.map((item: Object) => JSON.stringify(item)).join('\n') + '\n```';
}

interface DemoCardExamples {
  form: string;
  grid: string;
  movie: string;
  podcast: string;
}

export class DemoReplies {
  private packing: string;
  private train: string;
  private route: string;
  private signup: string;
  private schedule: string;
  private journey: string;
  private form: string;
  private grid: string;
  private media: string;

  constructor(packing: string, train: string, route: string, signup: string = '', schedule: string = '',
    journey: string = '', examples?: DemoCardExamples) {
    this.packing = frames(packing);
    this.train = frames(train);
    this.route = frames(route);
    this.signup = signup ? frames(signup) : '';
    this.schedule = schedule ? frames(schedule) : '';
    this.journey = journey ? frames(journey) : '';
    this.form = examples ? frames(examples.form) : '';
    this.grid = examples ? frames(examples.grid) : '';
    this.media = examples ? frames(examples.movie) + '\n\n' + frames(examples.podcast) : '';
  }

  reply(request: ChatRequest): string {
    const prompt = request.messages[request.messages.length - 1]?.content ?? '';
    if (prompt === SOURCES_PROMPT) { return SOURCES_REPLY + this.packing; }
    if (/纸质路书|邮编/.test(prompt) && this.form) { return this.form; }
    if (/放映设置|音量/.test(prompt) && this.grid) { return this.grid; }
    if (/短片|播客|语音导览/.test(prompt) && this.media) { return this.media; }
    if (/报名|参加/.test(prompt) && this.signup) { return this.signup; }
    if (/集合时间|选择日期/.test(prompt) && this.schedule) { return this.schedule; }
    if (/双卡片|装备和车次/.test(prompt)) { return this.packing + '\n\n' + this.train; }
    if (/长代码|typescript/i.test(prompt)) { return CODE_SAMPLE; }
    if (/路线|对比/.test(prompt)) { return this.route; }
    if (/车次|车票|高铁|长沙/.test(prompt)) {
      if (this.journey) { return '周六有两班高铁可选，票价仅供演示。\n\n' + this.journey; }
      return '这里有两班武汉到长沙的高铁可选。\n\n' + this.train + '\n\n以上为本地示例，不会订票。';
    }
    if (/行李|清单|装备|行囊/.test(prompt)) {
      return '按一天的轻装徒步准备，装好一件勾一件。\n\n' + this.packing;
    }
    return MARKDOWN;
  }

  private static journeyAction(action: A2uiAction, controller: A2uiRendererController): void {
    const id = action.surfaceId;
    if (action.type === A2uiActionType.FUNCTION_REQUEST && action.name === 'journey.next' &&
      action.componentId === 'next') {
      const later = action.context?.['current'] === '08:10';
      const patch: Record<string, Object> = {};
      patch['depart'] = later ? '10:05' : '08:10';
      patch['arrive'] = later ? '11:35' : '09:35';
      patch['price'] = later ? 159 : 164.5;
      patch['caption'] = later ? '周六出发   ·   1 小时 30 分钟' : '周六出发   ·   1 小时 25 分钟';
      patch['status'] = later ? '第 2 班，共 2 班' : '第 1 班，共 2 班';
      patch['canConfirm'] = true;
      patch['reviewLabel'] = '核对行程';
      patch['simulate'] = false;
      controller.apply({ op: A2uiOp.UPDATE_DATA, surfaceId: id, data: patch });
      return;
    }
    if (action.type !== A2uiActionType.PRESS || action.name !== 'journey.confirm' ||
      action.componentId !== 'confirm' || !controller.modalContent(id)) { return; }
    const retry = controller.submitError(id, action.componentId).length > 0;
    controller.submit(action, async (message: A2uiClientMessage): Promise<Record<string, Object>> => {
      const context = message.action.context;
      const time = context['time'];
      if (time !== '08:10' && time !== '10:05') { throw new Error('Unknown departure'); }
      await new Promise<void>((resolve) => { setTimeout(resolve, 1500); });
      if (context['simulate'] === true && !retry) { throw new Error('Simulated timeout'); }
      const patch: Record<string, Object> = {};
      patch['status'] = '已确认 · 周六 ' + time + ' 从武汉出发';
      patch['canConfirm'] = false;
      patch['reviewLabel'] = '已确认';
      return patch;
    }, '模拟超时，行程尚未保存。请重新提交。');
  }

  static handle(_messageId: string, action: A2uiAction, controller: A2uiRendererController): void {
    const id = action.surfaceId;
    const surface = controller.surface(id);
    if (!surface) { return; }
    if (id === 'native-grid') {
      const applied = action.type === A2uiActionType.PRESS && action.componentId === 'apply' &&
        action.name === 'grid_button_clicked';
      const caption = applied ? '已应用' : '应用设置';
      if (surface.data['caption'] !== caption) {
        controller.apply({ op: A2uiOp.UPDATE_DATA, surfaceId: id, path: '/caption', value: caption });
      }
      return;
    }
    if (id === 'advanced-form') {
      const submitted = action.type === A2uiActionType.PRESS && action.componentId === 'submit' &&
        action.name === 'register';
      const message = submitted ? '已在本机完成登记演示，未发送信息。' : '数据只保留在本机。';
      if (surface.data['status'] !== message) {
        controller.apply({ op: A2uiOp.UPDATE_DATA, surfaceId: id, path: '/status', value: message });
      }
      return;
    }
    if (id === 'journey') {
      DemoReplies.journeyAction(action, controller);
      return;
    }
    if (id === 'signup') {
      if (action.type === A2uiActionType.CHANGE) {
        if (surface.data['status'] !== '本地演示，信息仅在本机处理。') {
          controller.apply({ op: A2uiOp.UPDATE_DATA, surfaceId: id, path: '/status', value: '本地演示，信息仅在本机处理。' });
        }
        return;
      }
      if (action.type !== A2uiActionType.PRESS || action.name !== 'hike.signup' || action.componentId !== 'submit') {
        return;
      }
      const context = A2uiClient.actionMessage(action).action.context;
      const name = context['name'];
      const selection = context['slot'];
      const slot: Object = Array.isArray(selection) && selection.length === 1 ? (selection as Object[])[0] : selection;
      if (typeof name !== 'string' || context['agreed'] !== true ||
        (slot !== 'morning' && slot !== 'afternoon')) { return; }
      const length = Array.from(name.trim()).length;
      const status = length < 2 || length > 12 ? '昵称去掉首尾空格后须为 2 至 12 个字符' :
        '已确认 · ' + name.trim() + ' · ' + (slot === 'morning' ? '上午 08:00' : '下午 14:00');
      controller.apply({ op: A2uiOp.UPDATE_DATA, surfaceId: id, path: '/status', value: status });
      return;
    }
    if (id === 'route' && action.name === 'route.plan' && action.type === A2uiActionType.PRESS) {
      const prefs = action.context?.['prefs'];
      if (!Array.isArray(prefs)) { return; }
      const hill = (prefs as string[]).includes('hill');
      const lake = (prefs as string[]).includes('lake');
      let plan = hill && lake ? '沿湖骑行，再上磨山' : (hill ? '磨山步道' : '湖边绿道');
      if ((prefs as string[]).includes('photo')) { plan += '，傍晚拍照'; }
      controller.apply({ op: A2uiOp.UPDATE_DATA, surfaceId: id, path: '/status', value: '**推荐** ' + plan });
    }
    if (id === 'packing') {
      const items = surface.data['items'];
      if (!Array.isArray(items)) { return; }
      const packed = (items as Record<string, Object>[]).filter((item: Record<string, Object>) =>
        item && item['packed'] === true).length;
      let summary = '已装好 ' + packed + ' / ' + items.length + ' 件';
      if (action.name === 'packing.check' && action.type === A2uiActionType.PRESS) {
        summary = packed === items.length ? '装备齐了，可以出发' : '还有 ' + (items.length - packed) + ' 件没装好';
      } else if (action.type !== A2uiActionType.CHANGE) { return; }
      controller.apply({ op: A2uiOp.UPDATE_DATA, surfaceId: id, path: '/summary', value: summary });
    }
    if (id !== 'train') { return; }
    if (action.type === A2uiActionType.FUNCTION_REQUEST && action.name === 'train.next') {
      const first = action.context?.['current'] === '08:10';
      const data: Record<string, Object> = {};
      data['depart'] = first ? '10:05' : '08:10';
      data['arrive'] = first ? '11:35' : '09:35';
      data['status'] = first ? '全程 1 小时 30 分钟' : '全程 1 小时 25 分钟';
      controller.apply({ op: A2uiOp.UPDATE_DATA, surfaceId: id, data });
    } else if (action.type === A2uiActionType.PRESS && action.name === 'train.pick') {
      const time = action.context?.['time'];
      if (typeof time !== 'string') { return; }
      controller.apply({ op: A2uiOp.UPDATE_DATA, surfaceId: id, path: '/status', value: '已选 ' + time + ' 出发' });
    }
  }
}
