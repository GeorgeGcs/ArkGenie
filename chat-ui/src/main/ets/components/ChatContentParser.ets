import { A2uiCardStream, A2uiRendererController, A2uiStream, ComponentCatalog } from '@arkgenie/genui';
import { codeFenceReady, StreamingMarkdownParser } from './StreamingMarkdownParser';

export interface ChatContentPart {
  id: string;
  kind: string;
  text: string;
  surfaceId: string;
  controller?: A2uiRendererController;
  ready: boolean;
}

function part(kind: string, offset: number, text: string): ChatContentPart {
  return { id: kind + '-' + offset, kind, text, surfaceId: '', ready: true };
}

/** 每个围栏拥有独立的 Surface，后续增量只能更新本围栏中的数据。 */
class CardStream {
  private stream: A2uiCardStream;
  private received: string = '';
  private complete: boolean = false;
  private failed: boolean = false;

  constructor(catalog?: ComponentCatalog) {
    this.stream = new A2uiCardStream(catalog);
  }

  canAppend(text: string, closed: boolean): boolean {
    return this.complete ? (closed && text === this.received) : text.startsWith(this.received);
  }

  update(offset: number, text: string, closed: boolean, streaming: boolean): ChatContentPart {
    if (!this.failed && !this.complete) {
      try {
        this.stream.feed(text.slice(this.received.length));
        if (closed) {
          this.stream.end();
          this.complete = true;
        }
      } catch (e) { this.failed = true; }
      this.received = text;
    }
    const ready = this.complete && !this.failed;
    if (ready && this.stream.deleted) { return part('deleted', offset, ''); }
    if (!this.failed && (ready || streaming) && this.stream.controller.surface(this.stream.surfaceId)?.rootIds.length) {
      return { id: 'card-' + offset, kind: 'card', text: '', surfaceId: this.stream.surfaceId,
        controller: this.stream.controller, ready };
    }
    return streaming && !closed ? part('pending', offset, '') : part('code', offset, text);
  }
}

export class ChatContentParser {
  private markdown: StreamingMarkdownParser = new StreamingMarkdownParser();
  private streams: Map<number, CardStream> = new Map();
  private previous: string = '';
  private normalized: string = '';
  private lineStart: number = 0;
  private hasCard: boolean = false;
  private direct: boolean = false;
  private catalog?: ComponentCatalog;

  constructor(catalog?: ComponentCatalog) {
    this.catalog = catalog;
  }

  update(content: string, streaming: boolean, cardOnly: boolean = false): ChatContentPart[] {
    const append = this.direct === cardOnly && content.startsWith(this.previous);
    if (!append) {
      this.streams.clear();
      this.normalized = '';
      this.lineStart = 0;
      this.hasCard = false;
    }
    let from = append ? this.previous.length : 0;
    if (from && this.previous.endsWith('\r') && content[from] === '\n') { from++; }
    this.normalized += content.slice(from).replace(/\r\n?/g, '\n');
    const source = this.normalized;
    this.previous = content;
    this.direct = cardOnly;
    if (cardOnly) {
      const card = this.card(0, source, !streaming, streaming);
      return card.kind === 'deleted' ? [] : [card];
    }
    if (!this.hasCard) {
      const tail = source.slice(this.lineStart);
      this.hasCard = /^ {0,3}(?:\x60{3,}|~{3,})[ \t]*a2ui(?:\s|$)/im.test(tail);
      this.lineStart += tail.lastIndexOf('\n') + 1;
      if (this.lineStart < source.length && !/^ {0,3}(?:\x60|~|$)/.test(source.slice(this.lineStart))) {
        this.lineStart = source.length;
      }
      if (!this.hasCard) { return [part('markdown', 0, source)]; }
    }
    const result: ChatContentPart[] = [];
    let start = 0;
    let count = 0;
    let listIndent = 0;
    for (const block of this.markdown.update(source)) {
      if (listIndent > 0) {
        // A nested marker does not end the outer list or note.
        if (/^[ \t]+$/.test(source.slice(block.offset, block.offset + listIndent))) { continue; }
        listIndent = 0;
      }
      if (block.kind === 'footnote') {
        // Same two-space continuation as StreamingMarkdownParser, independent of label length.
        listIndent = 2;
        continue;
      }
      if (block.kind === 'list') {
        const marker = source.slice(block.offset, block.offset + 1024)
          .match(/^[ \t]*(?:[-*+]|\d+[.)])[ \t]+/);
        listIndent = marker ? marker[0].length : 0;
        continue;
      }
      if (block.kind !== 'code' || block.language.toLowerCase() !== 'a2ui' || block.end === undefined) { continue; }
      const before = source.slice(start, block.offset);
      if (before.trim()) { result.push(part('markdown', start, before)); }
      const closed = codeFenceReady(block, streaming);
      // 围栏结束符还可能只收到一两个字符，不能当作 JSON 尾部提交。
      const text = streaming && !closed ? block.text.replace(/(?:^|\n) {0,3}(?:\x60+|~+)[ \t]*$/, '') : block.text;
      const card = ++count <= 8 ? this.card(block.offset, text, closed, streaming) : part('code', block.offset, text);
      if (card.kind !== 'deleted') { result.push(card); }
      start = block.end;
    }
    if (source.slice(start).trim()) { result.push(part('markdown', start, source.slice(start))); }
    return result;
  }

  private card(offset: number, text: string, closed: boolean, streaming: boolean): ChatContentPart {
    if (text.length > A2uiStream.MAX_LENGTH) { return part('code', offset, text); }
    // 结尾的换行也可能属于下一行围栏，等收到后续非空字符再送入分帧器。
    text = text.trimEnd();
    let current = this.streams.get(offset);
    if (!current || !current.canAppend(text, closed)) {
      current = new CardStream(this.catalog);
      this.streams.set(offset, current);
    }
    return current.update(offset, text, closed, streaming);
  }
}
