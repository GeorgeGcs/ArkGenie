import { MarkdownViewport } from './MarkdownViewport';
/** 引用和工具调用数据由宿主按消息 ID 提供。 */

import { ChatCardCache } from './ChatCardCache';
import { ComponentCatalog, A2uiMediaPolicy, A2uiPlayback } from '@arkgenie/genui';
import { CardActionHandler, MarkdownRenderContext, nativeMarkdown, AssistantContent } from './AssistantContent';
import { Attachment, ChatMessage, MessageStatus } from '@arkgenie/core';
import { ChatTheme } from '../theme/ChatTheme';

export interface MessageReference {
  title: string;
  uri?: string;
  excerpt?: string;
}

export interface ToolCallItem {
  name: string;
  status?: string;
  detail?: string;
}

@ComponentV2
export struct MessageBubble {
  @Require @Param message: ChatMessage;
  @Param enableCards: boolean = false;
  @Param cardCatalog: ComponentCatalog | undefined = undefined;
  @Param allowMedia: A2uiMediaPolicy = () => false;
  @Param playback: A2uiPlayback = new A2uiPlayback();
  @Param allowMarkdownImage: (url: string) => boolean = () => false;
  @Param allowCardImage: (url: string) => boolean = () => false;
  @Param viewport: MarkdownViewport | undefined = undefined;
  @Param markdownBuilder: WrappedBuilder<[MarkdownRenderContext]> = nativeMarkdown;
  @Event onMarkdownCopy: (messageId: string, kind: string, text: string) => void = () => {};
  @Event onCardAction: CardActionHandler = () => {};
  @Param cardCache: ChatCardCache = new ChatCardCache();
  @Param theme: ChatTheme = ChatTheme.default();
  @Param references: MessageReference[] = [];
  @Param toolCalls: ToolCallItem[] = [];
  @Param thinking: string = '';
  @Param showMessageActions: boolean = true;
  @Param showFeedback: boolean = true;
  @Param feedback: string = '';
  @Event onRetry: (messageId: string) => void = () => {
  };
  @Event onQuote: (messageId: string, reference: MessageReference) => void = () => {
  };
  @Param onFeedback: ((messageId: string, value: string) => void) | undefined = undefined;
  @Event onToolAction: (messageId: string, tool: ToolCallItem) => void = () => {
  };
  @Event onLink: (messageId: string, url: string) => void = () => {};
  @Param onCopy: ((messageId: string, content: string) => void) | undefined = undefined;
  @Param onForward: ((messageId: string) => void) | undefined = undefined;
  @Param onDelete: ((messageId: string) => void) | undefined = undefined;
  @Local private showThinking: boolean = false;

  @Computed
  get wideReply(): boolean {
    return !this.message.isUser && this.theme.fullWidthReplies;
  }

