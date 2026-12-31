import { cardTextBuilder } from '@arkgenie/chat-ui';
import { A2uiRendererController, A2uiStream, A2uiSurfaceView, ComponentCatalog } from '@arkgenie/genui';
import { demoMedia } from './DemoCatalog';
import { CardPreview } from '../config/CardPreview';
import { DemoConfig } from '../config/DemoConfig';

const TEMPLATES: string[] = ['basic', 'invite', 'advanced-form', 'movie', 'podcast', 'native-grid', 'journey', 'signup'];
const LABELS: string[] = ['预约参观', '邀请函 1.0', '表单校验', '短片', '播客', '网格', '高铁车次', '活动报名'];

@ComponentV2
export struct CardPlayground {
  @Require @Param catalog: ComponentCatalog;
  @Event onBack: () => void = () => {};
  private basic: ComponentCatalog = new ComponentCatalog('1.0');
  private previews: CardPreview[] = TEMPLATES.map(() => new CardPreview());
  @Local private preview: CardPreview = this.previews[0];
  @Local private selected: number = 0;
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    this.readExample();
    this.applyDraft();
  }

  aboutToDisappear(): void {
    for (const preview of this.previews) { preview.detach(); }
  }

  private readExample(): void {
    const context = this.getUIContext().getHostContext();
    if (context) { this.preview.edit(DemoConfig.readCard(context, TEMPLATES[this.selected])); }
  }

  private applyDraft(): void {
    this.preview.render(this.preview.source, TEMPLATES[this.selected] === 'invite' ? this.basic : this.catalog);
  }

  private select(index: number): void {
    if (this.selected === index) { return; }
    this.preview.pause();
    if (!this.preview.editing) { this.scroller.scrollEdge(Edge.Top); }
    this.selected = index;
    this.preview = this.previews[index];
    if (!this.preview.controller && !this.preview.editing) {
      this.readExample();
      this.applyDraft();
    }
  }

  @Builder
  header(): void {
    Row() {
      Button({ type: ButtonType.Circle }) {
        SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(22).fontColor(['#191D24'])
      }
      .width(40).height(40).backgroundColor(Color.Transparent)
      .accessibilityText('返回示例首页').onClick(() => this.onBack())
      Text('卡片调试').fontSize(19).fontWeight(FontWeight.Bold).fontColor('#171A20').layoutWeight(1)
      Button(this.preview.editing ? '恢复示例' : '编辑源码')
        .fontSize(14).fontColor('#1558BE').height(36).backgroundColor('#FFFFFF')
        .onClick(() => {
          if (this.preview.editing) {
            this.readExample();
            this.preview.error = '';
          } else { this.preview.editing = true; }
        })
    }
    .width('100%').height(58).padding({ left: 6, right: 16 })
    Scroll() {
      Row({ space: 3 }) {
        ForEach(LABELS, (label: string, index: number) => {
          Button(label, { type: ButtonType.Capsule })
            .fontSize(14).fontColor(this.selected === index ? '#1558BE' : '#505B6D')
            .fontWeight(this.selected === index ? FontWeight.Medium : FontWeight.Normal)
            .backgroundColor(this.selected === index ? '#FFFFFF' : Color.Transparent)
            .height(36).padding({ left: 10, right: 10 }).onClick(() => this.select(index))
        }, (label: string) => label)
      }.padding({ left: 14, right: 14 })
    }.scrollable(ScrollDirection.Horizontal).align(Alignment.Start).scrollBar(BarState.Off)
    .width('100%').margin({ bottom: 16 })
  }

  @Builder
  sourceEditor(): void {
    Column({ space: 12 }) {
      Row() {
        Text(TEMPLATES[this.selected] === 'invite' ? 'A2UI 1.0  ·  JSON / JSONL' : 'A2UI v0.9  ·  JSON / JSONL').fontSize(13).fontColor('#566171')
        Blank()
        Button('清空').fontSize(13).fontColor('#1558BE').height(30).backgroundColor(Color.Transparent)
          .onClick(() => { this.preview.edit(''); })
      }.width('100%')
      TextArea({ text: this.preview.source, placeholder: '粘贴单张卡片的 JSON 或 JSONL' })
        .layoutWeight(1).width('100%').fontFamily('monospace').fontSize(13).fontColor('#1C3044')
        .backgroundColor(Color.White).borderRadius(16).padding(14).maxLength(A2uiStream.MAX_LENGTH + 1)
        .onChange((text: string) => { this.preview.edit(text); })
      if (this.preview.error) {
        Text('无法预览 · ' + this.preview.error).fontSize(13).fontColor('#B42121').width('100%').maxLines(3)
      }
      Row({ space: 12 }) {
        Button('上次预览').fontSize(15).fontColor('#1558BE').backgroundColor('#E1EBFF').layoutWeight(1)
          .enabled(this.preview.controller !== undefined)
          .onClick(() => { this.preview.editing = false; })
        Button('应用并预览').fontSize(15).backgroundColor('#1765E9').layoutWeight(1)
          .onClick(() => this.applyDraft())
      }.width('100%')
    }.width('100%').padding({ left: 16, right: 16, bottom: 16 }).layoutWeight(1)
  }

  @Builder
  result(): void {
    Scroll(this.scroller) {
      Column({ space: 12 }) {
        Row() {
          Text('卡片预览').fontSize(17).fontWeight(FontWeight.Bold).fontColor('#171A20')
          Blank()
          Text(this.preview.surfaceId).fontSize(13).fontColor('#526783').maxLines(1)
            .constraintSize({ maxWidth: '58%' }).textOverflow({ overflow: TextOverflow.Ellipsis })
        }.width('100%')
        if (this.preview.controller) {
          Column() {
            A2uiSurfaceView({
              controller: this.preview.controller as A2uiRendererController,
              surfaceId: this.preview.surfaceId,
              allowMedia: demoMedia,
              textBuilder: cardTextBuilder,
              embedded: true
            })
          }.width('100%').backgroundColor(Color.White).borderRadius(18)
          .padding(['visit', 'invite'].includes(this.preview.surfaceId) ? 16 : 0).clip(true)
        }
        Row() {
          Text('交互事件').fontSize(17).fontWeight(FontWeight.Bold).fontColor('#171A20')
          Blank()
          Text('仅本机').fontSize(12).fontColor('#647382')
        }.margin({ top: 8 }).width('100%')
        Column({ space: 10 }) {
          if (this.preview.events.length === 0) {
            Text('操作卡片后，这里会显示事件名和组件 ID。').fontSize(13).fontColor('#647382')
          } else {
            ForEach(this.preview.events, (event: string) => {
              Text(event).fontFamily('monospace').fontSize(13).fontColor('#1D3E60').maxLines(2)
            }, (event: string) => event)
          }
        }.padding(16).width('100%').borderRadius(16).backgroundColor(Color.White).alignItems(HorizontalAlign.Start)
      }
      .width('100%').padding({ left: 16, right: 16, bottom: 24 })
    }.width('100%').layoutWeight(1).align(Alignment.Top).scrollBar(BarState.Off)
  }

  build() {
    Column() {
      this.header()
      if (this.preview.editing) {
        this.sourceEditor()
      } else {
        this.result()
      }
    }.width('100%').height('100%')
  }
}
