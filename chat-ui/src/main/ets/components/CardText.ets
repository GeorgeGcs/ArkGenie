import { MarkdownInline, MarkdownInlineParser } from './MarkdownInlineParser';
import { StreamingMarkdownParser } from './StreamingMarkdownParser';

export interface CardTextLine {
  spans: MarkdownInline[];
  level: number;
  indent: number;
  marker: string;
}

/** Basic Text is display-only. Never forward a URL, image source or nested card. */
export class CardText {
  static parse(source: string, button: boolean = false): CardTextLine[] {
    if (source.length > 32768 || /^(?: {0,3})(?:`{3,}|~{3,})/m.test(source)) {
      return [CardText.literal(source)];
    }
    const blocks = new StreamingMarkdownParser().update(source);
    if (blocks.length > 128) { return [CardText.literal(source)]; }
    const lines: CardTextLine[] = [];
    for (const block of blocks) {
      if (!['heading', 'paragraph', 'list'].includes(block.kind)) { return [CardText.literal(source)]; }
      const spans = MarkdownInlineParser.parse(block.text);
      for (const span of spans) {
        span.href = '';
        span.image = undefined;
      }
      const marker = block.kind !== 'list' ? '' : (block.ordered ? block.level + '.' :
        (block.checked === undefined ? '•' : (block.checked ? '☑' : '☐')));
      lines.push({
        spans, marker, level: block.kind === 'heading' && !button ? block.level : 0,
        indent: button ? 0 : block.depth ?? 0
      });
    }
    return lines;
  }

  private static literal(text: string): CardTextLine {
    return { level: 0, indent: 0, marker: '', spans: [{ text, bold: false, italic: false, code: false, href: '' }] };
  }
}
