import { ChatTheme } from '../theme/ChatTheme';
import { MarkdownActions, MarkdownCopyHandler } from './MarkdownActions';
import { MarkdownExport } from './MarkdownExport';
import { MarkdownInlineParser } from './MarkdownInlineParser';
import { MarkdownInlineView } from './MarkdownInlineView';
import { MarkdownReferences } from './MarkdownLinks';
import { MarkdownTable, MarkdownTableWidths } from './MarkdownTable';

@ComponentV2
export struct MarkdownTableView {
  @Require @Param table: MarkdownTable;
  @Require @Param source: string;
  @Require @Param theme: ChatTheme;
  @Param streaming: boolean = false;
  @Param expanded: boolean = false;
  @Param scrollX: number = 0;
  @Event onScrollX: (offset: number) => void = () => {};
  private scroller: Scroller = new Scroller();
  @Param references: MarkdownReferences = new MarkdownReferences();
  @Param allowImage: (url: string) => boolean = () => false;
  @Event onLink: (url: string) => void = () => {};
  @Event onCitation: (index: number) => void = () => {};
  @Event onCopied: MarkdownCopyHandler = () => {};
  @Local private available: number = 320;
  @Local private showSheet: boolean = false;
  private metrics: MarkdownTableWidths = new MarkdownTableWidths();
  private keys: WeakMap<string[], string> = new WeakMap();
  private sequence: number = 0;

  @Computed
  get widths(): number[] {
    return this.metrics.measure(this.table, this.expanded ? this.available / 1.25 : this.available, this.streaming);
  }

  private rowKey(row: string[]): string {
    let key = this.keys.get(row);
    if (key === undefined) { key = String(++this.sequence); this.keys.set(row, key); }
    return key;
  }

  private alignCell(column: number): TextAlign {
    if (this.table.align[column] === 'right') { return TextAlign.End; }
    return this.table.align[column] === 'center' ? TextAlign.Center : TextAlign.Start;
  }

  @Builder
  preview(): void {
    Column({ space: 12 }) {
      Text('表格预览').fontSize(21).fontWeight(FontWeight.Bold)
        .fontColor(this.theme.assistantTextColor).width('100%')
      Scroll() {
        MarkdownTableView({
          table: this.table, source: this.source, theme: this.theme, expanded: true,
          references: this.references, allowImage: this.allowImage, onCitation: this.onCitation,
          onLink: this.onLink, onCopied: this.onCopied
        })
      }.width('100%').layoutWeight(1).align(Alignment.TopStart)
    }.width('100%').height('100%').padding(20).backgroundColor(this.theme.assistantBubbleColor)
  }

  @Builder
  actions(): void {
    Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.End, alignItems: ItemAlign.Center }) {
      if (!this.expanded && (this.table.align.length > 3 || this.table.rows.length > 6 ||
        this.widths.reduce((a: number, b: number) => a + b, 0) > this.available + 1)) {
        Button('放大查看', { type: ButtonType.Capsule }).fontSize(13)
          .height(34).padding({ left: 8, right: 8 }).fontColor(this.theme.quoteBorderColor).backgroundColor(this.theme.quoteBackground)
          .onClick(() => { this.showSheet = true; })
      }
      Button('复制到表格', { type: ButtonType.Capsule }).fontSize(13)
        .height(34).padding({ left: 8, right: 8 }).fontColor(this.theme.controlColor).backgroundColor(Color.Transparent)
        .onClick(() => {
          MarkdownActions.copy(this.getUIContext(), 'tsv', MarkdownExport.tsv(this.table, this.references), this.onCopied);
        })
      Button('复制表格', { type: ButtonType.Capsule }).fontSize(13)
        .height(34).padding({ left: 8, right: 8 }).fontColor(this.theme.controlColor).backgroundColor(Color.Transparent)
        .onClick(() => { MarkdownActions.copy(this.getUIContext(), 'table', this.source, this.onCopied); })
    }.width('100%')
  }

  build() {
    Column({ space: 4 }) {
      Scroll(this.scroller) {
        Column() {
          ForEach(this.table.rows, (row: string[], index: number) => {
            Row() {
              ForEach(row, (cell: string, col: number) => {
                if (MarkdownInlineParser.plain(cell)) {
                  Text(cell)
                    .fontColor(this.theme.assistantTextColor).fontSize(this.expanded ? 18 : 14)
                    .fontWeight(index === 0 ? FontWeight.Bold : FontWeight.Normal)
                    .textAlign(this.alignCell(col))
                    .width(this.widths[col] * (this.expanded ? 1.25 : 1))
                    .padding(10)
                } else {
                  MarkdownInlineView({
                    content: cell, theme: this.theme, bold: index === 0, textSize: this.expanded ? 18 : 14,
                    color: this.theme.assistantTextColor, alignment: this.alignCell(col),
                    references: this.references, allowImage: this.allowImage, onCitation: this.onCitation,
                    onLink: this.onLink, selectable: !this.streaming
                  }).width(this.widths[col] * (this.expanded ? 1.25 : 1)).padding(10)
                }
              }, (_cell: string, col: number) => String(col))
            }
            .backgroundColor(index === 0 ? this.theme.codeBlockBackground :
              (index % 2 === 0 ? this.theme.quoteBackground : Color.Transparent))
          }, (row: string[]) => this.rowKey(row))
        }.alignItems(HorizontalAlign.Start)
      }
      .scrollable(ScrollDirection.Horizontal)
      .initialOffset({ xOffset: this.scrollX })
      .onScrollStop(() => { this.onScrollX(this.scroller.currentOffset().xOffset); })
      .align(Alignment.Start)
      .width('100%')
      .borderRadius(12).clip(true)
      .onAreaChange((_old: Area, area: Area) => {
        const width = Number(area.width);
        if (width > 0 && Math.abs(width - this.available) >= 1) { this.available = width; }
      })
      if (!this.streaming) {
        this.actions()
      }
    }
    .width('100%')
    .bindSheet(this.showSheet, this.preview(), {
      height: this.table.rows.length <= 6 ? SheetSize.MEDIUM : SheetSize.LARGE,
      detents: [SheetSize.MEDIUM, SheetSize.LARGE], width: '100%', showClose: true,
      onDisappear: () => { this.showSheet = false; }
    })
  }
}
