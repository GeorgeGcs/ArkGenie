import { MarkdownViewport } from './MarkdownViewport';
import { ChatCardCache } from './ChatCardCache';
import { A2uiAction, A2uiRendererController, ComponentCatalog, A2uiMediaPolicy, A2uiPlayback } from '@arkgenie/genui';
import { CardActionHandler, MarkdownRenderContext, nativeMarkdown } from './AssistantContent';
import { ChatController, ChatMessage } from '@arkgenie/core';
import { ChatTheme } from '../theme/ChatTheme';
import { MessageBubble, MessageReference, ToolCallItem } from './MessageBubble';

@ComponentV2
export struct MessageList {
  @Require @Param controller: ChatController;
  @Param enableCards: boolean = false;
  @Param cardCatalog: ComponentCatalog | undefined = undefined;
  @Param allowMedia: A2uiMediaPolicy = () => false;
  private playback: A2uiPlayback = new A2uiPlayback();
  @Param allowMarkdownImage: (url: string) => boolean = () => false;
  @Param allowCardImage: (url: string) => boolean = () => false;
  @Param markdownBuilder: WrappedBuilder<[MarkdownRenderContext]> = nativeMarkdown;
  @Event onMarkdownCopy: (messageId: string, kind: string, text: string) => void = () => {};
  @Event onCardAction: CardActionHandler = () => {};
  @Param cardCache: ChatCardCache = new ChatCardCache();
  @Param theme: ChatTheme = ChatTheme.default();
  @Param referencesFor: (message: ChatMessage) => MessageReference[] = (_message: ChatMessage) => [];
  @Param toolCallsFor: (message: ChatMessage) => ToolCallItem[] = (_message: ChatMessage) => [];
  @Param thinkingFor: (message: ChatMessage) => string = (_message: ChatMessage) => '';
  @Param showMessageActions: boolean = true;
  @Param showFeedback: boolean = true;
  @Param feedbackFor: (message: ChatMessage) => string = (_message: ChatMessage) => '';
  @Param autoFollow: boolean = true;
  @Event onQuote: (messageId: string, reference: MessageReference) => void = () => {
  };
  @Param onFeedback: ((messageId: string, value: string) => void) | undefined = undefined;
  @Event onToolAction: (messageId: string, tool: ToolCallItem) => void = () => {
  };
  @Event onLink: (messageId: string, url: string) => void = () => {};
  @Param onCopy: ((messageId: string, content: string) => void) | undefined = undefined;
  @Param onForward: ((messageId: string) => void) | undefined = undefined;
  @Param onDelete: ((messageId: string) => void) | undefined = undefined;
  private scroller: Scroller = new Scroller();
  private viewport: MarkdownViewport = new MarkdownViewport(this.scroller);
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

  @Monitor('controller', 'controller.currentSessionId')
  onSessionChange(): void {
    this.playback.stop();
    this.following = true;
    this.onMessageCountChange();
  }

  aboutToDisappear(): void {
    this.playback.stop();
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
            viewport: this.viewport,
            message: entry.item,
            enableCards: this.enableCards,
            cardCatalog: this.cardCatalog,
            allowMarkdownImage: this.allowMarkdownImage,
            allowCardImage: this.allowCardImage,
            allowMedia: this.allowMedia, playback: this.playback,
            markdownBuilder: this.markdownBuilder,
            onMarkdownCopy: this.onMarkdownCopy,
            onCardAction: (id: string, action: A2uiAction, card: A2uiRendererController) => {
              const chat = this.controller;
              const session = chat.sessionRevision;
              const message = entry.item;
              const generation = message.generation;
              if (message.id !== id || !chat.messages.includes(message)) { return; }
              card.setActionGuard(() => this.controller === chat && chat.sessionRevision === session &&
                message.generation === generation && chat.messages.includes(message));
              this.onCardAction(id, action, card);
            },
            cardCache: this.cardCache,
            theme: this.theme,
            references: this.referencesFor(entry.item),
            toolCalls: this.toolCallsFor(entry.item),
            thinking: this.thinkingFor(entry.item),
            showMessageActions: this.showMessageActions,
            showFeedback: this.showFeedback,
            feedback: this.feedbackFor(entry.item),
            onRetry: (messageId: string) => {
              this.controller.retry(messageId);
            },
            onQuote: (messageId: string, reference: MessageReference) => {
              this.onQuote(messageId, reference);
            },
            onFeedback: this.onFeedback,
            onToolAction: (messageId: string, tool: ToolCallItem) => {
              this.onToolAction(messageId, tool);
            },
            onLink: (messageId: string, url: string) => this.onLink(messageId, url),
            onCopy: this.onCopy,
            onForward: this.onForward,
            onDelete: this.onDelete
          })
        }
      }).key((item: ChatMessage) => item.id).virtualScroll()
    }
    .id(this.viewport.id)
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
