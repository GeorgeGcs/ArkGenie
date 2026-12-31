import { ChatMessage, MessageContentType, MessageRole, MessageStatus } from '@arkgenie/core';
import { cardTextBuilder } from './CardTextView';
import { A2uiTheme, A2uiAction, A2uiRendererController, A2uiSurfaceView, ComponentCatalog, A2uiMediaPolicy, A2uiPlayback } from '@arkgenie/genui';
import { ChatTheme } from '../theme/ChatTheme';
import { ChatCardCache } from './ChatCardCache';
import { ChatContentPart } from './ChatContentParser';
import { MarkdownCopyHandler } from './MarkdownActions';
import { MarkdownDocument } from './MarkdownDocument';
import { MarkdownReferences } from './MarkdownLinks';
import { MarkdownViewport } from './MarkdownViewport';
import { MarkdownNavigation } from './MarkdownOutline';
import { MarkdownRenderer } from './MarkdownRenderer';
import { MarkdownPreview } from './MarkdownPreview';

@ObservedV2
export class MarkdownRenderContext {
  @Trace content: string = '';
  @Trace preview: string = '';
  @Trace streaming: boolean = false;
  @Trace theme: ChatTheme = ChatTheme.default();
  @Trace slot: number = 0;
  @Trace identity: string = '';
  @Trace references: MarkdownReferences = new MarkdownReferences();
  allowImage: (url: string) => boolean = () => false;
  onCopied: MarkdownCopyHandler = () => {};
  onCitation: (index: number) => void = () => {};
  onLink: (url: string) => void = () => {};
}

export type CardActionHandler = (messageId: string, action: A2uiAction, controller: A2uiRendererController) => void;

@Builder
function renderNativeMarkdown(context: MarkdownRenderContext): void {
  MarkdownRenderer({
    slot: context.slot, content: context.preview, theme: context.theme, onLink: context.onLink, streaming: context.streaming,
    allowImage: context.allowImage, references: context.references, onCitation: context.onCitation, onCopied: context.onCopied
  })
}

export const nativeMarkdown: WrappedBuilder<[MarkdownRenderContext]> = wrapBuilder(renderNativeMarkdown);

@ComponentV2
struct MarkdownSlot {
  @Require @Param content: string;
  @Param streaming: boolean = false;
  @Param allowImage: (url: string) => boolean = () => false;
  @Param standalone: boolean = false;
  @Param slot: number = 0;
  @Param identity: string = '';
  @Param references: MarkdownReferences | undefined = undefined;
  @Event onCitation: (index: number) => void = () => {};
  @Event onCopied: MarkdownCopyHandler = () => {};
  private document: MarkdownDocument = new MarkdownDocument();
  @Require @Param theme: ChatTheme;
  @Require @Param renderer: WrappedBuilder<[MarkdownRenderContext]>;
  @Event onLink: (url: string) => void = () => {};
  private context: MarkdownRenderContext = new MarkdownRenderContext();
  private preview: MarkdownPreview = new MarkdownPreview();
  @Local private revision: number = 0;

  aboutToAppear(): void {
    this.context.allowImage = (url: string) => this.allowImage(url);
    this.context.onCopied = (kind: string, text: string) => this.onCopied(kind, text);
    this.context.onCitation = (index: number) => this.onCitation(index);
    this.context.onLink = (url: string) => this.onLink(url);
    this.updateText();
  }

  @Monitor('content', 'theme', 'streaming', 'identity', 'references', 'slot')
  updateText(): void {
    this.context.slot = this.slot;
    this.context.identity = this.identity;
    this.context.references = this.references ?? this.document.update([this.content], this.streaming);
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
    Column() {
      ForEach([this.revision], (_revision: number) => {
        this.renderer.builder(this.context)
      }, (revision: number) => String(revision))
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(this.standalone ? 16 : 0)
    .backgroundColor(this.standalone ? this.theme.assistantBubbleColor : Color.Transparent)
    .borderRadius(this.standalone ? this.theme.bubbleRadius : 0)
  }
}

@ObservedV2
class MessageSegment {
  @Trace slot: number = 0;
  @Trace part: ChatContentPart;
  @Trace showSource: boolean = false;

