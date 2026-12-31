import { A2uiBreakpoint, A2uiTextStyle, A2uiTheme } from './model/A2uiAppearance';
import { A2uiMedia } from './A2uiMedia';
import { A2uiPlayback, A2uiMediaPolicy } from './model/A2uiPlayback';
import { LengthMetrics } from '@kit.ArkUI';
import { A2uiDateTime } from './model/A2uiDateTime';
import { A2uiActionType, A2uiComponentContext } from './model/A2uiMessage';
import { A2uiChoiceField } from './A2uiChoiceField';
import { A2uiOption } from './model/A2uiChoices';
import { A2uiInstance, A2uiLayout } from './model/A2uiLayout';
import { A2uiRendererController } from './A2uiRendererController';

const ICONS: Map<string, Resource> = new Map<string, Resource>([
  ['accountCircle', $r('sys.symbol.person_crop_circle_fill')], ['add', $r('sys.symbol.plus')],
  ['arrowBack', $r('sys.symbol.arrow_left')], ['arrowForward', $r('sys.symbol.arrow_right')],
  ['attachFile', $r('sys.symbol.paperclip')], ['calendarToday', $r('sys.symbol.calendar')],
  ['call', $r('sys.symbol.phone')], ['camera', $r('sys.symbol.camera')],
  ['check', $r('sys.symbol.checkmark')], ['close', $r('sys.symbol.xmark')],
  ['delete', $r('sys.symbol.trash')], ['download', $r('sys.symbol.arrow_down_to_line')],
  ['edit', $r('sys.symbol.square_and_pencil')], ['event', $r('sys.symbol.calendar_badge_clock')],
  ['error', $r('sys.symbol.exclamationmark_circle')], ['fastForward', $r('sys.symbol.fast_forward')],
  ['favorite', $r('sys.symbol.heart_fill')], ['favoriteOff', $r('sys.symbol.heart')],
  ['folder', $r('sys.symbol.folder')], ['help', $r('sys.symbol.questionmark_circle')],
  ['home', $r('sys.symbol.house')], ['info', $r('sys.symbol.info_circle')],
  ['locationOn', $r('sys.symbol.map_badge_local')], ['lock', $r('sys.symbol.lock')],
  ['lockOpen', $r('sys.symbol.lock_open')], ['mail', $r('sys.symbol.envelope')],
  ['menu', $r('sys.symbol.line_3_horizontal')], ['moreVert', $r('sys.symbol.more')],
  ['moreHoriz', $r('sys.symbol.more')], ['notificationsOff', $r('sys.symbol.bell_slash')],
  ['notifications', $r('sys.symbol.bell')], ['pause', $r('sys.symbol.pause')],
  ['payment', $r('sys.symbol.creditcard')], ['person', $r('sys.symbol.person')],
  ['phone', $r('sys.symbol.phone')], ['photo', $r('sys.symbol.picture')],
  ['play', $r('sys.symbol.play')], ['print', $r('sys.symbol.printer')],
  ['refresh', $r('sys.symbol.arrow_clockwise')], ['rewind', $r('sys.symbol.backward_fill')],
  ['search', $r('sys.symbol.magnifyingglass')], ['send', $r('sys.symbol.paperplane')],
  ['settings', $r('sys.symbol.gearshape')], ['share', $r('sys.symbol.share')],
  ['shoppingCart', $r('sys.symbol.cart')], ['skipNext', $r('sys.symbol.forward_end_fill')],
  ['skipPrevious', $r('sys.symbol.backward_end_fill')], ['star', $r('sys.symbol.star_fill')],
  ['starHalf', $r('sys.symbol.star')], ['starOff', $r('sys.symbol.star')],
  ['stop', $r('sys.symbol.square_fill')], ['upload', $r('sys.symbol.arrow_up_to_line')],
  ['visibility', $r('sys.symbol.eye')], ['visibilityOff', $r('sys.symbol.eye_slash')],
  ['volumeDown', $r('sys.symbol.speaker_wave_1')], ['volumeMute', $r('sys.symbol.speaker')],
  ['volumeOff', $r('sys.symbol.speaker_slash')], ['volumeUp', $r('sys.symbol.speaker_wave_3')],
  ['warning', $r('sys.symbol.exclamationmark_triangle')],
  ['map-pin', $r('sys.symbol.map_badge_local')], ['user', $r('sys.symbol.person')],
  ['heart', $r('sys.symbol.heart')], ['clock', $r('sys.symbol.clock')],
  ['arrow-right', $r('sys.symbol.arrow_right')], ['chevron-right', $r('sys.symbol.chevron_right')]
]);

@ComponentV2
struct DateTimeButton {
  @Param theme: A2uiTheme = new A2uiTheme();
  @Require @Param icon: Resource;
  @Require @Param label: string;
  @Event onPick: () => void = () => {};

  build() {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 10 }) {
        SymbolGlyph(this.icon).fontSize(18).fontColor([this.theme.primary])
        Text(this.label).fontSize(15).fontColor(this.theme.foreground).layoutWeight(1)
        SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(14).fontColor([this.theme.disabled])
      }.width('100%')
    }
    .padding(12).width('100%').backgroundColor(this.theme.field).borderRadius(12)
    .accessibilityText(this.label)
    .onClick(() => this.onPick())
  }
}

// TimePickerDialog also displays a date. Use the native inline clock when
// the card only binds a time of day.
@ComponentV2
struct A2uiTimeField {
  @Param theme: A2uiTheme = new A2uiTheme();
  @Require @Param picker: A2uiDateTime;
  @Event onPick: (value: string) => void = () => {};
  @Local private editing: boolean = false;
  private draft: string = '';

