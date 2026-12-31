import { A2uiTextStyle } from '@arkgenie/genui';
import { CardText, CardTextLine } from './CardText';
import { MarkdownInline } from './MarkdownInlineParser';

@ComponentV2
struct CardTextView {
  @Require @Param style: A2uiTextStyle;

  @Computed
  get lines(): CardTextLine[] {
    return CardText.parse(this.style.text, this.style.button);
  }

  build() {
    Column({ space: this.style.button ? 0 : 6 }) {
      ForEach(this.lines, (line: CardTextLine) => {
        Text() {
          if (line.marker) { Span(line.marker + '  ') }
          ForEach(line.spans, (part: MarkdownInline) => {
            Span(part.text)
              .fontWeight(this.style.bold || line.level > 0 || part.bold ? FontWeight.Bold :
                (this.style.button ? FontWeight.Medium : FontWeight.Normal))
              .fontStyle(part.italic ? FontStyle.Italic : FontStyle.Normal)
              .fontFamily(part.code ? 'monospace' : 'sans-serif')
              .decoration({ type: part.strike ? TextDecorationType.LineThrough : TextDecorationType.None })
          })
        }
        .fontColor(this.style.color)
        .fontSize(line.level > 0 ? Math.max(this.style.size, 26 - 2 * line.level) : this.style.size)
        .textAlign(this.style.align === 'center' ? TextAlign.Center :
          (this.style.align === 'end' ? TextAlign.End : TextAlign.Start))
        .padding({ left: line.indent * 12 }).width('100%')
        .maxLines(this.style.button ? 2 : 32768).textOverflow({ overflow: TextOverflow.Ellipsis })
      })
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}

@Builder
function buildCardText(style: A2uiTextStyle): void {
  CardTextView({ style })
}

export const cardTextBuilder: WrappedBuilder<[A2uiTextStyle]> = wrapBuilder(buildCardText);
