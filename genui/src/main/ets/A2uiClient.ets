import { A2uiAction, A2uiActionType, ComponentCatalog } from './model/A2uiMessage';
import { A2uiChecks } from './model/A2uiChecks';
import { A2uiTextFormat } from './model/A2uiTextFormat';
import { A2uiV09 } from './model/A2uiV09';
import { A2uiDataModel } from './model/A2uiDataModel';

export interface A2uiCapabilities {
  version: string;
  components: string[];
  commands: string[];
  checks: string[];
  formats: string[];
}

export interface A2uiClientAction {
  name: string;
  surfaceId: string;
  sourceComponentId: string;
  timestamp: string;
  context: Record<string, Object>;
}

export interface A2uiClientMessage {
  version: string;
  action: A2uiClientAction;
}

function validName(value: string | undefined): boolean {
  return typeof value === 'string' && value.length <= 256 && value.trim().length > 0 &&
    !/[\u0000-\u001f]/.test(value);
}

/** A2UI v0.9 子集。组件名和解析器来自同一份目录，提供给模型的指令由宿主选择。 */
export class A2uiClient {
  static capabilities(catalog?: ComponentCatalog): A2uiCapabilities {
    return {
      version: 'v0.9',
      components: A2uiV09.componentNames().concat(catalog?.customNames() ?? []),
      commands: A2uiV09.commands(),
      checks: A2uiChecks.names(),
      formats: A2uiTextFormat.names()
    };
  }

  // Catalog-driven instructions, following A2UIRender's PromptBuilder (Apache-2.0).
  static instruction(events: string[] = [], components?: ComponentCatalog): string {
    if (events.length > 32 || events.some((name: string) =>
      typeof name !== 'string' || !/^[a-zA-Z][a-zA-Z0-9_.-]{0,63}$/.test(name))) {
      throw new Error('Invalid event name in A2UI instructions');
    }
    const catalog = A2uiClient.capabilities(components);
    const extensions = components?.customNames().map((name: string) => {
      const type = components.extensionType(name);
      const attributes = components.allowedProps(name).join(', ');
      if (type === 'grid') { return name + '(' + attributes + ', children) 的 children 引用 1 到 4 个子组件 id'; }
      if (type === 'slider') { return name + '(' + attributes + ') 的 value 可双向绑定'; }
      return name + '(' + attributes + ') 是叶组件';
    }) ?? [];
    const names = catalog.components.filter((name: string) => events.length > 0 || name !== 'Button');
    const actions = events.length === 0 ? '不要生成按钮。' :
      'Button 用 child 引用标签，action.event.name 只用 ' + events.join('、') +
      '，context 只包含业务需要的字段。提交条件写在按钮的 checks 中。';
    return [
      '用中文和 Markdown 回答。需要交互时使用 a2ui 代码围栏，每行一个完整 JSON 对象，每个围栏独立。',
      'version 为 ' + catalog.version + '，每行只含一种命令：' + catalog.commands.join('、') + '。同一围栏使用同一个 surfaceId。',
      '先用 updateComponents 声明 components，根 id 为 root，布局的 children 引用子 id。再用 updateDataModel 写入数据。',
      '只用这些组件：' + names.join('、') + '。属性用 {"path":"/字段名"} 绑定。' + actions,
      'Modal 的 trigger 和 content 分别引用打开入口和弹窗内容的组件 id。确认操作放在弹窗内。' +
        (extensions.length ? '已注册扩展只用括号内属性，' + extensions.join('、') + '。' : ''),
      'Text.text 支持 ' + catalog.formats.join('、') + '。DateTimeInput 需打开 enableDate 或 enableTime，value 用 ISO 8601 字符串。',
      'Video 和 AudioPlayer 的 url 使用 HTTPS，播放由用户触发，资源须经宿主授权。' +
        'regex 的 args.pattern 只接受静态字符串，最多 256 个码点，args.value 最多 4096 个码点。',
      '校验用 checks 数组，每项含 condition 和 message。可用函数：' + catalog.checks.join('、') + '。禁止脚本和外部函数。',
      '```a2ui',
      '{"version":"v0.9","updateComponents":{"surfaceId":"todo","components":[' +
        '{"id":"root","component":"CheckBox","label":"已准备好","value":{"path":"/ready"}}]}}',
      '{"version":"v0.9","updateDataModel":{"surfaceId":"todo","path":"/","value":{"ready":false}}}',
      '```'
    ].join('\n');
  }

  /** 只编码 event 按钮。输入变化和 functionCall 仍由宿主本地处理。 */
  static actionMessage(event: A2uiAction, timestampMs: number = Date.now()): A2uiClientMessage {
    if (event.type !== A2uiActionType.PRESS || !event.name || !validName(event.name) ||
      !validName(event.surfaceId) || !validName(event.componentId)) {
      throw new Error('Expected a named A2UI button event');
    }
    if (!Number.isFinite(timestampMs) || timestampMs < 0 || timestampMs > 253402300799999) {
      throw new Error('Invalid action timestamp');
    }
    const context: Record<string, Object> = event.context === undefined ? {} : A2uiDataModel.object(event.context);
    return {
      version: 'v0.9',
      action: {
        name: event.name, surfaceId: event.surfaceId, sourceComponentId: event.componentId,
        timestamp: new Date(timestampMs).toISOString(), context
      }
    };
  }
}