  @Monitor('picker')
  reset(): void {
    this.editing = false;
  }

  build() {
    Column({ space: 4 }) {
      if (this.editing) {
        TimePicker({ start: this.picker.start, end: this.picker.end, selected: this.picker.selected })
          .useMilitaryTime(true).loop(false).height(144).width('100%')
          .onChange((value: TimePickerResult) => {
            this.draft = this.picker.encode(new Date(2000, 0, 1, value.hour, value.minute));
          })
        Row({ space: 8 }) {
          Button('取消').layoutWeight(1).fontSize(14).fontColor(this.theme.accent).backgroundColor(this.theme.selected)
            .onClick(() => { this.editing = false; })
          Button('确定').layoutWeight(1).fontSize(14).backgroundColor(this.theme.primary)
            .onClick(() => {
              this.editing = false;
              this.onPick(this.draft);
            })
        }.width('100%')
      } else {
        DateTimeButton({
          theme: this.theme,
          icon: $r('sys.symbol.clock'), label: this.picker.label,
          onPick: () => {
            this.draft = this.picker.encode(this.picker.selected);
            this.editing = true;
          }
        })
      }
    }.width('100%')
  }
}

@ComponentV2
struct CustomLeaf {
  @Require @Param renderer: WrappedBuilder<[A2uiComponentContext]>;
  @Require @Param context: A2uiComponentContext;

  build() {
    Column() {
      this.renderer.builder(this.context)
    }.width('100%')
  }
}

@ComponentV2
export struct A2uiSurfaceView {
  @Require @Param controller: A2uiRendererController;
  @Require @Param surfaceId: string;
  @Param emptyText: string = '暂无生成式内容';
  @Param theme: A2uiTheme = new A2uiTheme();
  @Param textBuilder: WrappedBuilder<[A2uiTextStyle]> | undefined = undefined;
  @Local private widthVp: number = 0;
  @Param embedded: boolean = false;
  @Param enableKeyboardOnFocus: boolean = true;
  @Param allowMedia: A2uiMediaPolicy = () => false;
  @Param playback: A2uiPlayback = new A2uiPlayback();
  @Param mediaReady: boolean = true;
  @Param allowImage: (url: string) => boolean = () => false;
  @BuilderParam markdownBuilder: (content: string) => void = this.defaultMarkdown;
  @Local private generation: number = 0;
  private instanceIds: WeakMap<A2uiInstance, number> = new WeakMap();
  private nextId: number = 0;
  private mounted?: A2uiRendererController;
  private mountedId: string = '';

  aboutToAppear(): void {
    this.mount();
  }

  private mount(): void {
    this.mounted = this.controller;
    this.mountedId = this.surfaceId;
  }

  aboutToDisappear(): void {
    this.unmount();
  }

  private unmount(): void {
    this.mounted?.dismissModal(this.mountedId);
    this.mounted?.cancelSubmit(this.mountedId);
    this.mounted = undefined;
  }

  @Monitor('controller', 'surfaceId')
  changeSurface(): void {
    this.unmount();
    this.mount();
    this.generation++;
  }

  @Computed
  get roots(): A2uiInstance[] {
    const version = this.controller.version;
    return this.controller.roots(this.surfaceId);
  }

  @Computed
  get openContent(): A2uiInstance[] {
    const content = this.controller.modalContent(this.surfaceId);
    return content ? [content] : [];
  }

  // Adapted from AGenUI ModalComponent (Apache-2.0) with ArkUI's cover lifecycle.
  @LocalBuilder
  dialog(): void {
    Stack() {
      Column().width('100%').height('100%').backgroundColor('#80000000')
        .onClick(() => this.controller.dismissModal(this.surfaceId))
      Column({ space: 8 }) {
        Row() {
          Blank()
          Button({ type: ButtonType.Circle }) {
            SymbolGlyph($r('sys.symbol.xmark')).fontSize(14).fontColor([this.theme.secondary])
          }
          .width(34).height(34).backgroundColor(this.theme.field).accessibilityText('关闭弹窗')
          .onClick(() => this.controller.dismissModal(this.surfaceId))
        }.width('100%')
        Scroll() {
          Column() {
            ForEach(this.openContent, (content: A2uiInstance) => {
              this.renderNode(content)
            }, (content: A2uiInstance) => this.childKey(content))
          }.width('100%').alignItems(HorizontalAlign.Start)
          .enabled(!this.controller.isSubmitting(this.surfaceId))
        }.width('100%').constraintSize({ maxHeight: '82%' }).scrollBar(BarState.Auto)
      }
      .width('90%').constraintSize({ maxWidth: 460, maxHeight: '88%' })
      .padding({ left: 20, right: 20, top: 14, bottom: 22 })
      .backgroundColor(this.theme.background).borderRadius(24)
    }.width('100%').height('100%')
  }

  @Builder
  defaultMarkdown(content: string): void {
    Text(content).fontSize(15).width('100%')
  }

  build() {
    if (this.roots.length === 0) {
      Text(this.emptyText).fontColor(this.theme.disabled).fontSize(14).padding(12)
    } else if (this.embedded) {
      this.content()
    } else {
      Scroll() {
        this.content()
      }
      .width('100%')
      .layoutWeight(1)
      .padding(12)
    }
  }

  @Computed
  get syncUnavailable(): boolean {
    const version = this.controller.version;
    return this.controller.surface(this.surfaceId)?.sendDataModel === true && !this.controller.canSync(this.surfaceId);
  }

