import { A2uiAction, A2uiCardStream, A2uiRendererController, ComponentCatalog } from '@arkgenie/genui';
import { DemoReplies } from './DemoReplies';

@ObservedV2
export class CardPreview {
  @Trace source: string = '';
  @Trace editing: boolean = false;
  @Trace controller: A2uiRendererController | undefined = undefined;
  @Trace surfaceId: string = '';
  @Trace error: string = '';
  @Trace events: string[] = [];
  private sequence: number = 0;

  edit(source: string): void {
    if (this.source !== source) {
      this.source = source;
      this.error = '';
    }
  }

  private message(error: string): string {
    if (error === 'Expected an A2UI object or array' || error.startsWith('Invalid A2UI JSON')) {
      return '请检查 JSON 语法，输入单个对象、数组或 JSONL。';
    }
    if (error === 'Incomplete A2UI stream' || error === 'Mismatched A2UI JSON delimiter') {
      return 'JSON 不完整，请检查引号和括号。';
    }
    if (error === 'Mixed surface IDs') { return '每次只能预览一个 surfaceId。'; }
    if (error === 'Missing card root') { return '找不到根组件，请检查 root。'; }
    if (error === 'A2UI stream is too large') { return '源码过长，请缩短后重试。'; }
    return error.slice(0, 128);
  }

  // Keep the last valid card while editing, as in lv-markdown-in's MarkdownDetail.
  render(source: string, catalog: ComponentCatalog): boolean {
    this.source = source;
    const card = new A2uiCardStream(catalog);
    try {
      card.feed(source);
      card.end();
      if (card.deleted) { throw new Error('卡片已删除'); }
    } catch (e) {
      this.error = this.message((e as Error).message);
      this.editing = true;
      return false;
    }
    this.detach();
    this.surfaceId = card.surfaceId;
    this.controller = card.controller;
    this.editing = false;
    this.error = '';
    this.events = [];
    this.sequence = 0;
    card.controller.setActionListener((action: A2uiAction) => {
      const name = action.name ? action.name.slice(0, 48) : action.type;
      const component = action.componentId.slice(0, 36);
      const line = (++this.sequence) + '   ' + name + '   ·   ' + component;
      this.events = [line].concat(this.events.slice(0, 19));
      if (!catalog.profile.strict) { DemoReplies.handle('preview', action, card.controller); }
    });
    return true;
  }

  pause(): void {
    this.controller?.dismissModal(this.surfaceId);
    this.controller?.cancelSubmit(this.surfaceId);
  }

  detach(): void {
    this.pause();
    this.controller?.setActionListener(() => {});
  }
}
