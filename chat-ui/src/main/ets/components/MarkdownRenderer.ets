/** Markdown 块与原生行内样式渲染。 */

import { ChatTheme } from '../theme/ChatTheme';
import { MarkdownInlineView } from './MarkdownInlineView';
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
                .width(table.align.length === 3 ? 88 : 128)
                .padding(8)
            }, (_cell: string, column: number) => String(column))
          }
          .backgroundColor(index === 0 ? this.theme.codeBlockBackground : Color.Transparent)
          .border({ width: { bottom: 0.5 }, color: this.theme.hintTextColor })
        }, (_row: string[], index: number) => String(index))
      }
    }
    .scrollable(ScrollDirection.Horizontal)
    .align(Alignment.Start)
    .width('100%')
  }

  build() {
    Column({ space: 5 }) {
      if (this.renderMarkdown) {
        ForEach(this.parser.update(this.content), (block: MarkdownBlock) => {
          if (block.kind === 'table' && block.table) {
            this.tableView(block.table as MarkdownTable)
          } else if (block.kind === 'code') {
            Text(block.text)
              .fontSize(this.theme.fontSize)
              .fontColor(this.theme.codeTextColor)
              .fontFamily('monospace')
              .textAlign(TextAlign.Start)
              .width('100%')
              .padding({ left: 10, right: 10, top: 8, bottom: 8 })
              .backgroundColor(this.theme.codeBlockBackground)
              .borderRadius(6)
          } else if (block.kind === 'heading') {
            MarkdownInlineView({
              content: block.text, theme: this.theme,
              textSize: 18,
              color: this.theme.assistantTextColor,
              bold: true,
              onLink: (url: string) => this.onLink(url)
            })
              .width('100%')
          } else if (block.kind === 'list') {
            Row({ space: 6 }) {
              Text(block.checked !== undefined ? (block.checked ? '☑' : '☐') :
                (block.level > 0 ? `${block.level}.` : '•'))
                .fontSize(this.theme.fontSize)
                .fontColor(this.theme.hintTextColor)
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
