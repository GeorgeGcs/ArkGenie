import { ChatController, ChatMessage, ChatSession } from '@arkgenie/core';
import { ChatTheme, ChatView, MarkdownRenderContext, MessageReference, nativeMarkdown } from '@arkgenie/chat-ui';
import { RichMarkdown } from '@arkgenie/rich-markdown';
import { DemoRuntime } from '../config/DemoRuntime';
import { MarkdownPlayground } from './MarkdownPlayground';
import { DemoReplies, SOURCES_PROMPT, SOURCES_REPLY } from '../config/DemoReplies';
import { DemoExample, exampleTitle } from '../config/DemoExamples';
import { DemoGallery } from './DemoGallery';
import { RidePlayground } from './RidePlayground';
import { CardPlayground } from './CardPlayground';
import { createDemoCatalog, demoMedia } from './DemoCatalog';
import { ComponentCatalog } from '@arkgenie/genui';

@Builder
function richMarkdown(context: MarkdownRenderContext): void {
  RichMarkdown({
    slot: context.slot, content: context.preview, streaming: context.streaming, identity: context.identity,
    theme: context.theme, references: context.references, onCitation: context.onCitation,
    onLink: context.onLink, onCopied: context.onCopied, allowImage: context.allowImage
  })
}

const rich: WrappedBuilder<[MarkdownRenderContext]> = wrapBuilder(richMarkdown);

@Entry
@ComponentV2
struct Index {
  private controller: ChatController = DemoRuntime.getController();
  private theme: ChatTheme = ChatTheme.reading();
  private catalog: ComponentCatalog = createDemoCatalog();
  @Local private enhanced: boolean = true;
  @Local private showRide: boolean = false;
  @Local private showMarkdown: boolean = false;
  @Local private showHistory: boolean = false;
  @Local private showPlayground: boolean = false;

  @Computed
  get history(): ChatSession[] {
    return this.controller.sessionManager.sessions
      .filter((session: ChatSession) => session.messages.length > 0)
      .sort((a: ChatSession, b: ChatSession) => b.updatedAt - a.updatedAt);
  }

  private sessionInfo(session: ChatSession): string {
    const time = new Date(session.updatedAt);
    const hour = String(time.getHours()).padStart(2, '0');
    const minute = String(time.getMinutes()).padStart(2, '0');
    return `${time.getMonth() + 1} 月 ${time.getDate()} 日 ${hour}:${minute}  ·  ${session.messages.length} 条消息`;
  }

  private sources(message: ChatMessage): MessageReference[] {
    if (message.isUser || !message.content.startsWith(SOURCES_REPLY)) { return []; }
    return [
      { title: '东湖步行手册 · 观鸟台', excerpt: '示例路书标注了两处休息点。观鸟台附近有长椅，建议在这里休息 15 分钟。' },
      { title: '周末小队 · 补给记录', excerpt: '示例行程在湖心亭停留 30 分钟，用餐、补水后进入林荫路段。' }
    ];
  }

  onBackPress(): boolean {
    if (this.showRide) {
      this.showRide = false;
      return true;
    }
    if (this.showMarkdown) {
      this.showMarkdown = false;
      return true;
    }
    if (this.showPlayground) {
      this.showPlayground = false;
      return true;
    }
    if (this.showHistory) {
      this.showHistory = false;
      return true;
    }
    if (this.controller.messages.length === 0) { return false; }
    DemoRuntime.showExamples();
    return true;
  }

  @LocalBuilder
  gallery(): void {
    DemoGallery({
      onSelect: (item: DemoExample) => { this.controller.send(item.prompt); },
      onRide: () => { this.showRide = true; },
      onMarkdown: () => { this.showMarkdown = true; },
      onSources: () => { this.controller.send(SOURCES_PROMPT); },
      onPlayground: () => { this.showPlayground = true; },
      onHistory: () => { this.showHistory = true; }
    })
  }

  @Builder
  mode(label: string, enhanced: boolean): void {
    Button(label, { type: ButtonType.Normal })
      .fontSize(14).fontColor(this.enhanced === enhanced ? '#171A20' : '#606773')
      .fontWeight(this.enhanced === enhanced ? FontWeight.Medium : FontWeight.Normal)
      .backgroundColor(this.enhanced === enhanced ? '#FFFFFF' : Color.Transparent)
      .borderRadius(14).height(32).width(58).padding(0)
      .accessibilityText(label + ' Markdown' + (this.enhanced === enhanced ? '，已选中' : ''))
      .onClick(() => { this.enhanced = enhanced; })
  }

