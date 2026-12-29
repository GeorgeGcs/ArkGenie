import { ChatCardCache } from './ChatCardCache';
import { CardActionHandler, MarkdownRenderContext, nativeMarkdown } from './AssistantContent';
import { ChatController, ChatMessage } from '@arkgenie/core';
import { ChatTheme } from '../theme/ChatTheme';
import { MessageBubble, MessageReference, ToolCallItem } from './MessageBubble';

@ComponentV2
export struct MessageList {
  @Require @Param controller: ChatController;
  @Param enableCards: boolean = false;
  @Param allowCardImage: (url: string) => boolean = () => false;
  @Param markdownBuilder: WrappedBuilder<[MarkdownRenderContext]> = nativeMarkdown;
  @Event onCardAction: CardActionHandler = () => {};
  @Param cardCache: ChatCardCache = new ChatCardCache();
  @Param theme: ChatTheme = ChatTheme.default();
  @Param referencesFor: (message: ChatMessage) => MessageReference[] = (_message: ChatMessage) => [];
  @Param toolCallsFor: (message: ChatMessage) => ToolCallItem[] = (_message: ChatMessage) => [];
  @Param thinkingFor: (message: ChatMessage) => string = (_message: ChatMessage) => '';
  @Param showMessageActions: boolean = true;
  @Param showFeedback: boolean = true;
  @Param autoFollow: boolean = true;
  @Event onQuote: (messageId: string, reference: MessageReference) => void = () => {
  };
  @Event onFeedback: (messageId: string, value: string) => void = () => {
  };
  @Event onToolAction: (messageId: string, tool: ToolCallItem) => void = () => {
  };
  @Event onLink: (messageId: string, url: string) => void = () => {};
  @Event onCopy: (messageId: string, content: string) => void = () => {
  };
  @Event onForward: (messageId: string) => void = () => {
  };
  @Event onDelete: (messageId: string) => void = () => {
  };
  private scroller: Scroller = new Scroller();
  private following: boolean = true;
  private followTimer: number | null = null;

  @Monitor('controller.messages.length', 'controller.contentRevision')
  onMessageCountChange(): void {
    if (this.autoFollow && this.following && this.followTimer === null) {
      this.followTimer = setTimeout(() => {
        this.followTimer = null;
        if (this.autoFollow && this.following) { this.scrollToEnd(); }
      }, 0);
    }
  }

  @Monitor('controller.currentSessionId')
  onSessionChange(): void {
    this.following = true;
    this.onMessageCountChange();
  }

  aboutToDisappear(): void {
    if (this.followTimer !== null) {
      clearTimeout(this.followTimer);
      this.followTimer = null;
    }
  }

  build() {
    List({ scroller: this.scroller }) {
      Repeat<ChatMessage>(this.controller.messages).each((entry: RepeatItem<ChatMessage>) => {
        ListItem() {
          MessageBubble({
            message: entry.item,
            enableCards: this.enableCards,
            allowCardImage: this.allowCardImage,
            markdownBuilder: this.markdownBuilder,
            onCardAction: this.onCardAction,
            cardCache: this.cardCache,
            theme: this.theme,
            references: this.referencesFor(entry.item),
            toolCalls: this.toolCallsFor(entry.item),
            thinking: this.thinkingFor(entry.item),
            showMessageActions: this.showMessageActions,
            showFeedback: this.showFeedback,
            onRetry: (messageId: string) => {
              this.controller.retry(messageId);
            },
            onQuote: (messageId: string, reference: MessageReference) => {
              this.onQuote(messageId, reference);
            },
            onFeedback: (messageId: string, value: string) => {
              this.onFeedback(messageId, value);
            },
            onToolAction: (messageId: string, tool: ToolCallItem) => {
              this.onToolAction(messageId, tool);
            },
            onLink: (messageId: string, url: string) => this.onLink(messageId, url),
            onCopy: (messageId: string, content: string) => {
              this.onCopy(messageId, content);
            },
            onForward: (messageId: string) => {
              this.onForward(messageId);
            },
            onDelete: (messageId: string) => {
              this.onDelete(messageId);
            }
          })
        }
      }).key((item: ChatMessage) => item.id).virtualScroll()
    }
    .width('100%')
    .layoutWeight(1)
    .scrollBar(BarState.Off)
    .onScrollFrameBegin((offset: number) => {
      if (offset < 0) { this.following = false; }
      return { offsetRemain: offset };
    })
    .onReachEnd(() => { this.following = true; })
  }

  /** 供父组件在新消息到达时调用 */
  scrollToEnd(): void {
    this.following = true;
    this.scroller.scrollEdge(Edge.Bottom);
  }

}
