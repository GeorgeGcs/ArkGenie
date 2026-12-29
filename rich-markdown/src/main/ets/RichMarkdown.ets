import { Markdown, MarkdownController } from '@luvi/lv-markdown-in';
import { ChatTheme, MarkdownInlineParser, MarkdownRenderer } from '@arkgenie/chat-ui';

/** 宿主决定哪些图片可以加载。模型生成的 HTML 不进入网页预览。 */
@ComponentV2
export struct RichMarkdown {
  @Require @Param content: string;
  @Param theme: ChatTheme = ChatTheme.default();
  @Param enableMermaid: boolean = false;
  @Param allowImage: (url: string) => boolean = (_url: string) => false;
  @Event onLink: (url: string) => void = () => {};
  @Event onError: (code: number, message: string) => void = () => {};
  @Local private failed: boolean = false;
  private controller: MarkdownController = new MarkdownController();

  aboutToAppear(): void {
    this.controller.setThreadRenderEnable(true)
      .setLazyRender(true)
      .setLazyPreloadBlockCount(3)
      .setSetextHeadingEnable(true)
      .setCodeBlockAutoCollapseEnable(true)
      .setCodeBlockAutoCollapseThreshold(18)
      .setHtmlPreviewEnable(false)
      .setHtmlPreviewJavaScriptEnable(false)
      .setWebPreviewPoolEnable(false)
      .setMermaidSecurityLevel('strict')
      .setImageLoadProxy((url: string): string =>
        /^https:\/\//i.test(url) && MarkdownInlineParser.safeLink(url) && this.allowImage(url) ? url : '')
      .setImageClickListener((_url: string): boolean => true)
      .setHyperlinkClickListener((_title: string, url: string): boolean => {
        if (MarkdownInlineParser.safeLink(url)) { this.onLink(url); }
        return true;
      });
    this.applyStyle();
  }

  @Monitor('theme', 'enableMermaid')
  applyStyle(): void {
    this.controller.setMermaidEnable(this.enableMermaid)
      .setTextColor(this.theme.assistantTextColor)
      .setTextSize(this.theme.fontSize)
      .setQuoteBackgroundColor(this.theme.quoteBackground)
      .setTableBackgroundColor(this.theme.fullWidthReplies ? this.theme.assistantBubbleColor : this.theme.backgroundColor)
      .setTableBorderRadius(12)
      .setCodeBlockBorderRadius(12)
      .setTableTitleBackgroundColor(this.theme.codeBlockBackground)
      .setTableInterleaveBackgroundColor(this.theme.quoteBackground)
      .setTableTitleTextColor(this.theme.assistantTextColor)
      .setHyperlinkTextColor(this.theme.quoteBorderColor);
    this.controller.setTableNormalTextColor(this.theme.assistantTextColor);
    this.controller.setTableInterleaveTextColor(this.theme.assistantTextColor);
  }

  build() {
    // 上游的本地资源语法会绕开图片代理，聊天内容中按普通文本处理。
    if (this.failed || this.content.includes('$rawfile(')) {
      MarkdownRenderer({ content: this.content, theme: this.theme, onLink: this.onLink })
    } else {
      Markdown({
        text: this.content,
        controller: this.controller,
        callback: {
          fail: (code: number, message: string) => {
            this.failed = true;
            this.onError(code, message);
          }
        }
      }).width('100%')
    }
  }
}
