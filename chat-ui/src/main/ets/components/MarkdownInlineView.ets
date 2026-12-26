import { ChatTheme } from '../theme/ChatTheme';
import { MarkdownInline, MarkdownInlineParser } from './MarkdownInlineParser';

@ComponentV2
export struct MarkdownInlineView {
  @Require @Param content: string;
  @Param theme: ChatTheme = ChatTheme.default();
  @Param textSize: Length = 15;
  @Param color: ResourceColor = '#182431';
  @Param bold: boolean = false;
  @Param alignment: TextAlign = TextAlign.Start;
  @Event onLink: (url: string) => void = () => {};

  build() {
    Text() {
      ForEach(MarkdownInlineParser.parse(this.content), (part: MarkdownInline) => {
        Span(part.text)
          .fontWeight(this.bold || part.bold ? FontWeight.Bold : FontWeight.Normal)
          .fontStyle(part.italic ? FontStyle.Italic : FontStyle.Normal)
          .fontFamily(part.code ? 'monospace' : 'sans-serif')
          .fontColor(part.code ? this.theme.codeTextColor : (part.href ? this.theme.quoteBorderColor : this.color))
          .decoration({ type: part.strike ? TextDecorationType.LineThrough :
            (part.href ? TextDecorationType.Underline : TextDecorationType.None) })
          .onClick(() => { if (part.href) { this.onLink(part.href); } })
      }, (part: MarkdownInline, index: number) => `${index}-${part.bold}-${part.italic}-${part.strike}-${part.code}-${part.href}-${part.text}`)
    }
    .fontSize(this.textSize)
    .fontColor(this.color)
    .textAlign(this.alignment)
    .width('100%')
  }
}
