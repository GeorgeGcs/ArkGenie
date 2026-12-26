import { ChatMessage, MessageContentType, MessageRole, MessageStatus } from '@arkgenie/core';
import { A2uiAction, A2uiRendererController, A2uiSurfaceView } from '@arkgenie/genui';
import { ChatTheme } from '../theme/ChatTheme';
import { ChatContentParser, ChatContentPart } from './ChatContentParser';
import { MarkdownRenderer } from './MarkdownRenderer';
import { MarkdownPreview } from './MarkdownPreview';

@ObservedV2
export class MarkdownRenderContext {
  @Trace content: string = '';
  @Trace preview: string = '';
  @Trace streaming: boolean = false;
  @Trace theme: ChatTheme = ChatTheme.default();
  onLink: (url: string) => void = () => {};
}

export type CardActionHandler = (messageId: string, action: A2uiAction, controller: A2uiRendererController) => void;

@Builder
function renderNativeMarkdown(context: MarkdownRenderContext): void {
  MarkdownRenderer({ content: context.preview, theme: context.theme, onLink: context.onLink })
}

export const nativeMarkdown: WrappedBuilder<[MarkdownRenderContext]> = wrapBuilder(renderNativeMarkdown);

@ComponentV2
struct MarkdownSlot {
  @Require @Param content: string;
  @Param streaming: boolean = false;
  @Require @Param theme: ChatTheme;
  @Require @Param renderer: WrappedBuilder<[MarkdownRenderContext]>;
  @Event onLink: (url: string) => void = () => {};
  private context: MarkdownRenderContext = new MarkdownRenderContext();
  private preview: MarkdownPreview = new MarkdownPreview();
  @Local private revision: number = 0;

  aboutToAppear(): void {
    this.context.onLink = (url: string) => this.onLink(url);
    this.updateText();
  }

  @Monitor('content', 'theme', 'streaming')
  updateText(): void {
    this.context.content = this.content;
    this.context.streaming = this.streaming;
    this.context.preview = this.preview.render(this.content, this.streaming);
    this.context.theme = this.theme;
  }

  @Monitor('renderer')
  switchRenderer(): void {
    this.revision++;
  }

  build() {
    ForEach([this.revision], (_revision: number) => {
      this.renderer.builder(this.context)
    }, (revision: number) => String(revision))
  }
}

/** 消息列表回收气泡后，重新滚入视口的卡片仍保留本次对话中的输入。 */
export class ChatCardCache {
  private parsers: WeakMap<ChatMessage, ChatContentParser> = new WeakMap();

  get(message: ChatMessage): ChatContentParser {
    let parser = this.parsers.get(message);
    if (!parser || message.status === MessageStatus.SENDING) {
      parser = new ChatContentParser();
      this.parsers.set(message, parser);
    }
    return parser;
  }
}

@ObservedV2
class MessageSegment {
  @Trace part: ChatContentPart;

  constructor(part: ChatContentPart) {
    this.part = part;
  }
}

@ComponentV2
export struct AssistantContent {
  @Require @Param message: ChatMessage;
  @Require @Param theme: ChatTheme;
  @Param enableCards: boolean = false;
  @Param cardCache: ChatCardCache = new ChatCardCache();
  @Param allowCardImage: (url: string) => boolean = () => false;
  @Param markdownBuilder: WrappedBuilder<[MarkdownRenderContext]> = nativeMarkdown;
  @Event onCardAction: CardActionHandler = () => {};
  @Event onLink: (url: string) => void = () => {};
  @Local private segments: MessageSegment[] = [];

  aboutToAppear(): void {
    this.refresh();
  }

  aboutToDisappear(): void {
    this.detach();
  }

  private detach(): void {
    for (const segment of this.segments) {
      segment.part.controller?.setActionListener(() => {});
    }
  }

  @Monitor('message', 'message.content', 'message.contentType', 'message.status', 'enableCards', 'cardCache')
  refresh(): void {
    this.detach();
    if (!this.enableCards || this.message.role !== MessageRole.ASSISTANT) {
      this.segments = [];
      return;
    }
    const id = this.message.id;
    const parser = this.cardCache.get(this.message);
    const parts = parser.update(this.message.content, this.message.isStreaming,
      this.message.contentType === MessageContentType.CARD);
    const previous = this.segments;
    this.segments = parts.map((item: ChatContentPart, index: number): MessageSegment => {
      const controller = item.controller;
      if (controller && item.ready) {
        controller.setActionListener((action: A2uiAction) => this.onCardAction(id, action, controller));
      }
      const segment = previous[index];
      if (!segment || segment.part.id !== item.id) { return new MessageSegment(item); }
      segment.part = item;
      return segment;
    });
  }

  @LocalBuilder
  cardMarkdown(content: string): void {
    MarkdownSlot({ content: content, theme: this.theme, onLink: this.onLink, renderer: this.markdownBuilder })
  }

  build() {
    Column({ space: 8 }) {
      if (this.message.status === MessageStatus.SENDING) {
        Text('正在思考…').fontSize(this.theme.fontSize).fontColor(this.theme.hintTextColor)
      } else if (!this.enableCards || this.message.role !== MessageRole.ASSISTANT) {
        MarkdownSlot({
          content: this.message.content, theme: this.theme, onLink: this.onLink, renderer: this.markdownBuilder,
          streaming: this.message.role === MessageRole.ASSISTANT && this.message.isStreaming
        })
      } else {
        ForEach(this.segments, (segment: MessageSegment) => {
          if (segment.part.kind === 'card' && segment.part.controller) {
            A2uiSurfaceView({
              controller: segment.part.controller as A2uiRendererController,
              surfaceId: segment.part.surfaceId,
              embedded: true,
              allowImage: this.allowCardImage,
              markdownBuilder: this.cardMarkdown
            })
              .enabled(segment.part.ready)
          } else if (segment.part.kind === 'pending') {
            Text('正在生成卡片…').fontSize(13).fontColor(this.theme.hintTextColor)
          } else if (segment.part.kind === 'code') {
            Text(segment.part.text).fontSize(13).fontFamily('monospace')
              .fontColor(this.theme.codeTextColor).padding(8).width('100%')
              .backgroundColor(this.theme.codeBlockBackground).borderRadius(6)
          } else {
            MarkdownSlot({
              content: segment.part.text, theme: this.theme, onLink: this.onLink, renderer: this.markdownBuilder,
              streaming: this.message.isStreaming && segment === this.segments[this.segments.length - 1]
            })
          }
        }, (segment: MessageSegment, index: number) => index + '-' + segment.part.id + '-' + segment.part.ready)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}
