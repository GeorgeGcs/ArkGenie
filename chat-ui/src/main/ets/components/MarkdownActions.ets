// Clipboard feedback adapted from lv-markdown-in's DemoFeedback.ets (MIT).
import { pasteboard } from '@kit.BasicServicesKit';
import { UIContext } from '@kit.ArkUI';

export type MarkdownCopyHandler = (kind: string, text: string) => void;

export class MarkdownActions {
  static notify(ui: UIContext, message: string): void {
    try { ui.getPromptAction().showToast({ message, duration: 1800 }); }
    catch (_) { /* The host may already have closed the sheet. */ }
  }

  static async copy(ui: UIContext, kind: string, text: string, onCopied: MarkdownCopyHandler): Promise<boolean> {
    if (!text) { return false; }
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
      await pasteboard.getSystemPasteboard().setData(data);
    } catch (_) {
      MarkdownActions.notify(ui, '复制失败，请重试');
      return false;
    }
    MarkdownActions.notify(ui, '已复制');
    onCopied(kind, text);
    return true;
  }
}
