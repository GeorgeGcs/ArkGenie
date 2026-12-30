import { Markdown, MarkdownController, MarkdownPlugin, PluginNode } from '@luvi/lv-markdown-in';
import {
  ChatTheme, MarkdownActions, MarkdownBlock, MarkdownCopyHandler, MarkdownDocument, MarkdownInlineParser,
  MarkdownReferences, MarkdownRenderer, StreamingMarkdownParser
} from '@arkgenie/chat-ui';
import { MarkdownRenderState, selectionPages } from './MarkdownRenderState';

// lv-markdown-in PluginDemoPage, TableInteractionDemoPage and TextSelectionDemoPage (MIT).
// Match only indexes supplied by the host. A model cannot provide a URL for a citation.
@ObservedV2
class CitationScope {
  @Trace theme: ChatTheme = ChatTheme.default();
  @Trace count: number = 0;
  select: (index: number) => void = () => {};
}

@ComponentV2
struct Citation {
  @Require @Param node: PluginNode;
  @Consumer('arkGenieCitations') scope: CitationScope = new CitationScope();

  build() {
    Text(this.node.groups?.[0] ?? '').fontSize(12).fontWeight(FontWeight.Medium)
      .textAlign(TextAlign.Center).width('100%').height('100%')
      .fontColor(this.scope.theme.quoteBorderColor).backgroundColor(this.scope.theme.codeBlockBackground)
      .borderRadius(8).accessibilityText('来源 ' + this.node.groups?.[0])
      .onClick(() => {
        const id = Number(this.node.groups?.[0]);
        if (id > 0 && id <= this.scope.count) { this.scope.select(id); }
      })
  }
}

@Builder
function renderCitation(node: PluginNode): void {
  Citation({ node: node })
}

@ComponentV2
export struct RichMarkdown {
  @Require @Param content: string;
  @Param identity: string = '';
  @Param streaming: boolean = false;
  @Param theme: ChatTheme = ChatTheme.default();
  @Param enableMermaid: boolean = false;
  @Param allowImage: (url: string) => boolean = () => false;
  @Param references: MarkdownReferences | undefined = undefined;
  @Param selection: boolean = false;
  @Param tablePreview: boolean = false;
  @Event onLink: (url: string) => void = () => {};
  @Event onCitation: (index: number) => void = () => {};
  @Event onCopied: MarkdownCopyHandler = () => {};
  @Event onError: (code: number, message: string) => void = () => {};
  @Provider('arkGenieCitations') scope: CitationScope = new CitationScope();
  @Local private failed: boolean = false;
  @Local private version: number = 0;
  @Local private mount: number = 0;
  @Local private sheet: string = '';
  @Local private table: string = '';
  @Local private sections: string[] = [];
  @Local private page: number = 0;
  @Local private plugins: MarkdownPlugin[] = [];
  @Local private resolved: MarkdownReferences = new MarkdownReferences();
  private controller: MarkdownController = new MarkdownController();
  private state: MarkdownRenderState = new MarkdownRenderState();
  private document: MarkdownDocument = new MarkdownDocument();

  aboutToAppear(): void {
    this.scope.select = (index: number) => this.onCitation(index);
    this.refresh();
  }

  aboutToDisappear(): void { this.state.dispose(); }

  @Monitor('content', 'identity', 'streaming', 'references')
  refresh(): void {
    const version = this.state.update(this.identity, this.content, this.streaming);
    this.resolved = this.references ?? this.document.update([this.content], this.streaming);
    const countChanged = this.scope.count !== this.resolved.citations;
    this.scope.count = this.resolved.citations;
    if (this.version !== version || countChanged) {
      this.mount++;
      this.version = version;
      this.failed = this.state.failed;
      this.sheet = '';
      this.sections = [];
      this.configure();
    }
    this.configureCitations();
  }

