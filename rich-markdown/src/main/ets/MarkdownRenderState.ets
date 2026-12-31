/**
 * lv-markdown-in filters stale requests inside a single renderer. Each new
 * message or replacement gets a separate instance. Finishing an image or
 * prose run keeps the existing loader. Code and tables need their actions
 * enabled on the controller once the final fragment arrives.
 */
export class MarkdownRenderState {
  private identity: string = '';
  private text: string = '';
  private streaming: boolean = false;
  private receiving: boolean = false;
  private version: number = 0;
  private active: boolean = false;
  failed: boolean = false;

  update(identity: string, text: string, streaming: boolean, receiving: boolean = false): number {
    const changed = streaming !== this.streaming || text !== this.text;
    // A closed fence makes the prefix actionable before the whole message
    // finishes. Keep it mounted as subsequent complete blocks join it.
    const append = text.startsWith(this.text) &&
      (this.streaming || (!streaming && !this.failed && (receiving || this.receiving)));
    const replacement = !this.active || identity !== this.identity;
    if (replacement || (changed && !append)) {
      this.version++;
      if (replacement || streaming || !this.streaming) { this.failed = false; }
    }
    this.active = true;
    this.identity = identity;
    this.streaming = streaming;
    this.receiving = receiving;
    this.text = text;
    return this.version;
  }

  accepts(version: number): boolean { return this.active && !this.failed && this.version === version; }

  fail(version: number): boolean {
    if (!this.active || this.version !== version || this.failed) { return false; }
    this.failed = true;
    return true;
  }

  dispose(): void { this.active = false; }
}

/**
 * Cross-Text selection in lv-markdown-in disables lazy rendering. Bound the
 * active selection to a page of whole blocks, keeping code and tables intact.
 * Offsets are measured in the parser's newline-normalized input.
 */
export function selectionPages(source: string, offsets: number[]): string[] {
  const result: string[] = [];
  let start = 0;
  let blocks = 0;
  for (let i = 0; i < offsets.length; i++) {
    const end = i + 1 === offsets.length ? source.length : offsets[i + 1];
    if (blocks > 0 && (blocks >= 40 || end - start > 6144)) {
      result.push(source.slice(start, offsets[i]));
      start = offsets[i];
      blocks = 0;
    }
    blocks++;
  }
  result.push(source.slice(start));
  return result;
}
