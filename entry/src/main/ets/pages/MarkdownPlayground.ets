import {
  ChatTheme, MarkdownActions, MarkdownAnchor, MarkdownDocument, MarkdownNavigation,
  MarkdownPreview, MarkdownReferences, MarkdownRenderer, MarkdownViewport
} from '@arkgenie/chat-ui';
import { RichMarkdown } from '@arkgenie/rich-markdown';
import { markdownSample } from '../config/MarkdownSamples';

const SAMPLES: string[] = ['宽表', '引用与脚注', '公式', '长代码', '10 KiB', '50 KiB', '100 KiB', '混排'];

@ComponentV2
struct OptionChip {
  @Require @Param label: string;
  @Require @Param active: boolean;
  @Require @Param theme: ChatTheme;
  @Event selectOption: () => void = () => {};

  build() {
    Button(this.label, { type: ButtonType.Capsule })
      .fontSize(14).height(34).fontWeight(this.active ? FontWeight.Medium : FontWeight.Normal)
      .fontColor(this.active ? this.theme.quoteBorderColor : this.theme.controlColor)
      .backgroundColor(this.active ? this.theme.assistantBubbleColor : Color.Transparent)
      .padding({ left: 10, right: 10 }).onClick(() => this.selectOption())
  }
}

@ComponentV2
export struct MarkdownPlayground {
  @Event onBack: () => void = () => {};
  @Local private enhanced: boolean = true;
  @Local private selected: number = 7;
  @Local private editing: boolean = false;
  @Local private source: string = markdownSample(7);
  @Local private cursor: number = this.source.length;
  @Local private playing: boolean = false;
  @Local private fast: boolean = false;
  @Local private theme: ChatTheme = ChatTheme.reading();
  @Local private dark: boolean = false;
  @Local private large: boolean = false;
  private preview: MarkdownPreview = new MarkdownPreview();
  private scroll: Scroller = new Scroller();
  private viewport: MarkdownViewport = new MarkdownViewport(this.scroll);
  private document: MarkdownDocument = new MarkdownDocument();
  @Local private navigation: MarkdownNavigation | undefined = undefined;
  @Local private wrapCode: boolean = true;
  @Local private directory: boolean = false;
  @Local private indexed: boolean = false;
  private timer: number = -1;

  aboutToAppear(): void {
    this.navigation = this.viewport.connect(this.getUIContext());
  }

  aboutToDisappear(): void {
    this.pause();
    if (this.navigation) { this.navigation.current = ''; }
  }

  @Computed
  get references(): MarkdownReferences {
    return this.document.update([this.source.slice(0, this.cursor)], this.cursor < this.source.length, 0,
      this.navigation, this.indexed);
  }

  @Computed
  get rendered(): string {
    return this.preview.render(this.source.slice(0, this.cursor), this.cursor < this.source.length);
  }

  private pause(): void {
    clearTimeout(this.timer);
    this.playing = false;
  }

  private next(): void {
    if (this.cursor >= this.source.length) {
      this.cursor = 0;
      this.scroll.scrollEdge(Edge.Top);
    }
    let end = Math.min(this.source.length, this.cursor + (this.source.length > 4096 ? 512 : 12));
    if (end < this.source.length && (this.source.charCodeAt(end) & 0xFC00) === 0xDC00) { end++; }
    this.cursor = end;
    if (end === this.source.length) { this.pause(); }
    if (this.playing) { this.timer = setTimeout(() => this.next(), this.fast ? 45 : 160); }
  }

  private reset(index: number): void {
    this.pause();
    if (this.navigation) { this.navigation.current = ''; }
    this.indexed = false;
    this.selected = index;
    this.source = markdownSample(index);
    this.cursor = this.source.length;
    this.scroll.scrollEdge(Edge.Top);
  }

  private changeTheme(): void {
    const theme = this.dark ? ChatTheme.dark() : ChatTheme.reading();
    theme.fullWidthReplies = true;
    if (this.large) { theme.fontSize = 21; }
    this.theme = theme;
  }

  private link(url: string): void {
    this.getUIContext().showAlertDialog({ title: '链接地址', message: url,
      confirm: { value: '关闭', action: () => {} } });
  }

  @Builder
  header(): void {
    Row() {
      Button({ type: ButtonType.Circle }) {
        SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(22).fontColor([this.theme.assistantTextColor])
      }.width(40).height(40).backgroundColor(Color.Transparent).onClick(() => this.onBack())
        .accessibilityText('返回示例首页')
      Text('Markdown').fontSize(19).fontWeight(FontWeight.Bold)
        .fontColor(this.theme.assistantTextColor).layoutWeight(1)
      OptionChip({ label: this.editing ? '预览' : '原文', active: true, theme: this.theme, selectOption: () => {
        this.pause();
        this.editing = !this.editing;
        this.cursor = this.source.length;
      } })
      OptionChip({ label: '复制原文', active: false, theme: this.theme, selectOption: () => {
        MarkdownActions.copy(this.getUIContext(), 'source', this.source, () => {});
      } })
    }.width('100%').height(56).padding({ left: 6, right: 8 })
    Scroll() {
      Row({ space: 4 }) {
        ForEach([7, 0, 1, 2, 3, 4, 5, 6], (index: number) => {
          OptionChip({ label: SAMPLES[index], active: this.selected === index, theme: this.theme,
            selectOption: () => this.reset(index) })
        }, (index: number) => String(index))
      }.padding({ left: 14, right: 14 })
    }.width('100%').scrollable(ScrollDirection.Horizontal).align(Alignment.Start).scrollBar(BarState.Off)
  }

