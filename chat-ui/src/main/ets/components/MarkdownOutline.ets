import { STRIP_HEADING } from './HeadingCharacters';

/** Collision handling adapted from github-slugger (ISC). */
export class HeadingSlugger {
  private counts: Map<string, number> = new Map();

  slug(text: string): string {
    const base = text.toLowerCase().replace(STRIP_HEADING, '').replace(/ /g, '-');
    let result = base;
    while (this.counts.has(result)) {
      const count = (this.counts.get(base) ?? 0) + 1;
      this.counts.set(base, count);
      result = base + '-' + count;
    }
    this.counts.set(result, 0);
    return result;
  }
}

export interface MarkdownAnchor {
  key: string;
  label: string;
  level: number;
  slot: number;
  offset: number;
  group?: string;
}

export class MarkdownOutline {
  private slugger: HeadingSlugger = new HeadingSlugger();
  private positions: Map<string, MarkdownAnchor> = new Map();
  private targets: Map<string, MarkdownAnchor> = new Map();
  headings: MarkdownAnchor[] = [];

  add(slot: number, offset: number, label: string, level: number, note: string = ''): void {
    if (this.targets.size >= 2048) { return; }
    const key = note ? '^' + note : this.slugger.slug(label);
    if (!key || this.targets.has(key)) { return; }
    const anchor: MarkdownAnchor = { key, label, level, slot, offset };
    this.positions.set(slot + '/' + offset, anchor);
    this.targets.set(key, anchor);
    if (!note) { this.headings.push(anchor); }
  }

  at(slot: number, offset: number): MarkdownAnchor | undefined {
    return this.positions.get(slot + '/' + offset);
  }

  get(key: string): MarkdownAnchor | undefined {
    return this.targets.get(key);
  }

  fragment(url: string): string {
    if (!url.startsWith('#') || url.length > 8192) { return ''; }
    try {
      const id = decodeURIComponent(url.slice(1));
      return !id.startsWith('^') && this.targets.has(id) ? id : '';
    } catch (_) { return ''; }
  }

  equals(other: MarkdownOutline): boolean {
    if (this.targets.size !== other.targets.size) { return false; }
    for (const item of this.targets.values()) {
      const target = other.get(item.key);
      if (!target || item.slot !== target.slot || item.offset !== target.offset ||
        item.label !== target.label || item.level !== target.level) { return false; }
    }
    return true;
  }
}

let sequence: number = 0;

@ObservedV2
export class MarkdownNavigation {
  readonly id: string = 'ark-md-' + (++sequence) + '-';
  @Trace current: string = '';
  onNavigate: (target?: MarkdownAnchor) => void;

  constructor(onNavigate: (target?: MarkdownAnchor) => void) {
    this.onNavigate = onNavigate;
  }

  jump(target?: MarkdownAnchor): void {
    if (!target) { return; }
    this.current = target.key;
    this.onNavigate(target);
  }

  back(): void {
    if (!this.current) { return; }
    this.current = '';
    this.onNavigate();
  }

  node(slot: number, offset: number): string {
    return this.id + slot + '-' + offset;
  }
}
