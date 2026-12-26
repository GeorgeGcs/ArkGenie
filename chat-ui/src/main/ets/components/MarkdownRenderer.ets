/** Markdown 块与原生行内样式渲染。 */

import { ChatTheme } from '../theme/ChatTheme';
import { MarkdownInlineView } from './MarkdownInlineView';

import { MarkdownBlock, StreamingMarkdownParser } from './StreamingMarkdownParser';
export { MarkdownBlock } from './StreamingMarkdownParser';

@ComponentV2
export struct MarkdownRenderer {
  @Require @Param content: string;
  @Param theme: ChatTheme = ChatTheme.default();
  @Param renderMarkdown: boolean = true;
  @Event onLink: (url: string) => void = () => {};

  private parser: StreamingMarkdownParser = new StreamingMarkdownParser();

  build() {
    Column({ space: 5 }) {
      if (this.renderMarkdown) {
        Repeat<MarkdownBlock>(this.parser.update(this.content)).each((entry: RepeatItem<MarkdownBlock>) => {
          if (entry.item.kind === 'code') {
            Text(entry.item.text)
              .fontSize(this.theme.fontSize)
              .fontColor(this.theme.codeTextColor)
              .fontFamily('monospace')
              .textAlign(TextAlign.Start)
              .width('100%')
              .padding({ left: 10, right: 10, top: 8, bottom: 8 })
              .backgroundColor(this.theme.codeBlockBackground)
              .borderRadius(6)
          } else if (entry.item.kind === 'heading') {
            MarkdownInlineView({
              content: entry.item.text, theme: this.theme,
              textSize: 18,
              color: this.theme.assistantTextColor,
              bold: true,
              onLink: (url: string) => this.onLink(url)
            })
              .width('100%')
          } else if (entry.item.kind === 'list') {
            Row({ space: 6 }) {
              Text(entry.item.level > 0 ? `${entry.item.level}.` : '•')
                .fontSize(this.theme.fontSize)
                .fontColor(this.theme.hintTextColor)
              MarkdownInlineView({
                content: entry.item.text, theme: this.theme,
                textSize: this.theme.fontSize,
                color: this.theme.assistantTextColor,
                onLink: (url: string) => this.onLink(url)
              })
                .layoutWeight(1)
            }
            .width('100%')
          } else if (entry.item.kind === 'quote') {
            MarkdownInlineView({
              content: entry.item.text, theme: this.theme,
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
              content: entry.item.text, theme: this.theme,
              textSize: this.theme.fontSize,
              color: this.theme.assistantTextColor,
              onLink: (url: string) => this.onLink(url)
            })
              .width('100%')
          }
        }).key((block: MarkdownBlock) => block.id)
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
