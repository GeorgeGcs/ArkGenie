/**
 * Footnote order follows Incremark's FootnoteManager (MIT). Cache references on
 * immutable blocks only. A new generation or a rewrite gets fresh definitions.
 */
import { MarkdownReferences, referenceKey } from './MarkdownLinks';
import { MarkdownBlock, StreamingMarkdownParser } from './StreamingMarkdownParser';
import { MarkdownInlineParser } from './MarkdownInlineParser';

export class MarkdownDocument {
  private parsers: StreamingMarkdownParser[] = [];
  private mentioned: WeakMap<MarkdownBlock, string[]> = new WeakMap();
  private current: MarkdownReferences = new MarkdownReferences();

  private labels(block: MarkdownBlock): string[] {
    const cached = this.mentioned.get(block);
    if (cached) { return cached; }
    const result: string[] = [];
    if (block.kind !== 'code' && block.text.includes('[^')) {
      const candidates = new MarkdownReferences();
      const pattern = /\[\^([^\[\]\n]{1,999})\]/g;
      let match = pattern.exec(block.text);
      while (match && candidates.notes.size < 256) {
        candidates.notes.set(referenceKey(match[1]), '');
        match = pattern.exec(block.text);
      }
      const spans = MarkdownInlineParser.parse(block.text, candidates);
      for (const span of spans) {
        if (span.note) { result.push(span.note); }
      }
    }
    this.mentioned.set(block, result);
    return result;
  }

  update(parts: string[], streaming: boolean, citations: number = 0): MarkdownReferences {
    const refs = new MarkdownReferences();
    refs.citations = citations;
    const order = new Set<string>();
    if (parts.some((text: string) => text.includes(']:'))) {
      for (let index = 0; index < parts.length; index++) {
        const text = parts[index];
        const parser = this.parsers[index] ?? new StreamingMarkdownParser();
        this.parsers[index] = parser;
        const blocks = parser.update(text);
        for (const block of blocks) {
          if (block.label) {
            if (streaming && index === parts.length - 1 && block === blocks[blocks.length - 1] &&
              !/[\r\n]$/.test(text)) { continue; }
            const map = block.kind === 'footnote' ? refs.notes : refs.links;
            if (!map.has(block.label) && map.size < 256) { map.set(block.label, block.text); }
          } else if (order.size < 256) {
            for (const key of this.labels(block)) { order.add(key); }
          }
        }
      }
    } else { this.parsers = []; }
    this.parsers.length = Math.min(this.parsers.length, parts.length);
    order.forEach((key: string) => { if (refs.notes.has(key)) { refs.order.push(key); } });
    const last = this.current;
    if (last.citations === refs.citations && this.equals(last.links, refs.links) && this.equals(last.notes, refs.notes) &&
      last.order.length === refs.order.length && last.order.every((id: string, i: number) => refs.order[i] === id)) {
      return last;
    }
    this.current = refs;
    return refs;
  }

  private equals(a: Map<string, string>, b: Map<string, string>): boolean {
    if (a.size !== b.size) { return false; }
    for (const key of a.keys()) { if (a.get(key) !== b.get(key)) { return false; } }
    return true;
  }
}
