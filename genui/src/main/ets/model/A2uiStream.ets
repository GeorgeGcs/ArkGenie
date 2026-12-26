/**
 * JSON framing adapted from AGenUI ProtocolStreamExtractor (Apache-2.0).
 * https://github.com/AGenUI/AGenUI/blob/6633373/core/src/stream/agenui_protocol_stream_extractor.cpp
 * Keep the cursor state across chunks and commit only complete commands.
 */
export class A2uiStream {
  static readonly MAX_LENGTH: number = 262144;
  static readonly MAX_FRAMES: number = 256;
  private pending: string = '';
  private closers: string[] = [];
  private quoted: boolean = false;
  private escaped: boolean = false;
  private length: number = 0;
  private count: number = 0;
  private ended: boolean = false;

  private readonly accept: (frame: string) => void;

  constructor(accept: (frame: string) => void) {
    this.accept = accept;
  }

  feed(chunk: string): void {
    if (this.ended) { throw new Error('A2UI stream is closed'); }
    this.length += chunk.length;
    if (this.length > A2uiStream.MAX_LENGTH) { this.fail('A2UI stream is too large'); }
    let start = 0;
    for (let i = 0; i < chunk.length; i++) {
      const c = chunk[i];
      if (this.escaped) { this.escaped = false; continue; }
      if (this.quoted && c === '\\') { this.escaped = true; continue; }
      if (this.closers.length === 0) {
        if (c === ' ' || c === '\n' || c === '\r' || c === '\t') { start = i + 1; continue; }
        if (c !== '{' && c !== '[') { this.fail('Expected an A2UI object or array'); }
      }
      if (c === '"') { this.quoted = !this.quoted; continue; }
      if (this.quoted) { continue; }
      if (c === '{' || c === '[') {
        if (this.closers.length >= 48) { this.fail('A2UI JSON nesting limit exceeded'); }
        this.closers.push(c === '{' ? '}' : ']');
      } else if (c === '}' || c === ']') {
        if (this.closers.pop() !== c) { this.fail('Mismatched A2UI JSON delimiter'); }
        if (this.closers.length === 0) {
          if (++this.count > A2uiStream.MAX_FRAMES) { this.fail('Too many A2UI frames'); }
          const frame = this.pending + chunk.slice(start, i + 1);
          this.pending = '';
          start = i + 1;
          try { this.accept(frame); }
          catch (e) { this.ended = true; throw e as Error; }
        }
      }
    }
    this.pending += chunk.slice(start);
  }

  end(): void {
    if (this.ended) { return; }
    this.ended = true;
    if (this.closers.length > 0 || this.count === 0) { this.fail('Incomplete A2UI stream'); }
  }

  private fail(reason: string): void {
    this.ended = true;
    this.pending = '';
    throw new Error(reason);
  }
}
