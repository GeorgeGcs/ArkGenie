import { ChatMessage, MessageRole, MessageStatus } from '@arkgenie/core';
import { A2uiAction, A2uiRendererController, ComponentCatalog } from '@arkgenie/genui';
import { AssistantContent, ChatTheme, MarkdownRenderContext, MarkdownViewport, nativeMarkdown } from '@arkgenie/chat-ui';
import { rideMessage } from '../config/RideMessage';
import { RideSession } from '../config/RideSession';
import { rideCatalog } from './RideChart';

@ComponentV2
struct RideTool {
  @Require @Param label: string;
  @Require @Param theme: ChatTheme;
  @Param active: boolean = false;
  @Event action: () => void = () => {};

  build() {
    Button(this.label, { type: ButtonType.Normal })
      .height(36).fontSize(14).fontColor(this.active ? this.theme.quoteBorderColor : this.theme.controlColor)
      .padding({ left: 10, right: 10 }).borderRadius(12)
      .backgroundColor(this.active ? this.theme.assistantBubbleColor : Color.Transparent)
      .accessibilityText(this.label)
      .onClick(() => this.action())
  }
}

@ComponentV2
export struct RidePlayground {
  @Require @Param rich: WrappedBuilder<[MarkdownRenderContext]>;
  @Event onBack: () => void = () => {};
  @Local private theme: ChatTheme = ChatTheme.reading();
  @Local private enhanced: boolean = true;
  @Local private charts: boolean = true;
  @Local private compact: boolean = false;
  @Local private playing: boolean = false;
  @Local private catalog: ComponentCatalog = rideCatalog(true);
  @Local private reply: ChatMessage = new ChatMessage('ride', MessageRole.ASSISTANT, rideMessage(true).join(''));
  private session: RideSession = new RideSession();
  private scroll: Scroller = new Scroller();
  private viewport: MarkdownViewport = new MarkdownViewport(this.scroll);
  private timer: number = -1;

  aboutToDisappear(): void {
    this.session.close();
    clearTimeout(this.timer);
  }

  private replay(stream: boolean, keepPlan: boolean = false): void {
    clearTimeout(this.timer);
    this.session.close();
    this.session = keepPlan ? new RideSession(undefined, this.session.options) : new RideSession();
    const parts = rideMessage(this.charts, this.session.options);
    this.reply.generation++;
    this.playing = stream;
    this.reply.status = stream ? MessageStatus.STREAMING : MessageStatus.DONE;
    this.reply.content = stream ? parts[0] : parts.join('');
    this.scroll.scrollEdge(Edge.Top);
    if (stream) { this.advance(parts, 1); }
  }

  private advance(parts: string[], index: number): void {
    this.timer = setTimeout(() => {
      this.reply.content += parts[index];
      if (index + 1 < parts.length) {
        this.advance(parts, index + 1);
      } else {
        this.reply.status = MessageStatus.DONE;
        this.playing = false;
      }
    }, 1050);
  }

  private colorMode(): void {
    const theme = this.theme.darkMode ? ChatTheme.reading() : ChatTheme.dark();
    theme.fullWidthReplies = true;
    this.theme = theme;
  }

  build() {
    Column() {
      Row() {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(22).fontColor([this.theme.assistantTextColor])
        }.width(40).height(40).backgroundColor(Color.Transparent).onClick(() => this.onBack())
          .accessibilityText('返回示例首页')
        Text('A2UI 1.0').fontSize(19).fontWeight(FontWeight.Bold).fontColor(this.theme.assistantTextColor)
          .layoutWeight(1)
        RideTool({ label: this.playing ? '完成生成' : '流式重播', theme: this.theme, active: true,
          action: () => this.replay(!this.playing) })
        RideTool({ label: this.theme.darkMode ? '浅色' : '深色', theme: this.theme, action: () => this.colorMode() })
      }.width('100%').height(54).padding({ left: 4, right: 8 })
      Scroll(this.scroll) {
        Column() {
          AssistantContent({
            message: this.reply, theme: this.theme, viewport: this.viewport,
            markdownBuilder: this.enhanced ? this.rich : nativeMarkdown,
            enableCards: true, cardCatalog: this.catalog,
            onCardAction: (_id: string, action: A2uiAction, controller: A2uiRendererController) => {
              this.session.handle(action, controller);
            }
          })
        }
        .padding({ left: 12, right: 12, top: 16, bottom: 24 })
        .width('100%').backgroundColor(this.theme.assistantBubbleColor).borderRadius(20)
      }
      .id(this.viewport.id).layoutWeight(1).width('100%').constraintSize({ maxWidth: this.compact ? 320 : 620 })
      .padding({ left: 8, right: 8 }).align(Alignment.TopStart).scrollBar(BarState.Off)
      Row() {
        RideTool({ label: this.charts ? '切到列表' : '切到图表', theme: this.theme, action: () => {
          this.charts = !this.charts;
          this.catalog = rideCatalog(this.charts);
          this.replay(false, true);
        } })
        RideTool({ label: this.enhanced ? '原生排版' : '增强排版', theme: this.theme,
          action: () => { this.enhanced = !this.enhanced; } })
        RideTool({ label: this.compact ? '全宽' : '窄屏', active: this.compact, theme: this.theme,
          action: () => { this.compact = !this.compact; } })
      }.width('100%').height(54).justifyContent(FlexAlign.SpaceEvenly)
    }.width('100%').height('100%').backgroundColor(this.theme.backgroundColor)
  }
}
