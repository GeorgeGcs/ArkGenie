import { ChatTheme } from '../theme/ChatTheme';
import { MarkdownInlineView } from './MarkdownInlineView';
import { MarkdownCodeBlock } from './MarkdownCodeBlock';
import { MarkdownCopyHandler } from './MarkdownActions';
import { MarkdownDocument } from './MarkdownDocument';
import { MarkdownAnchor } from './MarkdownOutline';
import { MarkdownReferences } from './MarkdownLinks';
import { MarkdownTable } from './MarkdownTable';
import { MarkdownTableView } from './MarkdownTableView';
import { codeFenceReady, MarkdownBlock, StreamingMarkdownParser } from './StreamingMarkdownParser';
export { MarkdownBlock } from './StreamingMarkdownParser';

@ObservedV2
class BlockItem {
  @Trace block: MarkdownBlock;
  @Trace wrap: boolean = true;
  @Trace expanded: boolean = false;
  key: string;
  horizontalOffset: number = 0;

  constructor(block: MarkdownBlock, key: string) {
    this.block = block;
    this.key = key;
  }
}

@ObservedV2
class BlockGroup {
  id: string;
  node: string = '';
  @Trace items: BlockItem[] = [];
  @Trace placeholder: number = 48;
  first: boolean;
  private blocks: MarkdownBlock[] = [];
  private sequence: number = 0;

  constructor(id: string, first: boolean) { this.id = id; this.first = first; }

  update(blocks: MarkdownBlock[]): void {
    if (this.blocks.length === blocks.length &&
      blocks.every((block: MarkdownBlock, i: number) => block === this.blocks[i])) { return; }
    this.blocks = blocks;
    if (this.first || this.items.length > 0) {
      this.mount();
    } else {
      this.placeholder = Math.max(48, blocks.reduce((height: number, block: MarkdownBlock) => {
        if (block.table) { return height + 48 + 40 * block.table.rows.length; }
        if (block.kind === 'code') { return height + 74 + Math.min(14, block.text.split('\n', 15).length) * 22; }
        if (block.kind === 'divider') { return height + 22; }
        return height + 12 + Math.min(480, 24 * Math.max(1, Math.ceil(block.text.length / 22)));
      }, 0));
    }
  }

  mount(): void {
    // Most groups start offscreen. Allocate observable items only at first use.
    const current = this.items;
    let changed = current.length !== this.blocks.length;
    const items = this.blocks.map((block: MarkdownBlock, index: number): BlockItem => {
      const previous = current[index];
      if (previous && previous.block.id === block.id && previous.block.kind === block.kind) {
        if (previous.block !== block) { previous.block = block; }
        return previous;
      }
      changed = true;
      return new BlockItem(block, String(++this.sequence));
    });
    if (changed) { this.items = items; }
  }
}

// ArkMark LazyBlockGroup (Apache-2.0). Retain measured height and expansion state
// when a long message scrolls out of view. Restore the horizontal offset when a table remounts.
@ComponentV2
struct MarkdownGroup {
  @Require @Param group: BlockGroup;
  @Require @Param theme: ChatTheme;
  @Param slot: number = 0;
  @Param start: number = 0;
  @Require @Param references: MarkdownReferences;
  @Param streaming: boolean = false;
  @Param allowImage: (url: string) => boolean = () => false;
  @Event onLink: (url: string) => void = () => {};
  @Event onCitation: (index: number) => void = () => {};
  @Event onCopied: MarkdownCopyHandler = () => {};
  @Local private active: boolean = false;
  private measured: number = 0;
  private timer: number = -1;

  aboutToAppear(): void {
    this.active = this.group.first;
  }

  aboutToDisappear(): void { clearTimeout(this.timer); }

  private handleVisibility(visible: boolean): void {
    clearTimeout(this.timer);
    if (this.group.first) { return; }
    if (visible) {
      if (!this.group.items.length) { this.group.mount(); }
      this.active = true;
      return;
    }
    if (this.active) {
      this.timer = setTimeout(() => {
        if (this.measured > 0) { this.group.placeholder = this.measured; }
        this.active = false;
      }, 320);
    }
  }

  private note(block: MarkdownBlock): string {
    const index = this.references.order.indexOf(block.label ?? '');
    return '[' + (index < 0 ? block.label : String(index + 1)) + ']  ' + block.text;
  }

