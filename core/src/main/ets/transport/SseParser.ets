/**
 * Adapted from eventsource-parser v3.0.6 (MIT).
 * Copyright (c) 2025 Espen Hovlandsdal <espen@hovlandsdal.com>
 * https://github.com/rexxars/eventsource-parser/tree/v3.0.6
 * License: src/main/resources/rawfile/third_party/eventsource-parser.LICENSE
 */

export interface SseEvent {
  id?: string;
  event?: string;
  data: string;
}

export interface SseParserCallbacks {
  onEvent: (event: SseEvent) => void;
  onRetry?: (milliseconds: number) => void;
  onComment?: (comment: string) => void;
}

interface SseLines {
  complete: string[];
  incomplete: string;
}

/** UTF-8 解码后按事件解析；空行结束事件，EOF 丢弃未完成事件。 */
export class SseParser {
  private incompleteLine: string = '';
  private isFirstChunk: boolean = true;
  private id?: string;
  private data: string = '';
  private eventType: string = '';
  private callbacks: SseParserCallbacks;
  private maxBufferCharacters: number;
  private dispatchOnDataLine: boolean;

  constructor(callbacks: SseParserCallbacks, maxBufferCharacters: number = 1048576,
    dispatchOnDataLine: boolean = false) {
    if (!Number.isSafeInteger(maxBufferCharacters) || maxBufferCharacters < 1) {
      throw new Error('SSE buffer limit must be a positive safe integer');
    }
    this.callbacks = callbacks;
    this.maxBufferCharacters = maxBufferCharacters;
    this.dispatchOnDataLine = dispatchOnDataLine;
  }

  feed(newChunk: string): void {
    if (newChunk.length === 0) { return; }
    const chunk = this.isFirstChunk ? newChunk.replace(/^\uFEFF/, '') : newChunk;
    this.isFirstChunk = false;
    const lines = this.splitLines(this.incompleteLine + chunk);
    this.incompleteLine = lines.incomplete;
    for (const line of lines.complete) {
      if (line.length > this.maxBufferCharacters) { throw new Error('SSE line exceeds buffer limit'); }
      this.parseLine(line);
    }
    if (this.incompleteLine.length > this.maxBufferCharacters) {
      throw new Error('SSE line exceeds buffer limit');
    }
  }

  end(): void {
    // 分片末尾暂存的 CR 在 EOF 处也是有效行结束符。
    if (this.incompleteLine.endsWith('\r')) { this.feed('\n'); }
    if (this.dispatchOnDataLine && this.incompleteLine.length > 0) { this.parseLine(this.incompleteLine); }
    this.reset();
  }

  reset(): void {
    this.incompleteLine = '';
    this.isFirstChunk = true;
    this.id = undefined;
    this.data = '';
    this.eventType = '';
  }

  private parseLine(line: string): void {
    if (line === '') {
      const message: SseEvent = {
        id: this.id,
        event: this.eventType || undefined,
        data: this.data.endsWith('\n') ? this.data.slice(0, -1) : this.data
      };
      const shouldDispatch = this.data.length > 0;
      this.id = undefined;
      this.data = '';
      this.eventType = '';
      if (shouldDispatch) { this.callbacks.onEvent(message); }
      return;
    }
    if (line.startsWith(':')) {
      if (this.callbacks.onComment) {
        this.callbacks.onComment(line.slice(line.startsWith(': ') ? 2 : 1));
      }
      return;
    }
    const separator = line.indexOf(':');
    const field = separator === -1 ? line : line.slice(0, separator);
    const offset = line[separator + 1] === ' ' ? 2 : 1;
    const value = separator === -1 ? '' : line.slice(separator + offset);
    switch (field) {
      case 'event':
        this.eventType = value;
        break;
      case 'data':
        if (this.data.length + value.length + 1 > this.maxBufferCharacters) {
          throw new Error('SSE event exceeds buffer limit');
        }
        this.data = `${this.data}${value}\n`;
        if (this.dispatchOnDataLine) { this.parseLine(''); }
        break;
      case 'id':
        this.id = value.includes('\0') ? undefined : value;
        break;
      case 'retry':
        if (/^\d+$/.test(value)) {
          const delay = parseInt(value, 10);
          if (Number.isSafeInteger(delay) && this.callbacks.onRetry) { this.callbacks.onRetry(delay); }
        }
        break;
    }
  }

  private splitLines(chunk: string): SseLines {
    const lines: string[] = [];
    let incomplete = '';
    let searchIndex = 0;
    while (searchIndex < chunk.length) {
      const crIndex = chunk.indexOf('\r', searchIndex);
      const lfIndex = chunk.indexOf('\n', searchIndex);
      let lineEnd = -1;
      if (crIndex !== -1 && lfIndex !== -1) {
        lineEnd = Math.min(crIndex, lfIndex);
      } else if (crIndex !== -1 && crIndex !== chunk.length - 1) {
        lineEnd = crIndex;
      } else if (lfIndex !== -1) {
        lineEnd = lfIndex;
      }
      if (lineEnd === -1) {
        incomplete = chunk.slice(searchIndex);
        break;
      }
      lines.push(chunk.slice(searchIndex, lineEnd));
      searchIndex = lineEnd + 1;
      if (chunk[searchIndex - 1] === '\r' && chunk[searchIndex] === '\n') { searchIndex++; }
    }
    return { complete: lines, incomplete };
  }
}
