import { cards, DemoExample, markdown } from '../config/DemoExamples';

@ComponentV2
export struct DemoGallery {
  @Event onSelect: (example: DemoExample) => void = () => {};
  @Event onHistory: () => void = () => {};
  @Event onRide: () => void = () => {};
  @Event onMarkdown: () => void = () => {};
  @Event onSources: () => void = () => {};
  @Event onPlayground: () => void = () => {};

  @Builder
  arrow(): void {
    SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(15).fontColor(['#A4AAB3'])
  }

  @Builder
  feature(item: DemoExample): void {
    Button({ type: ButtonType.Normal }) {
      Column() {
        Row() {
          SymbolGlyph(item.icon()).fontSize(28).fontColor([item.color])
          Blank()
          this.arrow()
        }.width('100%').margin({ bottom: 12 })
        Text(item.title).fontSize(17).fontWeight(FontWeight.Medium).fontColor('#171A20')
        Text(item.detail).fontSize(12).fontColor('#656C78').margin({ top: 4 })
      }.width('100%').alignItems(HorizontalAlign.Start)
    }
    .layoutWeight(1)
    .padding(15)
    .backgroundColor('#FFFFFF')
    .borderRadius(18)
    .accessibilityText(item.title + '，' + item.detail)
    .onClick(() => this.onSelect(item))
  }

  @Builder
  exampleRow(item: DemoExample): void {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 14 }) {
        SymbolGlyph(item.icon()).fontSize(23).fontColor([item.color])
        Column({ space: 3 }) {
          Text(item.title).fontSize(16).fontWeight(FontWeight.Medium).fontColor('#171A20')
          Text(item.detail).fontSize(12).fontColor('#656C78')
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        this.arrow()
      }.width('100%')
    }
    .width('100%')
    .padding({ left: 17, right: 15, top: 11, bottom: 11 })
    .backgroundColor('#FFFFFF')
    .borderRadius(0)
    .accessibilityText(item.title + '，' + item.detail)
    .onClick(() => this.onSelect(item))
  }

  build() {
    Scroll() {
      Column() {
        Row() {
          Text('ArkGenie').fontSize(32).fontWeight(FontWeight.Bold).fontColor('#15181D')
          Blank()
          Button({ type: ButtonType.Circle }) {
            SymbolGlyph($r('sys.symbol.clock_arrow_2_circlepath')).fontSize(22).fontColor(['#252932'])
          }
          .width(40).height(40).backgroundColor('#FFFFFF')
          .accessibilityText('历史对话')
          .onClick(() => this.onHistory())
        }
        .width('100%').padding({ left: 4, top: 12, bottom: 22 })
        Button({ type: ButtonType.Normal }) {
          Row() {
            Column({ space: 5 }) {
              Text('A2UI 1.0').fontSize(12).fontWeight(FontWeight.Medium).fontColor('#066F65')
              Text('周末骑行计划').fontSize(21).fontWeight(FontWeight.Bold).fontColor('#14363B')
              Text('调时速，查看分段用时').fontSize(13).fontColor('#345D5A')
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            Image($r('app.media.lake_ride')).width('42%').height(92).objectFit(ImageFit.Contain)
              .accessibilityLevel('no')
            this.arrow()
          }.width('100%')
        }.width('100%').borderRadius(18).backgroundColor('#E0F4F1')
          .padding({ left: 18, right: 12, top: 6, bottom: 6 }).margin({ bottom: 20 })
          .onClick(() => this.onRide())
        Row() {
          Text('Markdown').fontSize(19).fontWeight(FontWeight.Bold).fontColor('#171A20')
          Blank()
          Button('来源问答').fontSize(14).fontColor('#1558BE').backgroundColor(Color.Transparent)
            .height(34).padding({ left: 6, right: 8 }).onClick(() => this.onSources())
          Button('排版调试').fontSize(14).fontColor('#1558BE').backgroundColor(Color.Transparent)
            .height(34).padding({ left: 6, right: 4 }).onClick(() => this.onMarkdown())
        }.width('100%').padding({ left: 4, bottom: 8 })
        Row({ space: 12 }) {
          ForEach(markdown, (item: DemoExample) => {
            this.feature(item)
          }, (item: DemoExample) => item.title)
        }.width('100%').margin({ bottom: 22 })
        Row() {
          Text('生成式 UI').fontSize(19).fontWeight(FontWeight.Bold).fontColor('#171A20')
          Blank()
          Button({ type: ButtonType.Normal }) {
            Row({ space: 5 }) {
              SymbolGlyph($r('sys.symbol.code')).fontSize(16).fontColor(['#1558BE'])
              Text('卡片调试').fontSize(14).fontColor('#1558BE').fontWeight(FontWeight.Medium)
            }
          }
          .height(34).backgroundColor(Color.Transparent).padding({ left: 8, right: 4 })
          .onClick(() => this.onPlayground())
        }.width('100%').padding({ left: 4, bottom: 8 })
        Column() {
          ForEach(cards, (item: DemoExample, index: number) => {
            if (index > 0) {
              Divider().strokeWidth(1).color('#F0F1F4').padding({ left: 54, right: 16 })
            }
            this.exampleRow(item)
          }, (item: DemoExample) => item.title)
        }.width('100%').borderRadius(18).backgroundColor('#FFFFFF').clip(true)
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .padding({ left: 16, right: 16, bottom: 12 })
    }.width('100%').height('100%').align(Alignment.Top).scrollBar(BarState.Off)
  }
}
