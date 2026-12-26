import { ChatController } from '@arkgenie/core';
import { ChatTheme, ChatView, MarkdownRenderContext, nativeMarkdown } from '@arkgenie/chat-ui';
import { RichMarkdown } from '@arkgenie/rich-markdown';
import { DemoRuntime } from '../config/DemoRuntime';
import { DemoReplies } from '../config/DemoReplies';

@Builder
function richMarkdown(context: MarkdownRenderContext): void {
  RichMarkdown({ content: context.preview, theme: context.theme, onLink: context.onLink })
}

const rich: WrappedBuilder<[MarkdownRenderContext]> = wrapBuilder(richMarkdown);

@Entry
@ComponentV2
struct Index {
  private controller: ChatController = DemoRuntime.getController();
  private theme: ChatTheme = ChatTheme.default();
  @Local private enhanced: boolean = true;
  private prompts: string[] = ['徒步安排', '活动报名', '比路线', '查车次', '徒步清单'];

  aboutToAppear(): void {
    this.theme.bubbleMaxWidthPercent = '90%';
  }

  build() {
    Column() {
      Row() {
        Text('ArkGenie').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#182431')
        Blank()
        Text(this.enhanced ? '增强 Markdown' : '原生 Markdown')
          .fontColor('#36557C').fontSize(13).padding(8)
          .onClick(() => { this.enhanced = !this.enhanced; })
        Button('新对话').fontSize(13).height(32).backgroundColor('#225ABE')
          .onClick(() => { this.controller.newSession(); })
      }
      .padding({ left: 16, right: 16 })
      .width('100%')
      .height(52)

      Row({ space: 6 }) {
        ForEach(this.prompts, (prompt: string) => {
          Text(prompt).fontSize(13).fontColor('#225ABE').textAlign(TextAlign.Center)
            .layoutWeight(1)
            .padding({ top: 9, bottom: 9 })
            .backgroundColor('#EDF4FF').borderRadius(16)
            .onClick(() => { this.controller.send(prompt); })
        })
      }
      .enabled(!this.controller.isGenerating)
      .width('100%')
      .padding({ left: 12, right: 12, bottom: 10 })

      Divider().strokeWidth(0.5).color('#E4E7ED')

      ChatView({
        controller: this.controller,
        theme: this.theme,
        enableCards: true,
        suggestedPrompts: ['双卡片 · 清单和车次', '长代码 · 估算徒步时间', '集合时间 · 选择日期与时间'],
        onCardAction: DemoReplies.handle,
        markdownBuilder: this.enhanced ? rich : nativeMarkdown,
        showFeedback: false,
        showMessageActions: false
      })
        .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFFFFF')
  }
}