  @Builder
  content(): void {
    Column({ space: 10 }) {
      if (this.syncUnavailable) {
        Text('仅本机预览，未开启完整数据同步').fontSize(12).fontColor(this.theme.secondary).width('100%')
      }
      ForEach(this.roots, (item: A2uiInstance) => {
        this.renderNode(item)
      }, (item: A2uiInstance) => this.generation + ':' + this.childKey(item))
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .onAreaChange((_old: Area, next: Area) => {
      const width = Math.round(Number(next.width));
      if (width > 0 && this.widthVp !== width) { this.widthVp = width; }
    })
    .enabled(!this.controller.pending(this.surfaceId) && !this.controller.isSubmitting(this.surfaceId))
    .bindContentCover(this.openContent.length > 0, this.dialog(), {
      modalTransition: ModalTransition.NONE,
      backgroundColor: Color.Transparent,
      onWillDismiss: (action: DismissContentCoverAction) => {
        this.controller.dismissModal(this.surfaceId);
        action.dismiss();
      }
    })
  }

  private stacked(item: A2uiInstance): boolean {
    const controls = item.node.type === 'buttonGroup' || item.children.some((child: A2uiInstance) =>
      ['button', 'input', 'dateTime', 'slider', 'choicePicker', 'tabs'].includes(child.node.type));
    const panels = item.children.every((child: A2uiInstance) => ['column', 'card'].includes(child.node.type)) &&
      item.children.some((child: A2uiInstance) => child.node.type === 'card' ||
        child.children.some((part: A2uiInstance) => ['dateTime', 'input', 'slider', 'choicePicker', 'card'].includes(part.node.type)));
    return A2uiBreakpoint.stack(this.widthVp, item.children.length, controls, panels);
  }

  private textStyle(item: A2uiInstance, button: boolean): A2uiTextStyle {
    const label = button && item.children.length ? item.children[0] : item;
    const text = button && !item.children.length ? this.text(item, 'text', this.text(item, 'label', '操作')) :
      this.label(label);
    const align = this.textAlign(label);
    return {
      text, button, size: Math.max(10, label.node.style?.fontSize ?? this.boundedValue(label, 'fontSize', 15, 40)),
      color: label.node.style?.color ?? (button ? this.buttonInk(item) :
        this.text(label, 'color', this.theme.foreground)),
      bold: label.node.style?.bold === true || this.prop(label, 'bold') === true,
      align: button || align === TextAlign.Center ? 'center' : (align === TextAlign.End ? 'end' : 'start')
    };
  }

  private formatted(item: A2uiInstance, button: boolean): boolean {
    if (!this.controller.catalog.formatText || !this.textBuilder) { return false; }
    const text = button && !item.children.length ? this.text(item, 'text', this.text(item, 'label')) :
      this.label(button ? item.children[0] : item);
    return /[*_`~\[]|^\s*(?:#{1,6}|[*+-]|\d+[.)])\s/m.test(text);
  }

  @Builder
  richLabel(item: A2uiInstance, button: boolean): void {
    ForEach([this.textStyle(item, button)], (style: A2uiTextStyle) => {
      if (this.textBuilder) { this.textBuilder.builder(style) }
    }, (style: A2uiTextStyle) => JSON.stringify(style))
  }

  @Builder
  renderNode(item: A2uiInstance, triggerFor?: A2uiInstance): void {
    if (item.node.type === 'pending') {
      Text('正在加载…').fontSize(13).fontColor(this.theme.secondary)
        .padding(10).width('100%').backgroundColor(this.theme.field).borderRadius(10)
    } else if (item.node.type === 'modal') {
      if (item.children.length === 2 && !item.sharedTrigger) {
        if (item.children[0].node.type === 'button') {
          this.renderNode(item.children[0], item)
        } else {
          Column() {
            this.renderNode(item.children[0])
          }.width('100%').onClick(() => {
            this.controller.openModal(this.surfaceId, item.node.id, item.scope);
          })
        }
      }
    } else if (item.node.type === 'markdown') {
      ForEach([this.label(item)], (content: string) => {
        this.markdownBuilder(content)
      }, (content: string) => content)
    } else if (item.node.type === 'icon') {
      Row() {
        SymbolGlyph(ICONS.get(this.text(item, 'name')) ?? $r('sys.symbol.questionmark_circle'))
          .fontSize(item.node.style?.fontSize ?? this.boundedValue(item, 'fontSize', 18, 40))
          .fontColor([item.node.style?.color ?? this.text(item, 'color', this.theme.foreground)])
      }
      .justifyContent(FlexAlign.Center)
      .accessibilityText(this.accessLabel(item, this.text(item, 'name'))).accessibilityLevel(this.accessLevel(item))
      .padding(item.node.style?.padding ?? 0)
      .backgroundColor(item.node.style?.background ?? Color.Transparent)
      .borderRadius(item.node.style?.radius ?? 0)
      .width('100%')
    } else if (item.node.type === 'text' && this.formatted(item, false)) {
      Column() { this.richLabel(item, false) }
        .accessibilityGroup(this.accessLabel(item, '') !== '')
        .accessibilityText(this.accessLabel(item, ''))
        .accessibilityLevel(this.accessLevel(item))
        .padding(item.node.style?.padding ?? 0)
        .backgroundColor(item.node.style?.background ?? Color.Transparent)
        .borderRadius(item.node.style?.radius ?? 0).width('100%')
    } else if (item.node.type === 'text') {
      Text(this.label(item))
        .accessibilityText(this.accessLabel(item, this.label(item))).accessibilityLevel(this.accessLevel(item))
        .fontSize(Math.max(10, item.node.style?.fontSize ?? this.boundedValue(item, 'fontSize', 15, 40)))
        .fontColor(item.node.style?.color ?? this.text(item, 'color', this.theme.foreground))
        .fontWeight(item.node.style?.bold || this.prop(item, 'bold') === true ? FontWeight.Bold : FontWeight.Normal)
        .textAlign(this.textAlign(item))
        .padding(item.node.style?.padding ?? 0)
        .backgroundColor(item.node.style?.background ?? Color.Transparent)
        .borderRadius(item.node.style?.radius ?? 0)
        .width('100%')
    } else if (item.node.type === 'button') {
      Button({ type: ButtonType.Normal }) {
        if (this.controller.isSubmitting(this.surfaceId, item.node.id, item.scope)) {
          Row({ space: 8 }) {
            LoadingProgress().width(18).height(18).color(Color.White)
            Text('提交中…').fontColor(Color.White).fontSize(15)
          }
        } else if (this.controller.submitError(this.surfaceId, item.node.id, item.scope)) {
          Text('重新提交').fontColor(item.children[0]?.node.style?.color ?? this.buttonInk(item)).fontSize(15)
        } else if (item.children.length > 0 && item.children[0].node.type !== 'text') {
          this.renderNode(item.children[0])
        } else if (this.formatted(item, true)) {
          this.richLabel(item, true)
        } else {
          Text(item.children.length ? this.label(item.children[0]) :
            this.text(item, 'text', this.text(item, 'label', '操作')))
            .fontColor(item.children[0]?.node.style?.color ?? this.buttonInk(item))
            .fontSize(Math.max(10, item.children[0]?.node.style?.fontSize ?? 15))
            .fontWeight(FontWeight.Medium)
            .textAlign(TextAlign.Center)
            .maxLines(2)
        }
      }
      .padding(item.node.style?.padding ?? 12)
      .width('100%')
      .borderRadius(item.node.style?.radius ?? 14)
      .backgroundColor(item.node.style?.background ?? this.buttonFill(item))
      .accessibilityText(this.accessLabel(item, item.children[0] ? this.label(item.children[0]) :
        this.text(item, 'text', this.text(item, 'label', '操作'))))
      .accessibilityLevel(this.accessLevel(item))
      .enabled(this.controller.buttonEnabled(this.surfaceId, item.node.id, item.scope))
      .onClick(() => {
        const modal = triggerFor?.node.id ?? item.opensModal;
        if (modal) {
          this.controller.openModal(this.surfaceId, modal, item.scope);
        } else {
          this.controller.press(this.surfaceId, item.node.id, item.scope);
        }
      })
      if (this.controller.submitError(this.surfaceId, item.node.id, item.scope)) {
        Text(this.controller.submitError(this.surfaceId, item.node.id, item.scope))
          .fontSize(13).fontColor(this.theme.danger).width('100%')
      }
      this.validationHint(item)
    } else if (item.node.type === 'grid') {
      this.grid(item)
    } else if (item.node.type === 'buttonGroup' || item.node.type === 'row') {
      Flex({ direction: this.stacked(item) ? FlexDirection.Column : FlexDirection.Row,
        alignItems: this.vertical(item) === VerticalAlign.Top ? ItemAlign.Start :
          (this.vertical(item) === VerticalAlign.Bottom ? ItemAlign.End : ItemAlign.Center),
        justifyContent: this.justify(item),
        space: { main: LengthMetrics.vp(item.node.style?.gap ?? this.boundedValue(item, 'gap', 8, 48)) } }) {
        ForEach(item.children, (child: A2uiInstance) => {
          Column() {
            this.renderNode(child)
          }
          .width(this.stacked(item) ? '100%' : undefined)
          .layoutWeight(this.stacked(item) ? 0 : this.weight(child))
        }, (child: A2uiInstance) => this.childKey(child))
      }
      .width('100%')
      .padding(item.node.style?.padding ?? 0)
      .backgroundColor(item.node.style?.background ?? Color.Transparent)
      .borderRadius(item.node.style?.radius ?? 0)
    } else if (item.node.type === 'column' || item.node.type === 'card' || item.node.type === 'confirm') {
      Column({ space: item.node.style?.gap ?? 8 }) {
        if (item.node.type !== 'column') {
          if (this.text(item, 'title').length > 0) {
            Text(this.text(item, 'title')).fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.theme.foreground)
          }
          if (this.text(item, 'subtitle', this.text(item, 'message')).length > 0) {
            Text(this.text(item, 'subtitle', this.text(item, 'message'))).fontSize(13).fontColor(this.theme.secondary)
          }
        }
        this.renderChildren(item)
        if (item.node.type === 'confirm') {
          Row({ space: 8 }) {
            Button(this.text(item, 'cancelText', '取消'))
              .onClick(() => this.controller.emitAction({
                type: A2uiActionType.REJECT, surfaceId: this.surfaceId, componentId: item.node.id, name: 'cancel'
              }))
            Button(this.text(item, 'confirmText', '确认'))
              .onClick(() => this.controller.emitAction({
                type: A2uiActionType.CONFIRM, surfaceId: this.surfaceId, componentId: item.node.id, name: 'confirm'
              }))
          }
        }
      }
      .width('100%')
      .alignItems(this.horizontal(item))
      .padding(item.node.style?.padding ?? (item.node.type === 'column' ||
        (item.node.style && !this.controller.catalog.profile.modern) ? 0 : 14))
      .backgroundColor(item.node.style?.background ?? (item.node.type === 'column' ? Color.Transparent : this.theme.card))
      .borderRadius(item.node.style?.radius ?? (item.node.type === 'column' ? 0 : 12))
    } else if (item.node.type === 'input' || item.node.type === 'checkbox' || item.node.type === 'slider') {
      this.input(item)
      this.validationHint(item)
    } else if (item.node.type === 'tabs' || item.node.type === 'choicePicker') {
      this.options(item)
      this.validationHint(item)
    } else if (item.node.type === 'table' && item.node.table) {
      this.dataTable(item.node.table)
    } else if (item.node.type === 'list') {
      if (this.text(item, 'direction') === 'horizontal') {
        Scroll() {
          Row({ space: item.node.style?.gap ?? 8 }) {
            ForEach(item.children, (child: A2uiInstance) => {
              Column() { this.renderNode(child) }.width(200)
            }, (child: A2uiInstance) => this.childKey(child))
          }
          .alignItems(VerticalAlign.Top)
        }
        .scrollable(ScrollDirection.Horizontal)
        .width('100%')
      } else {
        Column({ space: item.node.style?.gap ?? 6 }) {
          this.renderChildren(item)
          ForEach(this.list(item), (value: string) => {
            Text(value).padding(8)
          }, (value: string, index: number) => index + ':' + value)
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
      }
    } else if (item.node.type === 'divider') {
      if (this.text(item, 'axis') === 'vertical') {
        Divider().vertical(true).height(24).color(item.node.style?.background ?? this.theme.border)
      } else {
        Divider().strokeWidth(1).color(item.node.style?.background ?? this.theme.border).width('100%')
      }
    } else if (item.node.type === 'progress') {
      Progress({ value: this.boundedValue(item, 'value', 0, 100), total: 100 }).width('100%')
      if (this.text(item, 'label').length > 0) {
        Text(this.text(item, 'label')).fontSize(12).fontColor(this.theme.secondary)
      }
    } else if (item.node.type === 'badge') {
      Text(this.text(item, 'text')).fontSize(12).fontColor('#FFFFFF')
        .padding({ left: 8, right: 8, top: 3, bottom: 3 })
        .backgroundColor(this.text(item, 'color', this.theme.primary)).borderRadius(10)
    } else if (item.node.type === 'video' || item.node.type === 'audioPlayer') {
      A2uiMedia({
        url: this.text(item, 'url'), description: this.text(item, 'description'), video: item.node.type === 'video',
        allowMedia: this.allowMedia, playback: this.playback, ready: this.mediaReady, theme: this.theme,
        poster: this.mediaReady && this.canLoad(item, 'posterUrl') ? this.text(item, 'posterUrl') : ''
      })
    } else if (item.node.type === 'image') {
      if (this.canLoad(item)) {
        Image(this.text(item, 'src'))
          .width(this.imageSize(item, true)).height(this.imageSize(item, false))
          .objectFit(this.imageFit(item)).borderRadius(item.node.style?.imageVariant === 'avatar' ? 24 : 8)
          .accessibilityText(this.accessLabel(item, this.text(item, 'alt')))
          .accessibilityLevel(this.accessLevel(item))
      } else {
        Text(this.text(item, 'alt') || '图片').fontColor(this.theme.secondary).fontSize(12)
      }
    } else if (item.node.type === 'spacer') {
      Blank().height(this.boundedValue(item, 'height', 8, 128))
    } else if (item.node.type === 'dateTime') {
      Column({ space: 8 }) {
        if (this.text(item, 'label')) {
          Text(this.text(item, 'label')).fontSize(14).fontColor(this.theme.secondary)
        }
        if (item.node.props.get('enableDate') === true) {
          DateTimeButton({
            theme: this.theme,
            icon: $r('sys.symbol.calendar'), label: this.picker(item).label,
            onPick: () => this.openDatePicker(item)
          })
        } else {
          A2uiTimeField({
            theme: this.theme,
            picker: this.picker(item),
            onPick: (value: string) => {
              this.controller.changeValue(this.surfaceId, item.node.id, value, item.scope);
            }
          })
        }
        this.validationHint(item)
      }.width('100%').alignItems(HorizontalAlign.Start)
    } else if (item.node.type === 'datePicker') {
      Text(this.text(item, 'value', '选择日期')).padding(10)
        .onClick(() => this.controller.emitAction({
          type: A2uiActionType.CHANGE, surfaceId: this.surfaceId, componentId: item.node.id, name: 'date'
        }))
    } else if (this.controller.catalog.getBuilder(item.node.type)?.builder) {
      ForEach([this.customProps(item)], (context: A2uiComponentContext) => {
        CustomLeaf({
          renderer: this.controller.catalog.getBuilder(item.node.type)?.builder as WrappedBuilder<[A2uiComponentContext]>,
          context: context
        })
      }, (context: A2uiComponentContext) => JSON.stringify(context))
    } else {
      Text('不支持的组件 ' + item.node.type).fontSize(12).fontColor(this.theme.disabled)
    }
  }

  // A2UI Explorer custom-grid.ts: a bounded 2x2 grid. Base the breakpoint
  // on available card width so a narrow bubble stays usable on a tablet.
  @Builder
  grid(item: A2uiInstance): void {
    Column({ space: 10 }) {
      if (this.text(item, 'title')) {
        Text(this.text(item, 'title')).fontSize(18).fontWeight(FontWeight.Bold).fontColor(this.theme.foreground)
      }
      if (this.text(item, 'description')) {
        Text(this.text(item, 'description')).fontSize(14).fontColor(this.theme.secondary)
      }
      GridRow({
        columns: { xs: 1, sm: 2 },
        breakpoints: { value: ['440vp'], reference: BreakpointsReference.ComponentSize },
        gutter: { x: 10, y: 10 }
      }) {
        ForEach(item.children, (child: A2uiInstance) => {
          GridCol() {
            Column({ space: 6 }) { this.renderNode(child) }
              .width('100%').padding(14).alignItems(HorizontalAlign.Start)
              .borderRadius(14).backgroundColor(this.theme.card)
          }
        }, (child: A2uiInstance) => this.childKey(child))
      }.width('100%')
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  renderChildren(item: A2uiInstance): void {
    ForEach(item.children, (child: A2uiInstance) => {
      this.renderNode(child)
    }, (child: A2uiInstance) => this.childKey(child))
  }

  @Builder
  validationHint(item: A2uiInstance): void {
    if (item.node.checks && this.errorMessage(item)) {
      Text(this.errorMessage(item))
        .fontColor(this.theme.danger).fontSize(13).width('100%')
    }
  }

  private picker(item: A2uiInstance): A2uiDateTime {
    const version = this.controller.version;
    return this.controller.picker(this.surfaceId, item.node.id, item.scope) ?? new A2uiDateTime(false, true);
  }

  private openDatePicker(item: A2uiInstance): void {
    const controller = this.controller;
    const id = this.surfaceId;
    const picker = controller.picker(id, item.node.id, item.scope);
    if (!picker) { return; }
    const version = controller.version;
    const apply = (value: Date): void => {
      if (this.controller !== controller || id !== this.surfaceId || version !== controller.version) { return; }
      const bounded = value < picker.start ? picker.start : (value > picker.end ? picker.end : value);
      controller.changeValue(id, item.node.id, picker.encode(bounded), item.scope);
    };
    this.getUIContext().showDatePickerDialog({
      start: picker.start, end: picker.end, selected: picker.selected, useMilitaryTime: true,
      showTime: picker.time, onDateAccept: apply
    });
  }

  private errorMessage(item: A2uiInstance): string {
    const version = this.controller.version;
    return this.controller.validationError(this.surfaceId, item.node.id, item.scope, true);
  }

  private updateInput(item: A2uiInstance, value: boolean | string | number): void {
    // 控件重建时会回调绑定值，避免把恢复状态当作用户编辑。
    if (this.prop(item, 'value') !== value) {
      this.controller.changeValue(this.surfaceId, item.node.id, value, item.scope);
    }
  }

  @Builder
  input(item: A2uiInstance): void {
    if (item.node.type === 'checkbox') {
      Row({ space: 6 }) {
        Checkbox().select(this.prop(item, 'value') === true)
          .selectedColor(this.theme.primary)
          .accessibilityText(this.accessLabel(item, this.text(item, 'label'))).accessibilityLevel(this.accessLevel(item))
          .onChange((value: boolean) => { this.updateInput(item, value); })
        Text(this.text(item, 'label')).fontSize(15).fontColor(this.theme.foreground).layoutWeight(1)
          .onClick(() => {
            this.updateInput(item, this.prop(item, 'value') !== true);
          })
      }.width('100%').constraintSize({ minHeight: 36 })
    } else {
      Column({ space: 8 }) {
        if (item.node.type === 'slider' && (item.node.extension || this.controller.catalog.profile.modern)) {
          Row({ space: 10 }) {
            Text(this.text(item, 'label', '数值')).fontSize(15).fontWeight(FontWeight.Medium)
              .fontColor(this.theme.foreground).layoutWeight(1)
            Text(this.text(item, 'value', this.text(item, 'min', '0')))
              .fontSize(17).fontWeight(FontWeight.Bold).fontColor(this.theme.accent)
          }.width('100%')
        } else if (this.text(item, 'label').length > 0) {
          Text(this.text(item, 'label')).fontSize(14).fontColor(this.theme.secondary)
        }
        if (item.node.type === 'input' && this.prop(item, 'multiline') === true) {
          TextArea({ text: this.text(item, 'value'), placeholder: this.text(item, 'placeholder') })
            .width('100%').constraintSize({ minHeight: 88, maxHeight: 260 }).padding(12)
            .enableKeyboardOnFocus(this.enableKeyboardOnFocus)
            .fontSize(15).fontColor(this.theme.foreground).placeholderColor(this.theme.disabled)
            .accessibilityText(this.accessLabel(item, this.text(item, 'label'))).accessibilityLevel(this.accessLevel(item))
            .borderRadius(12).backgroundColor(this.theme.field)
            .onChange((value: string) => { this.updateInput(item, value); })
        } else if (item.node.type === 'input') {
          TextInput({ text: this.text(item, 'value'), placeholder: this.text(item, 'placeholder') })
            .width('100%').constraintSize({ minHeight: 44 }).padding({ left: 12, right: 12 })
            .enableKeyboardOnFocus(this.enableKeyboardOnFocus)
            .fontSize(15).fontColor(this.theme.foreground).placeholderColor(this.theme.disabled)
            .accessibilityText(this.accessLabel(item, this.text(item, 'label'))).accessibilityLevel(this.accessLevel(item))
            .borderRadius(12).backgroundColor(this.theme.field)
            .type(this.prop(item, 'obscured') === true ? InputType.Password :
              (this.prop(item, 'numeric') === true ? InputType.Number : InputType.Normal))
            .onChange((value: string) => { this.updateInput(item, value); })
        } else {
          Slider({
            value: this.number(item, 'value', this.number(item, 'min', 0)),
            min: this.number(item, 'min', 0),
            max: this.number(item, 'max', 100),
            step: this.sliderStep(item)
          }).width('100%').selectedColor(this.theme.primary).trackColor(this.theme.border)
            .accessibilityText(this.accessLabel(item, this.text(item, 'label'))).accessibilityLevel(this.accessLevel(item))
            .onChange((value: number) => { this.updateInput(item, this.sliderValue(item, value)); })
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  dataTable(rows: string[][]): void {
    Scroll() {
      Column() {
        ForEach(rows, (row: string[], index: number) => {
          Row() {
            ForEach(row, (cell: string) => {
              Text(cell)
                .fontSize(14).fontColor(this.theme.foreground).fontWeight(index === 0 ? FontWeight.Medium : FontWeight.Normal)
                .layoutWeight(1).padding({ left: 12, right: 12, top: 10, bottom: 10 })
            }, (_cell: string, column: number) => String(column))
          }
          .width('100%')
          .backgroundColor(index === 0 ? this.theme.field : (index % 2 === 0 ? this.theme.card : this.theme.background))
        }, (_row: string[], index: number) => String(index))
      }.width(rows.length === 0 || rows[0].length <= 3 ? '100%' : 112 * rows[0].length)
    }
    .width('100%')
    .align(Alignment.Start)
    .scrollable(ScrollDirection.Horizontal)
    .borderRadius(12)
    .clip(true)
  }

  @Builder
  options(item: A2uiInstance): void {
    Column({ space: 8 }) {
      if (this.text(item, 'label')) {
        Text(this.text(item, 'label')).fontSize(14).fontColor(this.theme.secondary)
      }
      if (item.node.type === 'choicePicker') {
        A2uiChoiceField({ controller: this.controller, surfaceId: this.surfaceId, item, theme: this.theme,
          enableKeyboardOnFocus: this.enableKeyboardOnFocus })
          .accessibilityLevel(this.accessLevel(item))
      } else if (this.widthVp >= 300 && (item.node.options?.length ?? 0) <= 3) {
        Row() {
          ForEach(item.node.options ?? [], (option: A2uiOption, index: number) => {
            Button(this.optionLabel(item, option), { type: ButtonType.Normal })
              .layoutWeight(1).padding({ left: 4, right: 4 }).height(36)
              .fontSize(14).fontWeight(this.selected(item, option) ? FontWeight.Medium : FontWeight.Normal)
              .fontColor(this.selected(item, option) ? this.theme.foreground : this.theme.secondary)
              .backgroundColor(this.selected(item, option) ? this.theme.background : Color.Transparent)
              .borderRadius(10)
              .accessibilityText(this.optionLabel(item, option) + (this.selected(item, option) ? '，已选中' : ''))
              .onClick(() => { this.controller.selectOption(this.surfaceId, item.node.id, index, item.scope); })
          }, (option: A2uiOption) => option.value)
        }.width('100%').padding(3).borderRadius(12).backgroundColor(this.theme.field)
      } else {
        Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(8), cross: LengthMetrics.vp(8) } }) {
          ForEach(item.node.options ?? [], (option: A2uiOption, index: number) => {
            Button(this.optionLabel(item, option), { type: ButtonType.Normal })
              .fontSize(14).height(38).padding({ left: 14, right: 14 })
              .fontColor(this.selected(item, option) ? this.theme.accent : this.theme.secondary)
              .backgroundColor(this.selected(item, option) ? this.theme.selected : this.theme.field)
              .border({ width: 1, color: this.selected(item, option) ? this.theme.accent : Color.Transparent, radius: 12 })
              .accessibilityText(this.optionLabel(item, option) + (this.selected(item, option) ? '，已选中' : ''))
              .onClick(() => { this.controller.selectOption(this.surfaceId, item.node.id, index, item.scope); })
          }, (option: A2uiOption) => option.value)
        }.width('100%')
      }
      if (item.node.type === 'tabs') {
        ForEach(item.children, (child: A2uiInstance) => {
          if (this.selectedTab(item) === child.node.id) {
            this.renderNode(child)
          }
        }, (child: A2uiInstance) => this.childKey(child))
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }

  private optionLabel(item: A2uiInstance, option: A2uiOption): string {
    const version = this.controller.version;
    return this.controller.optionLabel(this.surfaceId, option, item.scope);
  }

  private selectedTab(item: A2uiInstance): string {
    const index = this.number(item, 'value', 0);
    return item.node.options?.[index]?.value ?? item.node.options?.[0]?.value ?? '';
  }

  private selected(item: A2uiInstance, option: A2uiOption): boolean {
    return this.selectedTab(item) === option.value;
  }

  private customProps(item: A2uiInstance): A2uiComponentContext {
    const version = this.controller.version;
    const context = this.controller.componentContext(this.surfaceId, item);
    context.theme = this.theme;
    return context;
  }

  private childKey(item: A2uiInstance): string {
    let id = this.instanceIds.get(item);
    if (id === undefined) {
      id = ++this.nextId;
      this.instanceIds.set(item, id);
    }
    return String(id);
  }

  private prop(item: A2uiInstance, key: string): Object | undefined {
    const version = this.controller.version;
    return this.controller.resolve(this.surfaceId, item.node.id, key, item.scope);
  }

  private text(item: A2uiInstance, key: string, fallback: string = ''): string {
    const value = this.prop(item, key);
    return typeof value === 'string' || typeof value === 'number' || typeof value === 'boolean' ? String(value) : fallback;
  }

  private label(item: A2uiInstance): string {
    return this.text(item, 'text', this.text(item, 'content'));
  }

  private sliderStep(item: A2uiInstance): number {
    const count = this.number(item, 'steps', 0);
    const range = this.number(item, 'max', 100) - this.number(item, 'min', 0);
    return count ? range / count : Math.min(1, range / 100);
  }

  private sliderValue(item: A2uiInstance, value: number): number {
    if (!this.number(item, 'steps', 0)) { return value; }
    const min = this.number(item, 'min', 0);
    const step = this.sliderStep(item);
    return Math.min(this.number(item, 'max', 100), min + Math.round((value - min) / step) * step);
  }

  private number(item: A2uiInstance, key: string, fallback: number): number {
    const value = this.prop(item, key);
    const parsed = typeof value === 'string' || typeof value === 'number' ? Number(value) : NaN;
    return Number.isFinite(parsed) ? parsed : fallback;
  }

  private boundedValue(item: A2uiInstance, key: string, fallback: number, max: number): number {
    return Math.min(max, Math.max(0, this.number(item, key, fallback)));
  }

  private list(item: A2uiInstance): string[] {
    const values = this.prop(item, 'items');
    if (!Array.isArray(values)) { return []; }
    return (values as Object[]).slice(0, 128).filter((v: Object) =>
      typeof v === 'string' || typeof v === 'number' || typeof v === 'boolean').map((v: Object) => String(v));
  }

  private canLoad(item: A2uiInstance, property: string = 'src'): boolean {
    const url = this.text(item, property);
    if (!/^https:\/\/[^/?#\s\\@]+(?:[/?#][^\s\\]*)?$/i.test(url)) { return false; }
    try { return this.allowImage(url) === true; }
    catch (_) { return false; }
  }

  private accessValue(item: A2uiInstance, value: Object | undefined): Object | undefined {
    const revision = this.controller.version;
    const surface = this.controller.surface(this.surfaceId);
    return surface && value !== undefined ? A2uiLayout.resolve(value, surface.data, item.scope) : undefined;
  }

  private accessLabel(item: A2uiInstance, fallback: string): string {
    const label = this.accessValue(item, item.node.style?.accessibilityLabel);
    const description = this.accessValue(item, item.node.style?.accessibilityDescription);
    const title = typeof label === 'string' && label ? label : fallback;
    return typeof description === 'string' && description ? (title ? title + '，' + description : description) : title;
  }

  private accessLevel(item: A2uiInstance): string {
    return this.accessValue(item, item.node.style?.accessibilityHidden) === true ? 'no' : 'auto';
  }

  private imageSize(item: A2uiInstance, width: boolean): Length {
    const variant = item.node.style?.imageVariant;
    if (variant === 'icon') { return 24; }
    if (variant === 'avatar') { return 48; }
    if (variant === 'header' || variant === 'largeFeature') { return width ? '100%' : 180; }
    if (variant === 'mediumFeature') { return width ? 160 : 120; }
    return this.boundedValue(item, width ? 'width' : 'height', width ? 120 : 80, 320);
  }

  private imageFit(item: A2uiInstance): ImageFit {
    const fit = item.node.style?.imageFit;
    if (fit === 'fill') { return ImageFit.Fill; }
    if (fit === 'none') { return ImageFit.None; }
    if (fit === 'scaleDown') { return ImageFit.ScaleDown; }
    if (fit === 'cover' || (!fit && item.node.style?.imageVariant === 'avatar')) { return ImageFit.Cover; }
    return ImageFit.Contain;
  }

  private buttonInk(item: A2uiInstance): string {
    if (item.node.style?.color) { return item.node.style.color; }
    if (!this.controller.catalog.profile.modern || this.text(item, 'variant') === 'primary' ||
      this.controller.isSubmitting(this.surfaceId, item.node.id, item.scope)) { return '#FFFFFF'; }
    return this.theme.accent;
  }

  private buttonFill(item: A2uiInstance): ResourceColor {
    if (!this.controller.catalog.profile.modern || this.text(item, 'variant') === 'primary' ||
      this.controller.isSubmitting(this.surfaceId, item.node.id, item.scope)) { return this.theme.primary; }
    return this.text(item, 'variant') === 'borderless' ? Color.Transparent : this.theme.selected;
  }

  private weight(item: A2uiInstance): number {
    if (item.node.type === 'icon' || item.node.type === 'divider') { return 0.16; }
    return Math.max(0.1, item.node.style?.weight ?? 1);
  }

  private textAlign(item: A2uiInstance): TextAlign {
    const align = item.node.style?.textAlign;
    if (align === 'right' || align === 'trailing' || align === 'end') { return TextAlign.End; }
    return align === 'center' ? TextAlign.Center : TextAlign.Start;
  }

  private horizontal(item: A2uiInstance): HorizontalAlign {
    const align = item.node.style?.align;
    if (align === 'end' || align === 'trailing') { return HorizontalAlign.End; }
    return align === 'center' ? HorizontalAlign.Center : HorizontalAlign.Start;
  }

  private vertical(item: A2uiInstance): VerticalAlign {
    const align = item.node.style?.align;
    if (align === 'start') { return VerticalAlign.Top; }
    return align === 'end' ? VerticalAlign.Bottom : VerticalAlign.Center;
  }

  private justify(item: A2uiInstance): FlexAlign {
    const justify = item.node.style?.justify;
    if (justify === 'center') { return FlexAlign.Center; }
    if (justify === 'end') { return FlexAlign.End; }
    if (justify === 'spaceAround') { return FlexAlign.SpaceAround; }
    if (justify === 'spaceEvenly') { return FlexAlign.SpaceEvenly; }
    return justify === 'spaceBetween' || justify === 'space-between' ? FlexAlign.SpaceBetween : FlexAlign.Start;
  }
}