  @Builder
  contents(): void {
    Column({ space: 10 }) {
      Text('目录').fontSize(21).fontWeight(FontWeight.Bold).fontColor(this.theme.assistantTextColor).width('100%')
      if (this.references.outline.headings.length === 0) {
        Text('当前内容没有标题').fontSize(15).fontColor(this.theme.controlColor)
      }
      List() {
        Repeat<MarkdownAnchor>(this.references.outline.headings).each((entry: RepeatItem<MarkdownAnchor>) => {
          ListItem() {
            Text(entry.item.label).width('100%').fontSize(entry.item.level <= 2 ? 17 : 15)
              .fontColor(this.theme.assistantTextColor).fontWeight(entry.item.level <= 2 ? FontWeight.Medium : FontWeight.Normal)
              .padding({ left: Math.max(0, entry.item.level - 2) * 16, top: 13, bottom: 13 })
          }.onClick(() => {
            this.navigation?.jump(entry.item);
            this.directory = false;
          })
        }).key((item: MarkdownAnchor) => item.key).virtualScroll()
      }.width('100%').layoutWeight(1)
    }.width('100%').height('100%').padding(20).backgroundColor(this.theme.assistantBubbleColor)
  }

  @Builder
  controls(): void {
    Row() {
      OptionChip({ label: '原生', active: !this.enhanced, theme: this.theme, selectOption: () => { this.enhanced = false; } })
      OptionChip({ label: '增强', active: this.enhanced, theme: this.theme, selectOption: () => { this.enhanced = true; } })
      OptionChip({ label: '目录', active: this.directory, theme: this.theme, selectOption: () => {
        this.pause();
        this.indexed = true;
        this.directory = true;
      } })
      Blank()
      OptionChip({ label: '大字', active: this.large, theme: this.theme, selectOption: () => { this.large = !this.large; this.changeTheme(); } })
      OptionChip({ label: '深色', active: this.dark, theme: this.theme, selectOption: () => { this.dark = !this.dark; this.changeTheme(); } })
    }.width('100%').padding({ left: 14, right: 14 })
    Scroll(this.scroll) {
      Column() {
        if (this.enhanced) {
          RichMarkdown({
            content: this.rendered, streaming: this.cursor < this.source.length, theme: this.theme,
            references: this.references, wrapCode: this.wrapCode,
            identity: String(this.selected), onLink: (url: string) => this.link(url)
          })
        } else {
          MarkdownRenderer({
            content: this.rendered, streaming: this.cursor < this.source.length, theme: this.theme,
            references: this.references, onLink: (url: string) => this.link(url)
          })
        }
      }.padding(15).width('100%').backgroundColor(this.theme.assistantBubbleColor).borderRadius(18)
    }.id(this.viewport.id).width('100%').padding({ left: 14, right: 14 }).layoutWeight(1).align(Alignment.TopStart)
      .bindSheet(this.directory, this.contents(), {
        height: SheetSize.MEDIUM, showClose: true, onDisappear: () => { this.directory = false; }
      })
    Column({ space: 8 }) {
      Progress({ value: this.cursor, total: Math.max(1, this.source.length) })
        .height(4).width('100%').color(this.theme.quoteBorderColor).backgroundColor(this.theme.codeBlockBackground)
      Row({ space: 5 }) {
        Button(this.playing ? '暂停' : (this.cursor < this.source.length ? '继续' : '流式回放'))
          .fontSize(14).backgroundColor('#1765E9').height(36).enabled(this.source.length > 0)
          .onClick(() => {
            if (this.playing) { this.pause(); }
            else { this.playing = true; this.next(); }
          })
        OptionChip({ label: '单步', active: false, theme: this.theme, selectOption: () => { this.pause(); this.next(); } })
        OptionChip({ label: this.fast ? '快放' : '常速', active: false, theme: this.theme, selectOption: () => { this.fast = !this.fast; } })
        if (this.enhanced && this.source.includes('```')) {
          OptionChip({ label: this.wrapCode ? '横滑' : '换行', active: false, theme: this.theme,
            selectOption: () => { this.wrapCode = !this.wrapCode; } })
        }
        Blank()
        OptionChip({ label: '看全文', active: false, theme: this.theme, selectOption: () => { this.pause(); this.cursor = this.source.length; } })
      }.width('100%')
    }.padding({ left: 16, right: 10, bottom: 12 }).width('100%')
  }

  build() {
    Column({ space: 12 }) {
      this.header()
      if (this.editing) {
        Column({ space: 12 }) {
          TextArea({ text: this.source, placeholder: '输入 Markdown' })
            .fontFamily('monospace').fontSize(14).fontColor(this.theme.assistantTextColor)
            .placeholderColor(this.theme.hintTextColor).caretColor(this.theme.quoteBorderColor)
            .width('100%').layoutWeight(1).padding(16).backgroundColor(this.theme.assistantBubbleColor)
            .onChange((value: string) => { this.source = value; this.cursor = value.length; })
          Row() {
            OptionChip({ label: '恢复示例', active: false, theme: this.theme, selectOption: () => this.reset(this.selected) })
            Blank()
            OptionChip({ label: '清空', active: false, theme: this.theme, selectOption: () => { this.source = ''; this.cursor = 0; } })
          }.width('100%')
        }.layoutWeight(1).padding({ left: 16, right: 16, bottom: 16 })
      } else {
        this.controls()
      }
    }.width('100%').height('100%').backgroundColor(this.theme.backgroundColor)
  }
}
