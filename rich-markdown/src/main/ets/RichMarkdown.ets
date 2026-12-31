import { Markdown, MarkdownController, MarkdownPlugin, PluginNode } from '@luvi/lv-markdown-in';
import {
  ChatTheme, MarkdownActions, MarkdownBlock, MarkdownCopyHandler, MarkdownDocument, MarkdownInlineParser,
  MarkdownExport, MarkdownReferences, MarkdownRenderer, MarkdownRun, MarkdownRuns, StreamingMarkdownParser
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
struct RichRegion {
  @Require @Param run: MarkdownRun;
  @Param receiving: boolean = false;
  @Event onPreview: (raw: string) => void = () => {};
  @Param slot: number = 0;
  @Param wrapCode: boolean = true;
  @Param identity: string = '';
  @Param theme: ChatTheme = ChatTheme.default();
  @Param enableMermaid: boolean = false;
  @Param allowImage: (url: string) => boolean = () => false;
  @Require @Param references: MarkdownReferences;
  @Param selection: boolean = false;
  @Param tablePreview: boolean = false;
  @Event onLink: (url: string) => void = () => {};
  @Event onCitation: (index: number) => void = () => {};
  @Event onCopied: MarkdownCopyHandler = () => {};
  @Event onError: (code: number, message: string) => void = () => {};
  @Event onStage: (stage: string) => void = () => {};
  @Provider('arkGenieCitations') scope: CitationScope = new CitationScope();
  @Local private failed: boolean = false;
  @Local private version: number = 0;
  @Local private mount: number = 0;
  @Local private plugins: MarkdownPlugin[] = [];

  @Local private waiting: boolean = false;
  private actionsReady: boolean = false;
  private codeReady: boolean = false;
  private timer: number = -1;
  private controller: MarkdownController = new MarkdownController();
  private state: MarkdownRenderState = new MarkdownRenderState();

  aboutToAppear(): void {
    this.scope.select = (index: number) => this.onCitation(index);
    if (this.run.start && !this.run.native && !this.run.streaming && this.run.text.length > 8192 &&
      !this.references.navigation?.current && !this.selection) {
      this.waiting = true;
      this.timer = setTimeout(() => { this.waiting = false; this.refresh(); }, 180);
    } else { this.refresh(); }
  }

  aboutToDisappear(): void {
    clearTimeout(this.timer);
    this.state.dispose();
  }

  @Monitor('run.text', 'identity', 'run.streaming', 'references', 'receiving')
  refresh(): void {
    if (this.waiting) { return; }
    const version = this.state.update(this.identity, this.run.text, this.run.streaming, this.receiving);
    if (this.run.native) { return; }
    const countChanged = this.scope.count !== this.references.citations;
    this.scope.count = this.references.citations;
    if (this.version !== version || countChanged) {
      this.mount++;
      this.version = version;
      this.failed = this.state.failed;
      this.configure();
    } else if (!this.failed) { this.updateActions(); }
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
    this.actionsReady = false;
    this.codeReady = false;
    this.controller = new MarkdownController();
    this.controller.setThreadRenderEnable(true)
      .setLazyRender(!this.selection)
      .setLazyPreloadBlockCount(3)
      .setSetextHeadingEnable(true)
      .setCodeBlockAutoCollapseEnable(!this.selection)
      .setCodeBlockAutoCollapseThreshold(18)
      .setCodeBlockWrapEnable(this.wrapCode)
      .setCodeBlockActionAreaVisible(false)
      .setCodeBlockCopyVisible(false)
      .setCodeBlockFullscreenVisible(false)
      .setTableMinColumnWidth(64)
      .setTableMaxColumnWidth(this.tablePreview ? 280 : 220)
      .setTableTitleFontWeight(FontWeight.Bold)
      .setTableCellPadding({ top: 10, bottom: 10, left: 10, right: 10 })
      .setTableCellMinHeight(42)
      .setHtmlPreviewEnable(false)
      .setHtmlPreviewJavaScriptEnable(false)
      .setWebPreviewPoolEnable(false)
      .setMermaidSecurityLevel('strict')
      .setImageLoadProxy((url: string): string =>
        MarkdownInlineParser.allowImage(url, this.allowImage) ? url : '')
      .setImageClickListener((url: string): boolean => !MarkdownInlineParser.allowImage(url, this.allowImage))
      .setHyperlinkClickListener((_title: string, url: string): boolean => {
        if (MarkdownInlineParser.safeLink(url)) { this.onLink(url); }
        return true;
      });
    this.updateActions();
    this.applyStyle();
  }

  // These properties are observed by lv-markdown-in. Enabling actions on
  // the existing controller preserves images and the reader's selection.
  private updateActions(): void {
    if (this.run.streaming) { return; }
    if (!this.actionsReady) {
      this.actionsReady = true;
      this.controller.setTextSelectionEnable(this.selection)
        .setTextSelectionCopyListener((text: string) => this.copy('selection', text))
        .setTableCopyClickListener((text: string) => this.copy('table', text))
        .setTableDownloadClickListener((text: string) => this.copyTable(text));
      if (!this.tablePreview && !this.selection) {
        this.controller.setTableExpandClickListener((raw: string) => {
          if (!this.run.streaming && raw) { this.onPreview(raw); }
        });
      }
    }
    if (this.codeReady || !/^ {0,3}(?:`{3,}|~{3,})/m.test(this.run.text)) { return; }
    const blocks = new StreamingMarkdownParser().update(this.run.text);
    if (blocks.some((block: MarkdownBlock) => block.kind === 'code' && !block.closed)) { return; }
    this.codeReady = true;
    this.controller.setCodeCopyListener((text: string) => this.copy('code', text))
      .setCodeBlockCopyVisible(true)
      .setCodeBlockFullscreenVisible(true)
      .setCodeBlockActionAreaVisible(true);
  }

  private copy(kind: string, text: string): void {
    if (!this.run.streaming) { MarkdownActions.copy(this.getUIContext(), kind, text, this.onCopied); }
  }

  private copyTable(text: string): void {
    const tsv = MarkdownExport.fromSource(text, this.references);
    if (tsv) { this.copy('tsv', tsv); }
    else { MarkdownActions.notify(this.getUIContext(), '表格过大或格式不完整，请复制原文'); }
  }

  @Monitor('theme', 'enableMermaid', 'allowImage', 'wrapCode')
  refreshStyle(): void {
    if (!this.waiting && !this.run.native) { this.mount++; this.configure(); }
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
      .setCodeBlockActionBackgroundColor(this.theme.codeBlockBackground)
      .setCodeBlockBackgroundColor(this.theme.quoteBackground)
      .setTableTitleBackgroundColor(this.theme.codeBlockBackground)
      .setTableInterleaveBackgroundColor(this.theme.quoteBackground)
      .setTableTitleTextColor(this.theme.assistantTextColor)
      .setHyperlinkTextColor(this.theme.quoteBorderColor);
    this.controller.setTableNormalTextColor(this.theme.assistantTextColor);
    this.controller.setTableInterleaveTextColor(this.theme.assistantTextColor);
  }

  private stage(mount: number, name: string): void {
    if (mount === this.mount && this.state.accepts(this.version)) { this.onStage(name); }
  }

  build() {
    Column() {
      if (this.run.native || this.failed) {
        MarkdownRenderer({
          content: this.run.text, slot: this.slot, start: this.run.start, streaming: this.run.streaming,
          theme: this.theme, references: this.references, onLink: this.onLink, onCitation: this.onCitation,
          onCopied: this.onCopied, allowImage: this.allowImage
        })
      } else if (!this.waiting) {
        ForEach([this.mount], (mount: number) => {
          Markdown({
            text: this.run.text, plugins: this.plugins, controller: this.controller,
            callback: {
              parseStart: () => this.stage(mount, 'parseStart'),
              parseEnd: () => this.stage(mount, 'parseEnd'),
              prepareStart: () => this.stage(mount, 'prepareStart'),
              renderStart: () => this.stage(mount, 'renderStart'),
              complete: () => this.stage(mount, 'complete'),
              fail: (code: number, message: string) => {
                if (mount === this.mount && this.state.fail(this.version)) {
                  this.failed = true;
                  this.onStage('fail');
                  this.onError(code, message);
                }
              }
            }
          }).width('100%')
        }, (mount: number) => String(mount))
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}

@ComponentV2
export struct RichMarkdown {
  @Require @Param content: string;
  @Param slot: number = 0;
  @Param wrapCode: boolean = true;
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
  @Event onStage: (stage: string) => void = () => {};
  @Local private sheet: string = '';
  @Local private table: string = '';
  @Local private sections: string[] = [];
  @Local private page: number = 0;
  @Local private resolved: MarkdownReferences = new MarkdownReferences();
  @Local private runs: MarkdownRun[] = [];
  private document: MarkdownDocument = new MarkdownDocument();
  private splitter: MarkdownRuns = new MarkdownRuns();
  private owner: string = '';

  aboutToAppear(): void { this.refresh(); }

  @Monitor('content', 'identity', 'references', 'streaming', 'allowImage', 'slot')
  refresh(): void {
    if (this.owner !== this.identity) {
      this.owner = this.identity;
      this.splitter = new MarkdownRuns();
      this.sheet = '';
      this.sections = [];
    }
    this.resolved = this.references ?? this.document.update([this.content], this.streaming);
    this.runs = this.splitter.update(this.content, this.streaming, this.resolved, this.allowImage, this.slot);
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
      if (this.sheet === 'table') {
        Button('复制到表格').height(34).fontSize(14)
          .fontColor(this.theme.quoteBorderColor).backgroundColor(this.theme.quoteBackground)
          .onClick(() => {
            const tsv = MarkdownExport.fromSource(this.table, this.resolved);
            if (tsv) { MarkdownActions.copy(this.getUIContext(), 'tsv', tsv, this.onCopied); }
            else { MarkdownActions.notify(this.getUIContext(), '请复制表格原文'); }
          })
      }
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
          if (this.sheet === 'select' && this.runs.some((run: MarkdownRun) => run.native)) {
            Text(this.sections[page] ?? '').copyOption(CopyOptions.LocalDevice)
              .fontSize(this.theme.fontSize).fontColor(this.theme.assistantTextColor).width('100%')
          } else {
            RichMarkdown({
              content: this.sheet === 'table' ? this.table : (this.sections[page] ?? ''), theme: this.theme,
              tablePreview: this.sheet === 'table', selection: this.sheet === 'select', wrapCode: this.wrapCode,
              references: this.resolved, onCopied: this.onCopied, onCitation: this.onCitation,
              onLink: this.onLink, allowImage: this.allowImage, enableMermaid: this.enableMermaid
            })
          }
        }.width('100%').layoutWeight(1).align(Alignment.TopStart)
      }, (page: number) => String(page))
    }.width('100%').height('100%').padding(20).backgroundColor(this.theme.assistantBubbleColor)
  }

  build() {
    Column({ space: 10 }) {
      ForEach(this.runs, (run: MarkdownRun) => {
        RichRegion({
          run, receiving: this.streaming, identity: this.identity, slot: this.slot, theme: this.theme, wrapCode: this.wrapCode,
          enableMermaid: this.enableMermaid, allowImage: this.allowImage, references: this.resolved,
          selection: this.selection, tablePreview: this.tablePreview, onLink: this.onLink, onCitation: this.onCitation,
          onCopied: this.onCopied, onError: this.onError, onStage: this.onStage,
          onPreview: (raw: string) => { this.table = raw; this.sheet = 'table'; }
        })
      }, (run: MarkdownRun) => this.identity + '/' + run.key)
      if (!this.streaming && !this.selection && !this.tablePreview && this.content.length >= 120) {
        Button('选择文字', { type: ButtonType.Capsule }).fontSize(13)
          .height(34).fontColor(this.theme.controlColor).backgroundColor(this.theme.quoteBackground)
          .onClick(() => this.selectText())
      }
    }
    .width('100%').alignItems(HorizontalAlign.Start)
    .bindSheet(this.sheet.length > 0, this.reading(), {
      height: SheetSize.LARGE, showClose: true, onDisappear: () => { this.sheet = ''; this.sections = []; this.table = ''; }
    })
  }
}
