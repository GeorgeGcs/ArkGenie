import { pasteboard } from '@kit.BasicServicesKit';
import { ChatTheme } from '../theme/ChatTheme';

@ComponentV2
export struct MarkdownCodeBlock {
  @Require @Param content: string;
  @Require @Param language: string;
  @Require @Param theme: ChatTheme;
  @Param closed: boolean = true;
  @Local private expanded: boolean = false;
  @Local private copyLabel: string = '复制';
  private timer: number = -1;

  @Computed
  get split(): number {
    if (!this.closed) { return -1; }
    let index = -1;
    for (let line = 0; line < 14; line++) {
      index = this.content.indexOf('\n', index + 1);
      if (index < 0) { return -1; }
    }
    return index;
  }

  aboutToDisappear(): void {
    clearTimeout(this.timer);
  }

  private async copy(): Promise<void> {
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.content);
      await pasteboard.getSystemPasteboard().setData(data);
      this.copyLabel = '已复制';
    } catch (error) {
      this.copyLabel = '复制失败';
    }
    clearTimeout(this.timer);
    this.timer = setTimeout(() => { this.copyLabel = '复制'; }, 1800);
  }

  build() {
    Column() {
      Row() {
        Text(this.language || '代码')
          .fontSize(13).fontColor(this.theme.controlColor).fontWeight(FontWeight.Medium)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
        if (this.content && this.closed) {
          Button({ type: ButtonType.Normal }) {
            Row({ space: 4 }) {
              SymbolGlyph($r('sys.symbol.doc_text_on_doc_text')).fontSize(15).fontColor([this.theme.controlColor])
              Text(this.copyLabel).fontSize(13).fontColor(this.theme.controlColor)
            }
          }
          .padding({ top: 10, bottom: 10, left: 8 }).backgroundColor(Color.Transparent)
          .accessibilityText(this.copyLabel + '代码')
          .onClick(() => { this.copy(); })
        }
      }
      .width('100%').constraintSize({ minHeight: 40 })
      .padding({ left: 12, right: 12 }).backgroundColor(this.theme.codeBlockBackground)
      Scroll() {
        Text(this.split < 0 || this.expanded ? this.content : this.content.slice(0, this.split))
          .fontSize(14).lineHeight(22).fontColor(this.theme.codeTextColor)
          .fontFamily('monospace').copyOption(CopyOptions.InApp)
      }
      .width('100%').align(Alignment.Start).scrollable(ScrollDirection.Horizontal)
      .padding(12)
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
        .onClick(() => { this.expanded = !this.expanded; })
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .backgroundColor(this.theme.quoteBackground)
    .borderRadius(12)
    .clip(true)
  }
}