  constructor(part: ChatContentPart) {
    this.part = part;
  }
}

@ComponentV2
export struct AssistantContent {
  @Require @Param message: ChatMessage;
  @Require @Param theme: ChatTheme;
  @Param viewport: MarkdownViewport | undefined = undefined;
  @Param enableCards: boolean = false;
  @Param cardCatalog: ComponentCatalog | undefined = undefined;
  @Param cardCache: ChatCardCache = new ChatCardCache();
  @Param allowMedia: A2uiMediaPolicy = () => false;
  @Param playback: A2uiPlayback = new A2uiPlayback();
  @Param allowMarkdownImage: (url: string) => boolean = () => false;
  @Param allowCardImage: (url: string) => boolean = () => false;
  @Param markdownBuilder: WrappedBuilder<[MarkdownRenderContext]> = nativeMarkdown;
  @Event onCardAction: CardActionHandler = () => {};
  @Event onLink: (url: string) => void = () => {};
  @Param citationCount: number = 0;
  @Event onCitation: (index: number) => void = () => {};
  @Event onCopied: MarkdownCopyHandler = () => {};
  private document: MarkdownDocument = new MarkdownDocument();
  private navigation?: MarkdownNavigation;
  private owner: string = '';
  @Local private references: MarkdownReferences = new MarkdownReferences();
  @Local private segments: MessageSegment[] = [];

  aboutToAppear(): void {
    this.refresh();
  }

  aboutToDisappear(): void {
    if (this.navigation) { this.navigation.current = ''; }
    this.detach();
    for (const segment of this.segments) {
      segment.part.controller?.setActionGuard(() => false);
    }
  }

  private detach(): void {
    for (const segment of this.segments) {
      segment.part.controller?.setActionListener(() => {});
    }
  }

  @Monitor('message', 'message.generation', 'message.content', 'message.contentType', 'message.status', 'enableCards', 'cardCache', 'cardCatalog', 'citationCount')
  refresh(): void {
    this.detach();
    const owner = this.message.id + '-' + this.message.generation;
    if (this.owner !== owner) {
      this.owner = owner;
      if (this.navigation) { this.navigation.current = ''; }
      this.navigation = this.viewport?.connect(this.getUIContext());
    }
    if (!this.enableCards || this.message.role !== MessageRole.ASSISTANT) {
      this.segments = [];
      this.references = this.document.update([this.message.content], this.message.isStreaming, this.citationCount, this.navigation);
      return;
    }
    const id = this.message.id;
    const parser = this.cardCache.get(this.message, this.cardCatalog);
    const parts = parser.update(this.message.content, this.message.isStreaming,
      this.message.contentType === MessageContentType.CARD);
    this.references = this.document.update(parts.filter((p: ChatContentPart) => p.kind === 'markdown')
      .map((p: ChatContentPart) => p.text), this.message.isStreaming && parts[parts.length - 1]?.kind === 'markdown',
      this.citationCount, this.navigation, false, this.message.isStreaming);
    const previous = this.segments;
    let slot = 0;
    this.segments = parts.map((item: ChatContentPart, index: number): MessageSegment => {
      const controller = item.controller;
      if (controller && item.ready) {
        controller.setActionGuard(() => true);
        controller.setActionListener((action: A2uiAction) => this.onCardAction(id, action, controller));
      }
      const old = previous[index];
      const segment = old?.part.id === item.id ? old : new MessageSegment(item);
      if (item.kind === 'markdown') { segment.slot = slot++; }
      segment.part = item;
      return segment;
    });
  }

