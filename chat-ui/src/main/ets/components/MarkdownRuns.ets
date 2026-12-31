import { MarkdownInline, MarkdownInlineParser } from './MarkdownInlineParser';
import { MarkdownReferences } from './MarkdownLinks';
import { codeFenceReady, MarkdownBlock, StreamingMarkdownParser } from './StreamingMarkdownParser';

@ObservedV2
export class MarkdownRun {
  readonly start: number;
  readonly native: boolean;
  readonly key: string;
  @Trace text: string = '';
  @Trace streaming: boolean = false;

  constructor(start: number, native: boolean) {
    this.start = start;
    this.native = native;
    this.key = (native ? 'n' : 'r') + start;
  }
}

interface Decision {
  labels: string[];
  native: boolean;
  dirty: boolean;
}

interface Boundary {
  offset: number;
  native: boolean;
  complete: boolean;
  image: boolean;
}

/** Partition only at top-level boundaries. Offsets match the normalized parser,
 * but each run keeps the original line endings for copy and export. */
export class MarkdownRuns {
  static readonly LIMIT: number = 16;
  private parser: StreamingMarkdownParser = new StreamingMarkdownParser();
  private previous: MarkdownRun[] = [];
  private references?: MarkdownReferences;
  private policy?: (url: string) => boolean;
  private decisions: WeakMap<MarkdownBlock, Decision> = new WeakMap();
  private indexed: MarkdownBlock[] = [];
  private mentions: Map<string, Set<MarkdownBlock>> = new Map();

  private invalidate(before: Map<string, string>, after: Map<string, string>, prefix: string): void {
    // Only existence changes the engine. Updated destinations and note
    // numbering flow to native blocks through their references parameter.
    for (const label of before.keys()) {
      if (!after.has(label)) { this.drop(prefix + label); }
    }
    for (const label of after.keys()) {
      if (!before.has(label)) { this.drop(prefix + label); }
    }
  }

  private drop(label: string): void {
    this.mentions.get(label)?.forEach((block: MarkdownBlock) => {
      const item = this.decisions.get(block);
      if (item) { item.dirty = true; }
    });
  }

  private sync(blocks: MarkdownBlock[], refs: MarkdownReferences, policy: (url: string) => boolean): void {
    const prev = this.references;
    if (this.policy !== policy) {
      this.decisions = new WeakMap();
      this.mentions.clear();
    } else {
      // Appending can replace the open tail. Never retain obsolete blocks
      // through the reverse index, even on a full rewrite of the message.
      for (let i = this.indexed.length - 1; i >= 0 && this.indexed[i] !== blocks[i]; i--) {
        const block = this.indexed[i];
        const entry = this.decisions.get(block);
        if (!entry) { continue; }
        for (const label of entry.labels) {
          const set = this.mentions.get(label);
          if (set && set.delete(block) && !set.size) { this.mentions.delete(label); }
        }
      }
      if (prev && prev !== refs) {
        this.invalidate(prev.links, refs.links, 'l');
        this.invalidate(prev.notes, refs.notes, 'n');
      }
    }
    this.indexed = blocks;
    this.references = refs;
    this.policy = policy;
  }