  @Builder
  inline(item: BlockItem): void {
    MarkdownInlineView({
      content: item.block.kind === 'footnote' ? this.note(item.block) : item.block.text, theme: this.theme,
      textSize: item.block.kind === 'heading' ? Math.max(16, 24 - 2 * (item.block.level - 1)) :
        (item.block.kind === 'footnote' ? 14 : this.theme.fontSize),
      color: item.block.kind === 'footnote' ? this.theme.controlColor : this.theme.assistantTextColor,
      bold: item.block.kind === 'heading', references: this.references, onLink: this.onLink,
      onCitation: this.onCitation, allowImage: this.allowImage, selectable: !this.streaming
    })
  }

  @Builder
  destination(item: BlockItem, anchor: MarkdownAnchor): void {
    Row({ space: 8 }) {
      Column() { this.inline(item) }.layoutWeight(1)
      if (this.references.navigation?.current === anchor.key) {
        Button('返回原处').fontSize(13).height(34).padding({ left: 10, right: 10 })
          .fontColor(this.theme.quoteBorderColor).backgroundColor(this.theme.quoteBackground)
          .onClick(() => { this.references.navigation?.back(); })
      }
    }.width('100%').alignItems(VerticalAlign.Top)
    .id(this.references.navigation?.node(this.slot, this.start + item.block.offset) ?? '')
  }

  @Builder
  renderBlock(item: BlockItem): void {
    if (item.block.kind === 'table' && item.block.table) {
      MarkdownTableView({
        table: item.block.table as MarkdownTable, source: item.block.text, theme: this.theme,
        references: this.references, onLink: this.onLink, streaming: this.streaming,
        onCitation: this.onCitation, allowImage: this.allowImage, onCopied: this.onCopied,
        scrollX: item.horizontalOffset, onScrollX: (x: number) => { item.horizontalOffset = x; }
      })
    } else if (item.block.kind === 'code') {
      MarkdownCodeBlock({
        content: item.block.text, language: item.block.language, theme: this.theme,
        closed: codeFenceReady(item.block, this.streaming), expanded: item.expanded,
        wrap: item.wrap, onWrap: () => { item.wrap = !item.wrap; },
        onExpand: () => { item.expanded = !item.expanded; }, onCopied: this.onCopied
      })
    } else if (item.block.kind === 'divider') {
      Divider().color(this.theme.hintTextColor).strokeWidth(0.5).margin({ top: 6, bottom: 6 })
    } else if (item.block.kind === 'list') {
      Row({ space: 7 }) {
        if (item.block.checked !== undefined) {
          SymbolGlyph(item.block.checked ? $r('sys.symbol.checkmark_square_fill') : $r('sys.symbol.square'))
            .fontSize(18).fontColor([item.block.checked ? this.theme.quoteBorderColor : this.theme.hintTextColor])
            .accessibilityText(item.block.checked ? '已完成' : '未完成')
        } else {
          Text(item.block.ordered ? String(item.block.level) + '.' : '•')
            .fontSize(this.theme.fontSize).fontColor(this.theme.hintTextColor)
        }
        Column() { this.inline(item) }.layoutWeight(1)
      }.width('100%').alignItems(VerticalAlign.Top).padding({ left: 16 * (item.block.depth ?? 0) })
    } else if (item.block.kind === 'quote') {
      Column() {
        Column() { this.inline(item) }
          .width('100%')
          .padding({ left: 12, right: 8, top: 7, bottom: 7 })
          .border({ width: { left: 3 }, color: this.theme.quoteBorderColor })
          .backgroundColor(this.theme.quoteBackground)
      }.width('100%').padding({ left: Math.max(0, (item.block.depth ?? 1) - 1) * 16 })
    } else if (this.references.navigation && this.references.outline.at(this.slot, this.start + item.block.offset)) {
      this.destination(item, this.references.outline.at(this.slot, this.start + item.block.offset) as MarkdownAnchor)
    } else {
      this.inline(item)
    }
  }