  @Builder
  pageHeader(title: string): void {
    Row() {
      Button({ type: ButtonType.Circle }) {
        SymbolGlyph($r('sys.symbol.arrow_left')).fontSize(22).fontColor(['#191D24'])
      }
      .width(40).height(40).backgroundColor(Color.Transparent)
      .accessibilityText('返回示例首页')
      .onClick(() => { this.onBackPress(); })
      Text(title).fontSize(19).fontWeight(FontWeight.Bold).fontColor('#171A20').margin({ left: 4, right: 8 })
        .layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      if (!this.showHistory) {
        Row() {
          this.mode('原生', false)
          this.mode('增强', true)
        }
        .padding(3).backgroundColor('#E4E7EC').borderRadius(17)
      }
    }
    .width('100%').height(58).padding({ left: 6, right: 16 })
  }

  @Builder
  historyList(): void {
    Column() {
      this.pageHeader('历史对话')
      if (this.history.length === 0) {
        Column({ space: 14 }) {
          SymbolGlyph($r('sys.symbol.clock_arrow_2_circlepath')).fontSize(42).fontColor(['#9199A5'])
          Text('还没有对话').fontSize(16).fontColor('#656C78')
        }.justifyContent(FlexAlign.Center).layoutWeight(1)
      } else {
        List({ space: 10 }) {
          ForEach(this.history, (session: ChatSession) => {
            ListItem() {
              Button({ type: ButtonType.Normal }) {
                Row({ space: 12 }) {
                  SymbolGlyph($r('sys.symbol.message')).fontSize(20).fontColor(['#656C78'])
                  Column({ space: 5 }) {
                    Text(session.messages[0].content)
                      .fontSize(16).fontColor('#171A20').fontWeight(FontWeight.Medium)
                      .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(this.sessionInfo(session)).fontSize(12).fontColor('#656C78')
                  }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                  SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(15).fontColor(['#A4AAB3'])
                }.width('100%')
              }
              .width('100%').padding(16).borderRadius(16).backgroundColor('#FFFFFF')
              .onClick(() => {
                if (this.controller.switchSession(session.id)) { this.showHistory = false; }
              })
            }
          }, (session: ChatSession) => session.id)
        }.width('100%').layoutWeight(1).padding({ left: 16, right: 16 })
      }
    }.width('100%').height('100%')
  }

  build() {
    Stack() {
      Column() {
        if (this.showRide) {
          RidePlayground({ rich: rich, onBack: () => { this.showRide = false; } })
        } else if (this.showMarkdown) {
          MarkdownPlayground({ onBack: () => { this.showMarkdown = false; } })
        } else if (this.showPlayground) {
          CardPlayground({ catalog: this.catalog, onBack: () => { this.showPlayground = false; } })
        } else if (this.showHistory) {
          this.historyList()
        } else if (this.controller.messages.length > 0) {
          this.pageHeader(this.controller.messages[0].content === SOURCES_PROMPT ?
            '来源问答' : exampleTitle(this.controller.messages[0].content))
        }
        ChatView({
          controller: this.controller,
          theme: this.theme,
          enableCards: true,
          cardCatalog: this.catalog,
          allowMedia: demoMedia,
          emptyBuilder: this.gallery,
          onCardAction: DemoReplies.handle,
          referencesFor: (message: ChatMessage) => this.sources(message),
          onQuote: (_id: string, reference: MessageReference) => {
            this.getUIContext().showAlertDialog({ title: reference.title, message: reference.excerpt ?? '',
              confirm: { value: '关闭', action: () => {} } });
          },
          markdownBuilder: this.enhanced ? rich : nativeMarkdown,
          showFeedback: false,
          showMessageActions: false
        })
          .layoutWeight(1)
          .visibility(this.showRide || this.showHistory || this.showPlayground || this.showMarkdown ? Visibility.None : Visibility.Visible)
      }
      .width('100%').height('100%').constraintSize({ maxWidth: 760 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.theme.backgroundColor)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
