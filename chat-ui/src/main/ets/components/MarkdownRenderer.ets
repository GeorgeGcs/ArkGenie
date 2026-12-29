/** Markdown 块与原生行内样式渲染。 */

import { ChatTheme } from '../theme/ChatTheme';
import { MarkdownInlineView } from './MarkdownInlineView';
import { MarkdownCodeBlock } from './MarkdownCodeBlock';
import { MarkdownTable } from './MarkdownTable';
import { MarkdownBlock, StreamingMarkdownParser } from './StreamingMarkdownParser';
export { MarkdownBlock } from './StreamingMarkdownParser';

@ComponentV2
export struct MarkdownRenderer {
  @Require @Param content: string;
  @Param theme: ChatTheme = ChatTheme.default();
  @Param renderMarkdown: boolean = true;
  @Event onLink: (url: string) => void = () => {};

  private parser: StreamingMarkdownParser = new StreamingMarkdownParser();
  private keys: WeakMap<MarkdownBlock, string> = new WeakMap();
  private sequence: number = 0;

  private blockKey(block: MarkdownBlock): string {
    // 已完成的块沿用对象，流式尾块重新生成。长代码和表格正文不进入 ArkUI 节点标识。
    let key = this.keys.get(block);
    if (key === undefined) {
      key = String(++this.sequence);
      this.keys.set(block, key);
    }
    return key;
  }

  @Builder
  tableView(table: MarkdownTable): void {
    Scroll() {
      Column() {
        ForEach(table.rows, (row: string[], index: number) => {
          Row() {
            ForEach(row, (cell: string, column: number) => {
              MarkdownInlineView({
                content: cell, theme: this.theme, bold: index === 0,
                textSize: 14, color: this.theme.assistantTextColor,
                alignment: table.align[column] === 'right' ? TextAlign.End :
                  (table.align[column] === 'center' ? TextAlign.Center : TextAlign.Start),
                onLink: (url: string) => this.onLink(url)
              })
                .layoutWeight(1)
                .padding({ left: 12, right: 12, top: 10, bottom: 10 })
            }, (_cell: string, column: number) => String(column))
          }
          .width('100%')
          .backgroundColor(index === 0 ? this.theme.codeBlockBackground :
            (index % 2 === 0 ? this.theme.quoteBackground : Color.Transparent))
        }, (_row: string[], index: number) => String(index))
      }.width(table.align.length <= 3 ? '100%' : 128 * table.align.length)
    }
    .scrollable(ScrollDirection.Horizontal)
    .align(Alignment.Start)
    .width('100%')
    .borderRadius(12)
    .clip(true)
  }

  build() {
    Column({ space: 10 }) {
      if (this.renderMarkdown) {
        ForEach(this.parser.update(this.content), (block: MarkdownBlock) => {
          if (block.kind === 'table' && block.table) {
            this.tableView(block.table as MarkdownTable)
          } else if (block.kind === 'code') {
            MarkdownCodeBlock({ content: block.text, language: block.language, theme: this.theme, closed: block.closed === true })
          } else if (block.kind === 'divider') {
            Divider().color(this.theme.hintTextColor).strokeWidth(0.5).margin({ top: 6, bottom: 6 })
          } else if (block.kind === 'heading') {
            MarkdownInlineView({
              content: block.text, theme: this.theme,
              textSize: Math.max(16, 24 - 2 * (block.level - 1)),
              color: this.theme.assistantTextColor,
              bold: true,
              onLink: (url: string) => this.onLink(url)
            })
              .width('100%')
          } else if (block.kind === 'list') {
            Row({ space: 6 }) {
              if (block.checked !== undefined) {
                SymbolGlyph(block.checked ? $r('sys.symbol.checkmark_square_fill') : $r('sys.symbol.square'))
                  .fontSize(18).fontColor([block.checked ? this.theme.quoteBorderColor : this.theme.hintTextColor])
                  .accessibilityText(block.checked ? '已完成' : '未完成')
              } else {
                Text(block.level > 0 ? `${block.level}.` : '•')
                  .fontSize(this.theme.fontSize)
                  .fontColor(this.theme.hintTextColor)
              }
              MarkdownInlineView({
                content: block.text, theme: this.theme,
                textSize: this.theme.fontSize,
                color: this.theme.assistantTextColor,
                onLink: (url: string) => this.onLink(url)
              })
                .layoutWeight(1)
            }
            .width('100%')
          } else if (block.kind === 'quote') {
            MarkdownInlineView({
              content: block.text, theme: this.theme,
              textSize: this.theme.fontSize,
              color: this.theme.assistantTextColor,
              onLink: (url: string) => this.onLink(url)
            })
              .width('100%')
              .padding({ left: 10, right: 8, top: 5, bottom: 5 })
              .border({ width: { left: 3 }, color: this.theme.quoteBorderColor })
              .backgroundColor(this.theme.quoteBackground)
          } else {
            MarkdownInlineView({
              content: block.text, theme: this.theme,
              textSize: this.theme.fontSize,
              color: this.theme.assistantTextColor,
              onLink: (url: string) => this.onLink(url)
            })
              .width('100%')
          }
        }, (block: MarkdownBlock) => this.blockKey(block))
      } else {
        Text(this.content)
          .fontSize(this.theme.fontSize)
          .fontColor(this.theme.assistantTextColor)
          .textAlign(TextAlign.Start)
          .width('100%')
      }
    }
    .width('100%')
  }

}
