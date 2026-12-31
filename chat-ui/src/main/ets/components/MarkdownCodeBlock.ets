import { MarkdownActions, MarkdownCopyHandler } from './MarkdownActions';
import { ChatTheme } from '../theme/ChatTheme';

@ComponentV2
export struct MarkdownCodeBlock {
  @Require @Param content: string;
  @Require @Param language: string;
  @Require @Param theme: ChatTheme;
  @Param closed: boolean = true;
  @Param expanded: boolean = false;
  @Param wrap: boolean = true;
  @Param fullscreen: boolean = false;
  @Event onWrap: () => void = () => {};
  @Local private showSheet: boolean = false;
  @Event onExpand: () => void = () => {};
  @Event onCopied: MarkdownCopyHandler = () => {};

  @Computed
  get split(): number {
    if (this.fullscreen || !this.closed) { return -1; }
    let index = -1;
    for (let line = 0; line < 14; line++) {
      index = this.content.indexOf('\n', index + 1);
      if (index < 0) { return -1; }
    }
    return index;
  }

  @Builder
  preview(): void {
    Column({ space: 12 }) {
      Text('代码预览').fontSize(21).fontWeight(FontWeight.Bold)
        .fontColor(this.theme.assistantTextColor).width('100%')
      Scroll() {
        MarkdownCodeBlock({
          content: this.content, language: this.language, theme: this.theme, wrap: this.wrap,
          fullscreen: true, onWrap: this.onWrap, onCopied: this.onCopied
        })
      }.width('100%').layoutWeight(1).align(Alignment.TopStart)
    }.width('100%').height('100%').padding(20).backgroundColor(this.theme.assistantBubbleColor)
  }

  @Builder
  source(): void {
    Text(this.split < 0 || this.expanded ? this.content : this.content.slice(0, this.split))
      .fontSize(this.fullscreen ? 17 : 14).lineHeight(this.fullscreen ? 26 : 22)
      .fontColor(this.theme.codeTextColor).fontFamily('monospace')
      .wordBreak(WordBreak.BREAK_ALL).copyOption(this.closed ? CopyOptions.InApp : CopyOptions.None)
  }

  build() {
    Column() {
      Row() {
        Text(this.language || '代码')
          .fontSize(13).fontColor(this.theme.controlColor).fontWeight(FontWeight.Medium)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
        if (this.content && this.closed) {
          Button(this.wrap ? '横滑' : '换行', { type: ButtonType.Normal })
            .fontSize(13).fontColor(this.theme.controlColor).backgroundColor(Color.Transparent)
            .height(40).padding({ left: 6, right: 6 }).accessibilityText(this.wrap ? '横向滚动' : '自动换行')
            .onClick(() => { this.onWrap(); })
          if (!this.fullscreen) {
            Button('全屏', { type: ButtonType.Normal })
              .fontSize(13).fontColor(this.theme.controlColor).backgroundColor(Color.Transparent)
              .height(40).padding({ left: 6, right: 6 }).accessibilityText('全屏查看代码')
              .onClick(() => { this.showSheet = true; })
          }
          Button({ type: ButtonType.Normal }) {
            Row({ space: 4 }) {
              SymbolGlyph($r('sys.symbol.doc_text_on_doc_text')).fontSize(15).fontColor([this.theme.controlColor])
              Text('复制').fontSize(13).fontColor(this.theme.controlColor)
            }
          }
          .padding({ top: 10, bottom: 10, left: 8 }).backgroundColor(Color.Transparent)
          .accessibilityText('复制代码')
          .onClick(() => { MarkdownActions.copy(this.getUIContext(), 'code', this.content, this.onCopied); })
        }
      }
      .width('100%').constraintSize({ minHeight: 40 })
      .padding({ left: 12, right: 12 }).backgroundColor(this.theme.codeBlockBackground)
      if (this.wrap) {
        Column() { this.source() }.width('100%').alignItems(HorizontalAlign.Start).padding(12)
      } else {
        Scroll() { this.source() }
          .width('100%').align(Alignment.Start).scrollable(ScrollDirection.Horizontal).padding(12)
      }
      if (this.split >= 0) {
        Button({ type: ButtonType.Normal }) {
          Row({ space: 6 }) {
            Text(this.expanded ? '收起代码' : '展开全部代码').fontSize(14).fontColor(this.theme.quoteBorderColor)
            SymbolGlyph(this.expanded ? $r('sys.symbol.chevron_up') : $r('sys.symbol.chevron_down'))
              .fontSize(14).fontColor([this.theme.quoteBorderColor])
          }
        }
        .width('100%').height(40).backgroundColor(Color.Transparent)
        .accessibilityText(this.expanded ? '收起代码' : '展开全部代码')
        .onClick(() => { this.onExpand(); })
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .backgroundColor(this.theme.quoteBackground)
    .borderRadius(12)
    .clip(true)
    .bindSheet(this.showSheet && this.closed, this.preview(), {
      height: SheetSize.LARGE, showClose: true, onDisappear: () => { this.showSheet = false; }
    })
  }
}