  build() {
    Row() {
      if (this.message.isUser) {
        Blank()
      }
      Column({ space: 4 }) {
        if (this.message.isUser) {
          Text(this.displayText())
            .fontSize(this.theme.fontSize)
            .fontColor(this.theme.userTextColor)
            .textAlign(TextAlign.Start)
        } else {
          AssistantContent({
            viewport: this.viewport,
            message: this.message,
            theme: this.theme,
            enableCards: this.enableCards,
            cardCatalog: this.cardCatalog,
            cardCache: this.cardCache,
            allowMarkdownImage: this.allowMarkdownImage,
            allowCardImage: this.allowCardImage,
            allowMedia: this.allowMedia, playback: this.playback,
            onCardAction: this.onCardAction,
            markdownBuilder: this.markdownBuilder,
            citationCount: this.references.length,
            onCopied: (kind: string, text: string) => this.onMarkdownCopy(this.message.id, kind, text),
            onCitation: (index: number) => {
              const reference = this.references[index - 1];
              if (reference) { this.onQuote(this.message.id, reference); }
            },
            onLink: (url: string) => this.onLink(this.message.id, url)
          })
          if (this.message.status === MessageStatus.STREAMING) {
            Text('▍')
              .fontSize(this.theme.fontSize)
              .fontColor(this.theme.cursorColor)
              .margin({ left: 2 })
          }
        }

        if (this.message.attachments.length > 0) {
          Column({ space: 3 }) {
            ForEach(this.message.attachments, (attachment: Attachment) => {
              Row({ space: 5 }) {
                Text(attachment.kind === 'image' ? '图片' : '附件')
                  .fontSize(11)
                  .fontColor(this.theme.controlColor)
                Text(attachment.name)
                  .fontSize(12)
                  .fontColor(this.message.isUser ? this.theme.userTextColor : this.theme.assistantTextColor)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .width('100%')
            }, (attachment: Attachment) => `${attachment.kind}-${attachment.uri}-${attachment.name}`)
          }
          .width('100%')
          .padding({ top: 4 })
        }

        if (!this.message.isUser && this.references.length > 0) {
          Column({ space: 3 }) {
            Text('参考来源')
              .fontSize(11)
              .fontColor(this.theme.hintTextColor)
            ForEach(this.references, (reference: MessageReference, index: number) => {
              Row({ space: 5 }) {
                Text('[' + (index + 1) + ']')
                  .fontSize(11)
                  .fontColor(this.theme.controlColor)
                Text(reference.title)
                  .fontSize(12)
                  .fontColor(this.theme.userBubbleColor)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .width('100%')
              .onClick(() => {
                this.onQuote(this.message.id, reference);
              })
            }, (reference: MessageReference) => `${reference.title}-${reference.uri ?? ''}`)
          }
          .width('100%')
          .padding({ top: 4 })
        }

        if (!this.message.isUser && this.toolCalls.length > 0) {
          Column({ space: 4 }) {
            ForEach(this.toolCalls, (tool: ToolCallItem) => {
              Row({ space: 7 }) {
                Text('⚙')
                  .fontSize(12)
                  .fontColor(this.theme.controlColor)
                Column({ space: 2 }) {
                  Text(tool.name)
                    .fontSize(12)
                    .fontColor(this.theme.assistantTextColor)
                  if (tool.status !== undefined && tool.status.length > 0) {
                    Text(tool.status)
                      .fontSize(11)
                      .fontColor(this.theme.hintTextColor)
                  }
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                Text('查看')
                  .fontSize(11)
                  .fontColor(this.theme.userBubbleColor)
                  .onClick(() => {
                    this.onToolAction(this.message.id, tool);
                  })
              }
              .width('100%')
            }, (tool: ToolCallItem) => `${tool.name}-${tool.status ?? ''}`)
          }
          .width('100%')
          .padding({ top: 4 })
        }

        if (!this.message.isUser && this.thinking.length > 0) {
          Text(this.showThinking ? '收起思考过程' : '查看思考过程')
            .fontSize(11)
            .fontColor(this.theme.controlColor)
            .onClick(() => {
              this.showThinking = !this.showThinking;
            })
          if (this.showThinking) {
            Text(this.thinking)
              .fontSize(12)
              .fontColor(this.theme.hintTextColor)
              .padding(8)
              .backgroundColor(this.theme.composerBackground)
          }
        }

        if (this.message.status === MessageStatus.ERROR) {
          Row({ space: 8 }) {
            Text(`发送失败：${this.message.errorText}`)
              .fontSize(12)
              .fontColor(this.theme.errorColor)
            Text('重试')
              .fontSize(12)
              .fontColor(this.theme.userBubbleColor)
              .onClick(() => {
                this.onRetry(this.message.id);
              })
          }
          .margin({ top: 6 })
        }
        if (this.message.status === MessageStatus.CANCELLED) {
          Text('已停止生成')
            .fontSize(12)
            .fontColor(this.theme.hintTextColor)
            .margin({ top: 6 })
        }
        if (!this.message.isUser && this.message.status === MessageStatus.DONE && this.showFeedback && this.onFeedback) {
          Row({ space: 14 }) {
            Text(this.feedback === 'up' ? '已赞' : '赞')
              .fontSize(11)
              .fontColor(this.feedback === 'up' ? this.theme.userBubbleColor : this.theme.hintTextColor)
              .onClick(() => {
                this.onFeedback?.(this.message.id, 'up');
              })
            Text(this.feedback === 'down' ? '已踩' : '踩')
              .fontSize(11)
              .fontColor(this.feedback === 'down' ? this.theme.errorColor : this.theme.hintTextColor)
              .onClick(() => {
                this.onFeedback?.(this.message.id, 'down');
              })
          }
          .margin({ top: 3 })
        }
        if (this.message.status === MessageStatus.DONE && this.showMessageActions &&
          (this.onCopy || this.onForward || this.onDelete)) {
          Row({ space: 12 }) {
            if (this.onCopy) {
              Text('复制')
                .fontSize(11)
                .fontColor(this.message.isUser ? this.theme.userTextColor : this.theme.hintTextColor)
                .onClick(() => this.onCopy?.(this.message.id, this.message.content))
            }
            if (this.onForward) {
              Text('转发')
                .fontSize(11)
                .fontColor(this.message.isUser ? this.theme.userTextColor : this.theme.hintTextColor)
                .onClick(() => this.onForward?.(this.message.id))
            }
            if (this.onDelete) {
              Text('删除')
                .fontSize(11)
                .fontColor(this.message.isUser ? this.theme.userTextColor : this.theme.errorColor)
                .onClick(() => this.onDelete?.(this.message.id))
            }
          }
          .margin({ top: 3 })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .padding(this.wideReply ? 0 : {
        left: this.theme.fullWidthReplies ? 14 : 12, right: this.theme.fullWidthReplies ? 14 : 12, top: 10, bottom: 10
      })
      .backgroundColor(this.wideReply ? Color.Transparent :
        (this.message.isUser ? this.theme.userBubbleColor : this.theme.assistantBubbleColor))
      .borderRadius(this.theme.bubbleRadius)
      .width(this.wideReply ? '100%' : (this.message.isUser ? 'auto' : this.theme.bubbleMaxWidthPercent))
      .constraintSize({ maxWidth: this.wideReply ? '100%' : this.theme.bubbleMaxWidthPercent })

      if (!this.message.isUser && !this.wideReply) {
        Blank()
      }
    }
    .width('100%')
    .padding(this.theme.fullWidthReplies ? { left: 16, right: 16, top: 8, bottom: 8 } :
      { left: 12, right: 12, top: 6, bottom: 6 })
  }

  private displayText(): string {
    if (this.message.status === MessageStatus.SENDING) {
      return '正在思考…';
    }
    return this.message.content;
  }
}
