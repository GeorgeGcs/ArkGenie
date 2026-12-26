import {
  A2uiComponentNode,
  A2uiMessage,
  A2uiOp,
  A2uiProps,
  A2uiRendererController,
  A2uiSurfaceView
} from '@arkgenie/genui';
import { MarkdownRenderer } from '@arkgenie/chat-ui';

interface DemoBinding {
  path: string;
}

/** Markdown 插槽与数据绑定示例。 */
@ComponentV2
export struct GenUiDemo {
  private controller: A2uiRendererController = new A2uiRendererController();
  private readonly surfaceId: string = 'demo-surface';

  aboutToAppear(): void {
    const cardProps: A2uiProps = new A2uiProps();
    cardProps.set('title', '数据绑定示例');
    cardProps.set('subtitle', '点击按钮更新卡片内容');
    const card: A2uiComponentNode = {
      id: 'card',
      type: 'card',
      props: cardProps,
      children: ['body', 'action']
    };
    const bodyProps: A2uiProps = new A2uiProps();
    const binding: DemoBinding = { path: '/message' };
    bodyProps.set('text', binding);
    const body: A2uiComponentNode = {
      id: 'body',
      type: 'markdown',
      props: bodyProps,
      children: []
    };
    const actionProps: A2uiProps = new A2uiProps();
    actionProps.set('text', '发送交互事件');
    actionProps.set('action', 'demo.confirm');
    const action: A2uiComponentNode = {
      id: 'action',
      type: 'button',
      props: actionProps,
      children: []
    };
    const initialData: Record<string, Object> = {};
    initialData['message'] = '**当前状态**：等待操作';
    const messages: A2uiMessage[] = [
      { op: A2uiOp.CREATE_SURFACE, surfaceId: this.surfaceId, data: initialData },
      { op: A2uiOp.UPSERT_COMPONENT, surfaceId: this.surfaceId, component: card },
      { op: A2uiOp.UPSERT_COMPONENT, surfaceId: this.surfaceId, component: body },
      { op: A2uiOp.UPSERT_COMPONENT, surfaceId: this.surfaceId, component: action }
    ];
    for (const message of messages) {
      this.controller.apply(message);
    }
    this.controller.setActionListener((action) => {
      this.controller.apply({ op: A2uiOp.UPDATE_DATA, surfaceId: action.surfaceId,
        path: '/message', value: '**已收到**按钮操作，组件结构保持不变。' });
    });
  }

  @Builder
  renderMarkdown(content: string): void {
    MarkdownRenderer({ content })
  }

  build() {
    Column() {
      Text('生成式 UI 预览')
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .margin({ left: 12, top: 8, bottom: 2 })
      A2uiSurfaceView({
        controller: this.controller,
        surfaceId: this.surfaceId,
        markdownBuilder: this.renderMarkdown
      })
        .height(170)
    }
    .width('100%')
  }
}