  @Computed
  get cardTheme(): A2uiTheme {
    return this.theme.darkMode ? A2uiTheme.dark() : new A2uiTheme();
  }

  @LocalBuilder
  cardMarkdown(content: string): void {
    MarkdownSlot({ content: content, theme: this.theme, onLink: this.onLink,
      renderer: this.markdownBuilder, allowImage: this.allowMarkdownImage, onCopied: this.onCopied })
  }

  @Builder
  fallback(segment: MessageSegment): void {
    if (this.theme.fullWidthReplies) {
      Button({ type: ButtonType.Normal }) {
        Row({ space: 8 }) {
          SymbolGlyph($r('sys.symbol.code')).fontSize(18).fontColor([this.theme.controlColor])
          Text(this.message.status === MessageStatus.CANCELLED ? '卡片未生成完整' : '无法显示卡片')
            .fontSize(14).fontColor(this.theme.controlColor).layoutWeight(1)
          Text(segment.showSource ? '收起原文' : '查看原文').fontSize(14).fontColor(this.theme.quoteBorderColor)
        }.width('100%')
      }
      .width('100%').padding(12).borderRadius(14).backgroundColor(this.theme.assistantBubbleColor)
      .onClick(() => { segment.showSource = !segment.showSource; })
    }
    if (!this.theme.fullWidthReplies || segment.showSource) {
      Text(segment.part.text).fontSize(13).fontFamily('monospace')
        .fontColor(this.theme.codeTextColor).padding(8).width('100%')
        .backgroundColor(this.theme.codeBlockBackground).borderRadius(6)
        .copyOption(CopyOptions.InApp)
    }
  }

  build() {
    Column({ space: this.theme.fullWidthReplies ? 12 : 8 }) {
      if (this.message.status === MessageStatus.SENDING) {
        Text('正在思考…').fontSize(this.theme.fontSize).fontColor(this.theme.hintTextColor)
      } else if (!this.enableCards || this.message.role !== MessageRole.ASSISTANT) {
        MarkdownSlot({
          content: this.message.content, theme: this.theme, onLink: this.onLink, renderer: this.markdownBuilder,
          references: this.references, allowImage: this.allowMarkdownImage,
          onCitation: this.onCitation, onCopied: this.onCopied,
          identity: this.message.id + '-' + this.message.generation, standalone: this.theme.fullWidthReplies,
          streaming: this.message.role === MessageRole.ASSISTANT && this.message.isStreaming
        })
      } else {
        ForEach(this.segments, (segment: MessageSegment) => {
          if (segment.part.kind === 'card' && segment.part.controller) {
            A2uiSurfaceView({
              controller: segment.part.controller as A2uiRendererController,
              surfaceId: segment.part.surfaceId,
              embedded: true, theme: this.cardTheme, textBuilder: cardTextBuilder,
              allowImage: this.allowCardImage,
              allowMedia: this.allowMedia, playback: this.playback, mediaReady: segment.part.ready,
              markdownBuilder: this.cardMarkdown
            })
              .enabled(segment.part.ready)
          } else if (segment.part.kind === 'pending') {
            Text('正在生成卡片…').fontSize(13).fontColor(this.theme.hintTextColor)
          } else if (segment.part.kind === 'code') {
            this.fallback(segment)
          } else {
            MarkdownSlot({
              slot: segment.slot, content: segment.part.text, theme: this.theme, onLink: this.onLink, renderer: this.markdownBuilder,
              references: this.references, allowImage: this.allowMarkdownImage,
              onCitation: this.onCitation, onCopied: this.onCopied,
              identity: this.message.id + '-' + this.message.generation + '-' + segment.part.id,
              standalone: this.theme.fullWidthReplies && this.segments.length === 1,
              streaming: this.message.isStreaming && segment === this.segments[this.segments.length - 1]
            })
          }
        }, (segment: MessageSegment, index: number) =>
          this.message.generation + '-' + index + '-' + segment.part.id)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}
