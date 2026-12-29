import { ChatCardCache } from './components/ChatCardCache';
import { CardActionHandler, MarkdownRenderContext, nativeMarkdown } from './components/AssistantContent';
import { ChatController, ChatMessage } from '@arkgenie/core';
import { ChatTheme } from './theme/ChatTheme';
import { MessageList } from './components/MessageList';
import { Composer } from './components/Composer';
import { SuggestedPrompts } from './components/SuggestedPrompts';
import { MessageReference, ToolCallItem } from './components/MessageBubble';

@ComponentV2
export struct ChatView {
  @Require @Param controller: ChatController;
  @Param enableCards: boolean = false;
  @Param allowCardImage: (url: string) => boolean = () => false;
  @Param markdownBuilder: WrappedBuilder<[MarkdownRenderContext]> = nativeMarkdown;
  @Event onCardAction: CardActionHandler = () => {};
  @Param theme: ChatTheme = ChatTheme.default();
  @Param suggestedPrompts: string[] = [];
  @BuilderParam emptyBuilder?: () => void;
  private cardCache: ChatCardCache = new ChatCardCache();
  @Param enableVoice: boolean = false;
  @Param enableAttachment: boolean = false;
  @Param autoFollow: boolean = true;
  @Param showMessageActions: boolean = true;
  @Param showFeedback: boolean = true;
  @Param referencesFor: (message: ChatMessage) => MessageReference[] =
    (_message: ChatMessage) => [];
  @Param toolCallsFor: (message: ChatMessage) => ToolCallItem[] =
    (_message: ChatMessage) => [];
  @Param thinkingFor: (message: ChatMessage) => string =
    (_message: ChatMessage) => '';
  @Event onVoice: () => void = () => {
  };
  @Event onAttachment: () => void = () => {
  };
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

  build() {
    Column() {
      if (this.controller.messages.length === 0 && this.emptyBuilder) {
        Column() {
          this.emptyBuilder()
        }
        .width('100%')
        .layoutWeight(1)
      } else if (this.controller.messages.length === 0 && this.suggestedPrompts.length > 0) {
        Blank()
        SuggestedPrompts({
          prompts: this.suggestedPrompts,
          theme: this.theme,
          onPick: (text: string) => {
            this.controller.send(text);
          }
        })
      } else {
        MessageList({
          controller: this.controller,
          cardCache: this.cardCache,
          enableCards: this.enableCards,
          allowCardImage: this.allowCardImage,
          markdownBuilder: this.markdownBuilder,
          onCardAction: this.onCardAction,
          theme: this.theme,
          referencesFor: this.referencesFor,
          toolCallsFor: this.toolCallsFor,
          thinkingFor: this.thinkingFor,
          autoFollow: this.autoFollow,
          showMessageActions: this.showMessageActions,
          showFeedback: this.showFeedback,
          onQuote: this.onQuote,
          onFeedback: this.onFeedback,
          onToolAction: this.onToolAction,
          onCopy: this.onCopy,
          onLink: this.onLink,
          onForward: this.onForward,
          onDelete: this.onDelete
        })
      }

      Composer({
        isGenerating: this.controller.isGenerating,
        theme: this.theme,
        enableVoice: this.enableVoice,
        enableAttachment: this.enableAttachment,
        trySend: (text: string): boolean => {
          return this.controller.send(text);
        },
        onStop: () => {
          this.controller.stop();
        },
        onVoice: () => {
          this.onVoice();
        },
        onAttachment: () => {
          this.onAttachment();
        }
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.theme.backgroundColor)
  }
}