  build() {
    Column({ space: 10 }) {
      if (this.active) {
        ForEach(this.group.items, (item: BlockItem) => {
          this.renderBlock(item)
        }, (item: BlockItem) => item.key)
      } else {
        Blank().height(this.group.placeholder)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .id(this.group.node)
    .onAreaChange((_old: Area, area: Area) => {
      if (this.active && Number(area.height) > 0) { this.measured = Number(area.height); }
    })
    .onVisibleAreaChange([0, 0.01], (_visible: boolean, ratio: number) => { this.handleVisibility(ratio > 0); })
  }
}

@ComponentV2
export struct MarkdownRenderer {
  @Require @Param content: string;
  @Param theme: ChatTheme = ChatTheme.default();
  @Param slot: number = 0;
  @Param start: number = 0;
  @Param renderMarkdown: boolean = true;
  @Param streaming: boolean = false;
  @Param references: MarkdownReferences | undefined = undefined;
  @Param allowImage: (url: string) => boolean = () => false;
  @Event onLink: (url: string) => void = () => {};
  @Event onCitation: (index: number) => void = () => {};
  @Event onCopied: MarkdownCopyHandler = () => {};
  @Local private groups: BlockGroup[] = [];
  @Local private resolved: MarkdownReferences = new MarkdownReferences();
  private document: MarkdownDocument = new MarkdownDocument();
  private parser: StreamingMarkdownParser = new StreamingMarkdownParser();
  private previous: string = '';
  private revision: number = 0;
  private pending: number = -1;

  aboutToAppear(): void { this.update(); }

  aboutToDisappear(): void { clearTimeout(this.pending); }

  @Monitor('content', 'references', 'streaming', 'renderMarkdown', 'start', 'slot')
  update(): void {
    clearTimeout(this.pending);
    if (!this.renderMarkdown) { return; }
    this.resolved = this.references ?? this.document.update([this.content], this.streaming);
    const replace = !this.previous || !this.content.startsWith(this.previous);
    if (!this.streaming && replace) { this.revision++; }
    // First paint contains only complete blocks. Continue from the same parser
    // after layout, so a long offscreen tail cannot block the opening lines.
    if (!this.streaming && replace && this.content.length > 4096 && !this.resolved.outline.headings.length) {
      const first = this.visibleBlocks(this.content.slice(0, 1536));
      if (first.length >= 10) {
        this.arrange(first.slice(0, 8));
        this.pending = setTimeout(() => this.arrange(this.visibleBlocks(this.content)), 64);
        return;
      }
    }
    this.arrange(this.visibleBlocks(this.content));
  }

  private visibleBlocks(text: string): MarkdownBlock[] {
    const blocks = this.parser.update(text);
    if (!this.resolved.links.size) { return blocks; }
    return blocks.filter((block: MarkdownBlock) =>
      block.kind !== 'definition' || !this.resolved.links.has(block.label ?? ''));
  }

  private arrange(blocks: MarkdownBlock[]): void {
    this.previous = this.content;
    const groups: BlockGroup[] = [];
    for (let i = 0; i < blocks.length;) {
      const size = i === 0 ? 4 : (i < 64 ? 12 : 18);
      const id = String(this.revision) + '-' + String(i);
      const old = this.groups[groups.length];
      const group = old?.id === id ? old : new BlockGroup(id, i === 0);
      const batch = blocks.slice(i, i + size);
      if (this.resolved.navigation) {
        group.node = this.resolved.navigation.node(this.slot, this.start + batch[0].offset) + '-group';
        for (const block of batch) {
          const target = this.resolved.outline.at(this.slot, this.start + block.offset);
          if (target) { target.group = group.node; }
        }
      }
      group.update(batch);
      groups.push(group);
      i += size;
    }
    if (groups.length !== this.groups.length || groups[0] !== this.groups[0]) { this.groups = groups; }
  }

  build() {
    Column({ space: 10 }) {
      if (this.renderMarkdown) {
        ForEach(this.groups, (group: BlockGroup) => {
          MarkdownGroup({
            group, slot: this.slot, start: this.start, theme: this.theme, references: this.resolved, streaming: this.streaming,
            onLink: this.onLink, onCopied: this.onCopied, allowImage: this.allowImage, onCitation: this.onCitation
          })
        }, (group: BlockGroup) => group.id)
      } else {
        Text(this.content).fontSize(this.theme.fontSize).fontColor(this.theme.assistantTextColor)
          .textAlign(TextAlign.Start).width('100%').copyOption(CopyOptions.LocalDevice)
      }
    }.width('100%')
  }
}
