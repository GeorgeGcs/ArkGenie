import { A2uiMedia } from './A2uiMedia';
import { A2uiPlayback, A2uiMediaPolicy } from './model/A2uiPlayback';
import { LengthMetrics } from '@kit.ArkUI';
import { A2uiDateTime } from './model/A2uiDateTime';
import { A2uiActionType, A2uiComponentContext } from './model/A2uiMessage';
import { A2uiChoices, A2uiOption } from './model/A2uiChoices';
import { A2uiInstance } from './model/A2uiLayout';
import { A2uiRendererController } from './A2uiRendererController';

const ICONS: Map<string, Resource> = new Map<string, Resource>([
  ['check', $r('sys.symbol.checkmark')], ['info', $r('sys.symbol.info_circle')],
  ['send', $r('sys.symbol.paperplane')], ['map-pin', $r('sys.symbol.map_badge_local')],
  ['user', $r('sys.symbol.person')], ['star', $r('sys.symbol.star')], ['heart', $r('sys.symbol.heart')],
  ['calendarToday', $r('sys.symbol.calendar')],
  ['favorite', $r('sys.symbol.heart')], ['clock', $r('sys.symbol.clock')],
  ['arrow-right', $r('sys.symbol.arrow_right')], ['chevron-right', $r('sys.symbol.chevron_right')]
]);

@ComponentV2
struct DateTimeButton {
  @Require @Param icon: Resource;
  @Require @Param label: string;
  @Event onPick: () => void = () => {};

  build() {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 10 }) {
        SymbolGlyph(this.icon).fontSize(18).fontColor(['#1765E9'])
        Text(this.label).fontSize(15).fontColor('#181C23').layoutWeight(1)
        SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(14).fontColor(['#838B99'])
      }.width('100%')
    }
    .padding(12).width('100%').backgroundColor('#F3F5F8').borderRadius(12)
    .accessibilityText(this.label)
    .onClick(() => this.onPick())
  }
}