  update(source: string, streaming: boolean, refs: MarkdownReferences,
    allowImage: (url: string) => boolean, slot: number = 0): MarkdownRun[] {
    const mixed = (refs.awaitingNotes && source.includes('[^')) || source.includes('$rawfile(') ||
      source.includes('![') || source.includes('](#') ||
      (source.includes('[') && (refs.links.size > 0 || refs.notes.size > 0 || /\]\(\s*<?#/.test(source))) ||
      (refs.navigation && refs.outline.headings.length > 0) || /^ {0,3}~{3}/m.test(source) ||
      source.includes('```');
    if (!mixed) { return this.single(source, streaming, false); }
    const blocks = this.parser.update(source);
    this.sync(blocks, refs, allowImage);
    const text = source.includes('\r') ? source.replace(/\r\n?/g, '\n') : source;
    const ranges: Boundary[] = [];
    let math = '';
    for (let i = 0; i < blocks.length; i++) {
      const block = blocks[i];
      const raw = text.slice(block.offset, blocks[i + 1]?.offset ?? text.length);
      const inside = math !== '';
      if ((inside || block.kind !== 'code') && (inside || raw.includes('$$') || raw.includes('\\['))) {
        for (const line of raw.split('\n')) {
          const value = line.trim();
          if (math) {
            if (value.endsWith(math)) { math = ''; }
          } else if (value.startsWith('$$') && (value.length === 2 || !value.endsWith('$$'))) {
            math = '$$';
          } else if (value.startsWith('\\[') && !value.endsWith('\\]')) { math = '\\]'; }
        }
      }
      const prev = blocks[i - 1];
      const sameGroup = inside || (prev && prev.kind === block.kind &&
        (block.kind === 'list' || block.kind === 'quote'));
      const native = this.needsNative(block, raw, refs, allowImage, slot);
      const complete = block.kind === 'code' && codeFenceReady(block, streaming);
      const image = !native && !inside && block.kind !== 'code' && raw.includes('![');
      const tail = ranges[ranges.length - 1];
      if (sameGroup && tail) {
        tail.native = tail.native || native;
        tail.complete = false;
        tail.image = tail.image || image;
      } else {
        ranges.push({ offset: i === 0 ? 0 : block.offset, native, complete, image });
      }
    }
    // A previously closed fence stays copyable while any number of paragraphs
    // are appended. Only the latest confirmed boundary needs a separate host.
    let confirmed: Boundary | undefined = undefined;
    if (streaming) {
      for (const range of ranges) {
        if (range.complete) { confirmed = range; }
      }
    }
    // lv-markdown-in switches to lazy groups after eight blocks. Keep
    // early images in a stable prefix so that switch cannot restart their
    // downloads. Reserve room for mandatory native and fence boundaries.
    let extraCuts = 0;
    if (source.includes('![')) {
      let required = 1;
      for (let i = 1; i < ranges.length; i++) {
        const prev = ranges[i - 1];
        if (prev.native !== ranges[i].native || (!prev.native && prev === confirmed)) { required++; }
      }
      extraCuts = Math.min(4, MarkdownRuns.LIMIT - required);
    }
    const merged: Boundary[] = [];
    let previous: Boundary | undefined = undefined;
    for (const range of ranges) {
      const last = merged[merged.length - 1];
      if (!last || last.native !== range.native || (!range.native && confirmed && previous === confirmed)) {
        merged.push(range);
      } else if (extraCuts > 0 && previous?.image && !range.native) {
        extraCuts--;
        merged.push(range);
      } else { last.complete = range.complete; }
      previous = range;
      if (merged.length > MarkdownRuns.LIMIT) { return this.single(source, streaming, true); }
    }
    // Start a large article with a small, complete chapter. The next
    // heading must already be a top-level boundary outside math and lists.
    if (merged.length === 1 && !merged[0].native && !streaming && text.length >= 12288 && ranges.length > 16) {
      for (let i = 8; i < ranges.length && ranges[i].offset < 4096; i++) {
        const offset = ranges[i].offset;
        if (offset >= 896 && text.slice(offset - 2, offset) === '\n\n' &&
          /^ {0,3}#{1,3}[ \t]/.test(text.slice(offset, offset + 8))) {
          merged.push(ranges[i]);
          break;
        }
      }
    }
    if (merged.length <= 1) {
      return this.single(source, streaming && !merged[0]?.complete, merged[0]?.native ?? false);
    }
    const result: MarkdownRun[] = [];
    let start = 0;
    let extra = 0;
    let nextCR = source.indexOf('\r\n');
    for (let index = 0; index < merged.length; index++) {
      const range = merged[index];
      const end = merged[index + 1]?.offset ?? text.length;
      while (nextCR >= 0 && nextCR < end + extra) {
        extra++;
        nextCR = source.indexOf('\r\n', nextCR + 2);
      }
      result.push(this.updateRun(index, range.offset, range.native, source.slice(start, end + extra),
        streaming && !range.complete && index + 1 === merged.length));
      start = end + extra;
    }
    return this.keep(result);
  }

  private needsNative(block: MarkdownBlock, raw: string, refs: MarkdownReferences,
    policy: (url: string) => boolean, slot: number): boolean {
    // lv-markdown-in resolves local image schemes before its request proxy
    // and decodes numeric entities in image URLs. Keep those in native text.
    if (raw.includes('$rawfile(') || (raw.includes('![') && /(?:data|file|resource):|&#/i.test(raw))) {
      return true;
    }
    if (block.kind === 'code') { return /^ {0,3}~{3}/.test(raw) || !block.closed; }
    if (block.kind === 'footnote' || block.kind === 'definition') { return true; }
    if (refs.navigation && refs.outline.at(slot, block.offset)) { return true; }
    if (refs.awaitingNotes && block.text.includes('[^')) { return true; }
    const old = this.decisions.get(block);
    if (old && !old.dirty) { return old.native; }
    const labels = old ? old.labels : MarkdownInlineParser.referenceLabels(block.text);
    if (!old) {
      for (const label of labels) {
        let set = this.mentions.get(label);
        if (!set) { set = new Set<MarkdownBlock>(); this.mentions.set(label, set); }
        set.add(block);
      }
    }
    const result = MarkdownInlineParser.needsAltText(block.text, policy) || /\]\(\s*<?#/.test(block.text) ||
      (labels.length > 0 && (refs.links.size > 0 || refs.notes.size > 0) &&
        MarkdownInlineParser.parse(block.text, refs).some((part: MarkdownInline) => !!part.note || !!part.reference));
    this.decisions.set(block, { labels, native: result, dirty: false });
    return result;
  }

  private updateRun(index: number, start: number, native: boolean, text: string, streaming: boolean): MarkdownRun {
    const candidate = this.previous[index];
    const old = candidate && candidate.start === start ? candidate :
      this.previous.find((run: MarkdownRun) => run.start === start);
    const run = old && old.start === start && old.native === native ? old : new MarkdownRun(start, native);
    if (run.text !== text) { run.text = text; }
    if (run.streaming !== streaming) { run.streaming = streaming; }
    return run;
  }

  private single(source: string, streaming: boolean, native: boolean): MarkdownRun[] {
    return this.keep([this.updateRun(0, 0, native, source, streaming)]);
  }

  private keep(next: MarkdownRun[]): MarkdownRun[] {
    if (this.previous.length !== next.length ||
      !next.every((run: MarkdownRun, index: number) => run === this.previous[index])) { this.previous = next; }
    return this.previous;
  }
}
