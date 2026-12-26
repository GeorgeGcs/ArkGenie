import { ChatRequest } from '@arkgenie/core';
import { A2uiAction, A2uiActionType, A2uiOp, A2uiRendererController } from '@arkgenie/genui';

const MARKDOWN: string = '### 周六徒步安排\n\n' +
  '| 时段 | 路段 | 里程 |\n| :--- | :--- | ---: |\n' +
  '| 上午 | 东湖绿道 | 6 km |\n| 下午 | 磨山 | 4 km |\n\n' +
  '- [x] 确认集合地点\n- [ ] 检查天气预报\n\n' +
  '按每小时 **4 公里** 估算，步行时间为 $t = 10 / 4 = 2.5$ 小时。\n\n' +
  '```typescript\nconst hours = (6 + 4) / 4;\n```';

function frames(json: string): string {
  const commands = JSON.parse(json) as Object[];
  return '```a2ui\n' + commands.map((item: Object) => JSON.stringify(item)).join('\n') + '\n```';
}

export class DemoReplies {
  private packing: string;
  private train: string;
  private route: string;

  constructor(packing: string, train: string, route: string) {
    this.packing = frames(packing);
    this.train = frames(train);
    this.route = frames(route);
  }

  reply(request: ChatRequest): string {
    const prompt = request.messages[request.messages.length - 1]?.content ?? '';
    if (/路线|对比/.test(prompt)) { return this.route; }
    if (/车次|车票|高铁|长沙/.test(prompt)) {
      return '这里有两班武汉到长沙的高铁可选。\n\n' + this.train + '\n\n以上为本地示例，不会订票。';
    }
    if (/行李|清单|装备|行囊/.test(prompt)) {
      return '按一天的轻装徒步准备，装好一件勾一件。\n\n' + this.packing;
    }
    return MARKDOWN;
  }

  static handle(_messageId: string, action: A2uiAction, controller: A2uiRendererController): void {
    const id = action.surfaceId;
    const surface = controller.surface(id);
    if (!surface) { return; }
    if (id === 'route' && action.name === 'route.plan' && action.type === A2uiActionType.PRESS) {
      const prefs = action.context?.['prefs'];
      if (!Array.isArray(prefs)) { return; }
      const hill = (prefs as string[]).includes('hill');
      const lake = (prefs as string[]).includes('lake');
      let plan = hill && lake ? '沿湖骑行，再上磨山' : (hill ? '磨山步道' : '湖边绿道');
      if ((prefs as string[]).includes('photo')) { plan += '，傍晚去湖边拍照'; }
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