// TimePickerDialog also displays a date. Use the native inline clock when
// the card only binds a time of day.
@ComponentV2
struct A2uiTimeField {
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
          Button('取消').layoutWeight(1).fontSize(14).fontColor('#225ABE').backgroundColor('#EDF4FF')
            .onClick(() => { this.editing = false; })
          Button('确定').layoutWeight(1).fontSize(14).backgroundColor('#225ABE')
            .onClick(() => {
              this.editing = false;
              this.onPick(this.draft);
            })
        }.width('100%')
      } else {
        DateTimeButton({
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
  @Param embedded: boolean = false;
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
            SymbolGlyph($r('sys.symbol.xmark')).fontSize(14).fontColor(['#454C57'])
          }
          .width(34).height(34).backgroundColor('#F1F3F6').accessibilityText('关闭弹窗')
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
      .backgroundColor(Color.White).borderRadius(24)
    }.width('100%').height('100%')
  }

  @Builder
  defaultMarkdown(content: string): void {
    Text(content).fontSize(15).width('100%')
  }

  build() {
    if (this.roots.length === 0) {
      Text(this.emptyText).fontColor('#8A9199').fontSize(14).padding(12)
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

  @Builder
  content(): void {
    Column({ space: 10 }) {
      ForEach(this.roots, (item: A2uiInstance) => {
        this.renderNode(item)
      }, (item: A2uiInstance) => this.generation + ':' + this.childKey(item))
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .enabled(!this.controller.isSubmitting(this.surfaceId))
    .bindContentCover(this.openContent.length > 0, this.dialog(), {
      modalTransition: ModalTransition.NONE,
      backgroundColor: Color.Transparent,
      onWillDismiss: (action: DismissContentCoverAction) => {
        this.controller.dismissModal(this.surfaceId);
        action.dismiss();
      }
    })
  }

  @Builder
  renderNode(item: A2uiInstance, triggerFor?: A2uiInstance): void {
    if (item.node.type === 'modal') {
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
          .fontColor([item.node.style?.color ?? this.text(item, 'color', '#182431')])
      }
      .justifyContent(FlexAlign.Center)
      .padding(item.node.style?.padding ?? 0)
      .backgroundColor(item.node.style?.background ?? Color.Transparent)
      .borderRadius(item.node.style?.radius ?? 0)
      .width('100%')
    } else if (item.node.type === 'text') {
      Text(this.label(item))
        .fontSize(Math.max(10, item.node.style?.fontSize ?? this.boundedValue(item, 'fontSize', 15, 40)))
        .fontColor(item.node.style?.color ?? this.text(item, 'color', '#182431'))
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
          Text('重新提交').fontColor(item.children[0]?.node.style?.color ?? Color.White).fontSize(15)
        } else if (item.children.length > 0 && item.children[0].node.type !== 'text') {
          this.renderNode(item.children[0])
        } else {
          Text(item.children.length ? this.label(item.children[0]) :
            this.text(item, 'text', this.text(item, 'label', '操作')))
            .fontColor(item.children[0]?.node.style?.color ?? item.node.style?.color ?? '#FFFFFF')
            .fontSize(Math.max(10, item.children[0]?.node.style?.fontSize ?? 15))
            .fontWeight(FontWeight.Medium)
            .textAlign(TextAlign.Center)
            .maxLines(2)
        }
      }
      .padding(item.node.style?.padding ?? 12)
      .width('100%')
      .borderRadius(item.node.style?.radius ?? 14)
      .backgroundColor(item.node.style?.background ?? '#0A59F7')
      .enabled(!this.controller.isSubmitting(this.surfaceId) &&
        (item.node.props.get('enabled') === undefined || this.prop(item, 'enabled') === true))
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
          .fontSize(13).fontColor('#B42121').width('100%')
      }
      this.validationHint(item)
    } else if (item.node.type === 'grid') {
      this.grid(item)
    } else if (item.node.type === 'buttonGroup' || item.node.type === 'row') {
      Row({ space: item.node.style?.gap ?? this.boundedValue(item, 'gap', 8, 48) }) {
        ForEach(item.children, (child: A2uiInstance) => {
          Column() {
            this.renderNode(child)
          }
          .layoutWeight(this.weight(child))
        }, (child: A2uiInstance) => this.childKey(child))
      }
      .width('100%')
      .alignItems(this.vertical(item))
      .justifyContent(this.justify(item))
      .padding(item.node.style?.padding ?? 0)
      .backgroundColor(item.node.style?.background ?? Color.Transparent)
      .borderRadius(item.node.style?.radius ?? 0)
    } else if (item.node.type === 'column' || item.node.type === 'card' || item.node.type === 'confirm') {
      Column({ space: item.node.style?.gap ?? 8 }) {
        if (item.node.type !== 'column') {
          if (this.text(item, 'title').length > 0) {
            Text(this.text(item, 'title')).fontSize(16).fontWeight(FontWeight.Medium)
          }
          if (this.text(item, 'subtitle', this.text(item, 'message')).length > 0) {
            Text(this.text(item, 'subtitle', this.text(item, 'message'))).fontSize(13).fontColor('#69727D')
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
      .padding(item.node.style?.padding ?? (item.node.type === 'column' || item.node.style ? 0 : 14))
      .backgroundColor(item.node.style?.background ?? (item.node.type === 'column' ? Color.Transparent : '#F5F7FA'))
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
        Divider().vertical(true).height(24).color(item.node.style?.background ?? '#E4E7ED')
      } else {
        Divider().strokeWidth(1).color(item.node.style?.background ?? '#E4E7ED').width('100%')
      }
    } else if (item.node.type === 'progress') {
      Progress({ value: this.boundedValue(item, 'value', 0, 100), total: 100 }).width('100%')
      if (this.text(item, 'label').length > 0) {
        Text(this.text(item, 'label')).fontSize(12).fontColor('#69727D')
      }
    } else if (item.node.type === 'badge') {
      Text(this.text(item, 'text')).fontSize(12).fontColor('#FFFFFF')
        .padding({ left: 8, right: 8, top: 3, bottom: 3 })
        .backgroundColor(this.text(item, 'color', '#0A59F7')).borderRadius(10)
    } else if (item.node.type === 'video' || item.node.type === 'audioPlayer') {
      A2uiMedia({
        url: this.text(item, 'url'), description: this.text(item, 'description'), video: item.node.type === 'video',
        allowMedia: this.allowMedia, playback: this.playback, ready: this.mediaReady
      })
    } else if (item.node.type === 'image') {
      if (this.canLoad(item)) {
        Image(this.text(item, 'src'))
          .width(this.boundedValue(item, 'width', 120, 320)).height(this.boundedValue(item, 'height', 80, 320))
          .objectFit(ImageFit.Contain)
      } else {
        Text(this.text(item, 'alt') || '图片').fontColor('#69727D').fontSize(12)
      }
    } else if (item.node.type === 'spacer') {
      Blank().height(this.boundedValue(item, 'height', 8, 128))
    } else if (item.node.type === 'dateTime') {
      Column({ space: 8 }) {
        if (this.text(item, 'label')) {
          Text(this.text(item, 'label')).fontSize(14).fontColor('#555E6B')
        }
        if (item.node.props.get('enableDate') === true) {
          DateTimeButton({
            icon: $r('sys.symbol.calendar'), label: this.picker(item).label,
            onPick: () => this.openDatePicker(item)
          })
        } else {
          A2uiTimeField({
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
      ForEach([this.controller.version], (_version: number) => {
        CustomLeaf({
          renderer: this.controller.catalog.getBuilder(item.node.type)?.builder as WrappedBuilder<[A2uiComponentContext]>,
          context: this.controller.componentContext(this.surfaceId, item)
        })
      }, (revision: number) => String(revision))
    } else {
      Text('不支持的组件 ' + item.node.type).fontSize(12).fontColor('#8A9199')
    }
  }

  // A2UI Explorer custom-grid.ts: a bounded 2x2 grid. Base the breakpoint
  // on available card width so a narrow bubble stays usable on a tablet.
  @Builder
  grid(item: A2uiInstance): void {
    Column({ space: 10 }) {
      if (this.text(item, 'title')) {
        Text(this.text(item, 'title')).fontSize(18).fontWeight(FontWeight.Bold).fontColor('#182431')
      }
      if (this.text(item, 'description')) {
        Text(this.text(item, 'description')).fontSize(14).fontColor('#526071')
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
              .borderRadius(14).backgroundColor('#F3F6FB')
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
        .fontColor('#B42121').fontSize(13).width('100%')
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
          .selectedColor('#1765E9')
          .accessibilityText(this.text(item, 'label'))
          .onChange((value: boolean) => { this.updateInput(item, value); })
        Text(this.text(item, 'label')).fontSize(15).fontColor('#182431').layoutWeight(1)
          .onClick(() => {
            this.updateInput(item, this.prop(item, 'value') !== true);
          })
      }.width('100%').constraintSize({ minHeight: 36 })
    } else {
      Column({ space: 8 }) {
        if (item.node.type === 'slider' && item.node.extension) {
          Row({ space: 10 }) {
            Text(this.text(item, 'label', '数值')).fontSize(15).fontWeight(FontWeight.Medium)
              .fontColor('#182431').layoutWeight(1)
            Text(this.text(item, 'value', this.text(item, 'min', '0')))
              .fontSize(17).fontWeight(FontWeight.Bold).fontColor('#1765E9')
          }.width('100%')
        } else if (this.text(item, 'label').length > 0) {
          Text(this.text(item, 'label')).fontSize(14).fontColor('#555E6B')
        }
        if (item.node.type === 'input') {
          TextInput({ text: this.text(item, 'value'), placeholder: this.text(item, 'placeholder') })
            .width('100%').height(44).padding({ left: 12, right: 12 })
            .fontSize(15).fontColor('#181C23').placeholderColor('#717A88')
            .borderRadius(12).backgroundColor('#F3F5F8')
            .type(this.prop(item, 'obscured') === true ? InputType.Password : InputType.Normal)
            .onChange((value: string) => { this.updateInput(item, value); })
        } else {
          Slider({
            value: this.number(item, 'value', this.number(item, 'min', 0)),
            min: this.number(item, 'min', 0),
            max: this.number(item, 'max', 100),
            step: Math.min(1, (this.number(item, 'max', 100) - this.number(item, 'min', 0)) / 100)
          }).width('100%')
            .onChange((value: number) => { this.updateInput(item, value); })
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
                .fontSize(14).fontColor('#181C23').fontWeight(index === 0 ? FontWeight.Medium : FontWeight.Normal)
                .layoutWeight(1).padding({ left: 12, right: 12, top: 10, bottom: 10 })
            }, (_cell: string, column: number) => String(column))
          }
          .width('100%')
          .backgroundColor(index === 0 ? '#EEF1F6' : (index % 2 === 0 ? '#F7F9FC' : '#FFFFFF'))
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
        Text(this.text(item, 'label')).fontSize(14).fontColor('#526175')
      }
      if (item.node.type === 'tabs' && (item.node.options?.length ?? 0) <= 3) {
        Row() {
          ForEach(item.node.options ?? [], (option: A2uiOption, index: number) => {
            Button(this.optionLabel(item, option), { type: ButtonType.Normal })
              .layoutWeight(1).padding({ left: 4, right: 4 }).height(36)
              .fontSize(14).fontWeight(this.selected(item, option) ? FontWeight.Medium : FontWeight.Normal)
              .fontColor(this.selected(item, option) ? '#171A20' : '#606773')
              .backgroundColor(this.selected(item, option) ? '#FFFFFF' : Color.Transparent)
              .borderRadius(10)
              .accessibilityText(this.optionLabel(item, option) + (this.selected(item, option) ? '，已选中' : ''))
              .onClick(() => { this.controller.selectOption(this.surfaceId, item.node.id, index, item.scope); })
          }, (option: A2uiOption) => option.value)
        }.width('100%').padding(3).borderRadius(12).backgroundColor('#F0F2F5')
      } else {
        Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(8), cross: LengthMetrics.vp(8) } }) {
          ForEach(item.node.options ?? [], (option: A2uiOption, index: number) => {
            Button(this.optionLabel(item, option), { type: ButtonType.Normal })
              .fontSize(14).height(38).padding({ left: 14, right: 14 })
              .fontColor(this.selected(item, option) ? '#105ACC' : '#454D59')
              .backgroundColor(this.selected(item, option) ? '#EAF2FF' : '#F3F5F8')
              .border({ width: 1, color: this.selected(item, option) ? '#397BDF' : Color.Transparent, radius: 12 })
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
    if (item.node.type === 'tabs') { return this.selectedTab(item) === option.value; }
    return A2uiChoices.selected(this.prop(item, 'value'), option.value);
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

  private canLoad(item: A2uiInstance): boolean {
    const url = this.text(item, 'src');
    return /^https:\/\/[^/?#\s\\]+(?:[/?#][^\s\\]*)?$/i.test(url) && this.allowImage(url);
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
    return justify === 'spaceBetween' || justify === 'space-between' ? FlexAlign.SpaceBetween : FlexAlign.Start;
  }
}