  private configureCitations(): void {
    const count = Math.min(256, this.scope.count);
    if (!count) {
      if (this.plugins.length) { this.plugins = []; }
      return;
    }
    const numbers: string[] = [];
    for (let i = 1; i <= count; i++) { numbers.push(String(i)); }
    const pattern = '\\[ref_(' + numbers.join('|') + ')\\]';
    if (this.plugins[0]?.pattern === pattern) { return; }
    this.plugins = [{
      key: 'reference', display: 'inline', pattern, matchMode: 'inline-prefix', selectable: true,
      inlineLayout: (_node: PluginNode) => ({ width: 26, height: 20 }),
      render: wrapBuilder<[PluginNode]>(renderCitation)
    }];
  }

  private configure(): void {
    const ready = !this.streaming;
    const code = ready && /^(?: {0,3})(?:`{3,}|~{3,})/m.test(this.content);
    const complete = code && !new StreamingMarkdownParser().update(this.content)
      .some((block: MarkdownBlock) => block.kind === 'code' && !block.closed);
    this.controller = new MarkdownController();
    this.controller.setThreadRenderEnable(true)
      .setLazyRender(!this.selection)
      .setLazyPreloadBlockCount(3)
      .setSetextHeadingEnable(true)
      .setCodeBlockAutoCollapseEnable(!this.selection)
      .setCodeBlockAutoCollapseThreshold(18)
      .setCodeBlockActionAreaVisible(complete)
      .setHtmlPreviewEnable(false)
      .setHtmlPreviewJavaScriptEnable(false)
      .setWebPreviewPoolEnable(false)
      .setMermaidSecurityLevel('strict')
      .setImageLoadProxy((url: string): string =>
        MarkdownInlineParser.allowImage(url, this.allowImage) ? url : '')
      .setImageClickListener((_url: string): boolean => true)
      .setHyperlinkClickListener((_title: string, url: string): boolean => {
        if (MarkdownInlineParser.safeLink(url)) { this.onLink(url); }
        return true;
      });
    if (ready) {
      this.controller.setTextSelectionEnable(this.selection)
        .setTextSelectionCopyListener((text: string) => this.copy('selection', text))
        .setTableCopyClickListener((text: string) => this.copy('table', text));
      if (complete) { this.controller.setCodeCopyListener((text: string) => this.copy('code', text)); }
      if (!this.tablePreview && !this.selection) {
        this.controller.setTableExpandClickListener((raw: string) => {
          if (!this.streaming && raw) { this.table = raw; this.sheet = 'table'; }
        });
      }
    }
    this.applyStyle();
  }

  private copy(kind: string, text: string): void {
    if (!this.streaming) { MarkdownActions.copy(this.getUIContext(), kind, text, this.onCopied); }
  }

  @Monitor('theme', 'enableMermaid', 'allowImage')
  refreshStyle(): void {
    this.mount++;
    this.configure();
  }

  private applyStyle(): void {
    this.scope.theme = this.theme;
    this.controller.setMermaidEnable(this.enableMermaid)
      .setTextColor(this.theme.assistantTextColor)
      .setTitleColor(this.theme.assistantTextColor)
      .setLatexMathTextColor(this.theme.darkMode ? 0xFFE8EAED : 0xFF182431)
      .setLatexMathTextSize(typeof this.theme.fontSize === 'number' ? this.theme.fontSize : 16)
      .setInlineCodeColor(this.theme.codeTextColor)
      .setInlineCodeBackgroundColor(this.theme.codeBlockBackground)
      .setQuoteTextColor(this.theme.controlColor)
      .setQuoteBorderColor(this.theme.quoteBorderColor)
      .setUlPointColor(this.theme.controlColor)
      .setTableActionIconColor(this.theme.darkMode ? '#FFB4BECF' : '#FF536174')
      .setCodeBlockTheme(this.theme.darkMode ? 'dark' : 'light')
      .setMermaidTheme(this.theme.darkMode ? 'dark' : 'light')
      .setTextSize(this.tablePreview ? 19 : this.theme.fontSize)
      .setQuoteBackgroundColor(this.theme.quoteBackground)
      .setTableBackgroundColor(this.theme.fullWidthReplies ? this.theme.assistantBubbleColor : this.theme.backgroundColor)
      .setTableActionBackgroundColor(this.theme.quoteBackground)
      .setTableBorderRadius(12)
      .setCodeBlockBorderRadius(12)
      .setTableTitleBackgroundColor(this.theme.codeBlockBackground)
      .setTableInterleaveBackgroundColor(this.theme.quoteBackground)
      .setTableTitleTextColor(this.theme.assistantTextColor)
      .setHyperlinkTextColor(this.theme.quoteBorderColor);
    this.controller.setTableNormalTextColor(this.theme.assistantTextColor);
    this.controller.setTableInterleaveTextColor(this.theme.assistantTextColor);
  }

  private selectText(): void {
    const text = this.content.replace(/\r\n?/g, '\n');
    const blocks = new StreamingMarkdownParser().update(text);
    this.sections = selectionPages(text, blocks.map((block: MarkdownBlock) => block.offset));
    this.page = 0;
    this.sheet = 'select';
  }

  @Builder
  reading(): void {
    Column({ space: 14 }) {
      Text(this.sheet === 'table' ? '表格预览' : '长按选择文字')
        .fontSize(21).fontWeight(FontWeight.Bold).width('100%').fontColor(this.theme.assistantTextColor)
      if (this.sheet === 'select' && this.sections.length > 1) {
        Row() {
          Button('上一页').fontSize(14).height(34).backgroundColor(this.theme.quoteBackground)
            .fontColor(this.theme.controlColor).enabled(this.page > 0).onClick(() => { this.page--; })
          Text(String(this.page + 1) + ' / ' + this.sections.length).fontSize(14)
            .fontColor(this.theme.assistantTextColor)
          Button('下一页').fontSize(14).height(34).backgroundColor(this.theme.quoteBackground)
            .fontColor(this.theme.controlColor).enabled(this.page + 1 < this.sections.length)
            .onClick(() => { this.page++; })
        }.width('100%').justifyContent(FlexAlign.SpaceBetween)
      }
      ForEach([this.page], (page: number) => {
        Scroll() {
          RichMarkdown({
            content: this.sheet === 'table' ? this.table : (this.sections[page] ?? ''), theme: this.theme,
            tablePreview: this.sheet === 'table', selection: this.sheet === 'select',
            references: this.resolved, onCopied: this.onCopied, onCitation: this.onCitation,
            onLink: this.onLink, allowImage: this.allowImage, enableMermaid: this.enableMermaid
          })
        }.width('100%').layoutWeight(1).align(Alignment.TopStart)
      }, (page: number) => String(page))
    }.width('100%').height('100%').padding(20).backgroundColor(this.theme.assistantBubbleColor)
  }

  build() {
    Column({ space: 6 }) {
      if (this.failed || this.content.includes('$rawfile(') ||
        MarkdownInlineParser.needsAltText(this.content, this.allowImage) ||
        ((this.resolved.links.size > 0 || this.resolved.notes.size > 0) && this.content.includes('['))) {
        MarkdownRenderer({
          content: this.content, streaming: this.streaming, theme: this.theme, references: this.resolved,
          onLink: this.onLink, onCitation: this.onCitation, onCopied: this.onCopied, allowImage: this.allowImage
        })
      } else {
        ForEach([this.mount], (mount: number) => {
          Markdown({
            text: this.content, plugins: this.plugins, controller: this.controller,
            callback: {
              fail: (code: number, message: string) => {
                if (mount === this.mount && this.state.fail(this.version)) {
                  this.failed = true;
                  this.onError(code, message);
                }
              }
            }
          }).width('100%')
        }, (mount: number) => String(mount))
        if (!this.streaming && !this.selection && !this.tablePreview && this.content.length >= 120) {
          Button('选择文字', { type: ButtonType.Capsule }).fontSize(13)
            .height(34).fontColor(this.theme.controlColor).backgroundColor(this.theme.quoteBackground)
            .onClick(() => this.selectText())
        }
      }
    }
    .width('100%').alignItems(HorizontalAlign.Start)
    .bindSheet(this.sheet.length > 0, this.reading(), {
      height: SheetSize.LARGE, showClose: true, onDisappear: () => { this.sheet = ''; this.sections = []; this.table = ''; }
    })
  }
}
