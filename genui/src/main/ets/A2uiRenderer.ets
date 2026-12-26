import { A2uiDateTime } from './model/A2uiDateTime';
import { A2uiActionType } from './model/A2uiMessage';
import { A2uiChoices, A2uiOption } from './model/A2uiChoices';
import { A2uiInstance } from './model/A2uiLayout';
import { A2uiRendererController } from './A2uiRendererController';

const ICONS: Map<string, string> = new Map<string, string>([
  ['check', '✓'], ['info', 'ⓘ'], ['send', '➤'], ['map-pin', '⌖'], ['user', '♙'],
  ['star', '★'], ['heart', '♥'], ['favorite', '♥'], ['clock', '◷'], ['arrow-right', '→'], ['chevron-right', '›']
]);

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
        Button(this.picker.label, { type: ButtonType.Normal })
          .width('100%').fontColor('#225ABE').backgroundColor('#EDF4FF').borderRadius(12).fontSize(14)
          .onClick(() => {
            this.draft = this.picker.encode(this.picker.selected);
            this.editing = true;
          })
      }
    }.width('100%')
  }
}

@ComponentV2
export struct A2uiSurfaceView {
  @Require @Param controller: A2uiRendererController;
  @Require @Param surfaceId: string;
  @Param emptyText: string = '暂无生成式内容';
  @Param embedded: boolean = false;
  @Param allowImage: (url: string) => boolean = () => false;
  @BuilderParam markdownBuilder: (content: string) => void = this.defaultMarkdown;
  @Local private generation: number = 0;

  @Monitor('controller', 'surfaceId')
  changeSurface(): void {
    this.generation++;
  }

  @Computed
  get roots(): A2uiInstance[] {
    const version = this.controller.version;
    return this.controller.roots(this.surfaceId);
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
      // 只在组件关系或模板行数变化时替换子树，输入回写保留焦点。
      ForEach(this.roots, (item: A2uiInstance) => {
        this.renderNode(item)
      }, (item: A2uiInstance) => this.generation + ':' +
        this.controller.surface(this.surfaceId)?.revision + ':' + item.node.id)
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }

  @Builder
  renderNode(item: A2uiInstance): void {
    if (item.node.type === 'markdown') {
      ForEach([this.label(item)], (content: string) => {
        this.markdownBuilder(content)
      }, (content: string) => content)
    } else if (item.node.type === 'text' || item.node.type === 'icon') {
      Text(item.node.type === 'icon' ? (ICONS.get(this.text(item, 'name')) ?? '•') : this.label(item))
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
        if (item.children.length > 0 && item.children[0].node.type !== 'text') {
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
      .padding(item.node.style?.padding ?? 10)
      .width('100%')
      .borderRadius(item.node.style?.radius ?? 10)
      .backgroundColor(item.node.style?.background ?? '#0A59F7')
      .enabled(item.node.props.get('enabled') === undefined || this.prop(item, 'enabled') === true)
      .onClick(() => this.controller.press(this.surfaceId, item.node.id, item.scope))
      this.validationHint(item)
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
      Column({ space: 4 }) {
        if (this.text(item, 'label')) {
          Text(this.text(item, 'label')).fontSize(13).fontColor('#566679')
        }
        if (item.node.props.get('enableDate') === true) {
          Button(this.picker(item).label, { type: ButtonType.Normal })
            .width('100%').fontColor('#225ABE').backgroundColor('#EDF4FF').borderRadius(12).fontSize(14)
            .onClick(() => { this.openDatePicker(item); })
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
    } else {
      Text('不支持的组件 ' + item.node.type).fontSize(12).fontColor('#8A9199')
    }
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

  @Builder
  input(item: A2uiInstance): void {
    if (item.node.type === 'checkbox') {
      Row({ space: 6 }) {
        Checkbox().select(this.prop(item, 'value') === true)
          .onChange((value: boolean) => { this.controller.changeValue(this.surfaceId, item.node.id, value, item.scope); })
        Text(this.text(item, 'label')).fontSize(15).fontColor('#182431').layoutWeight(1)
      }.width('100%')
    } else {
      Column({ space: 4 }) {
        if (this.text(item, 'label').length > 0) {
          Text(this.text(item, 'label')).fontSize(13).fontColor('#69727D')
        }
        if (item.node.type === 'input') {
          TextInput({ text: this.text(item, 'value'), placeholder: this.text(item, 'placeholder') })
            .width('100%')
            .type(this.prop(item, 'obscured') === true ? InputType.Password : InputType.Normal)
            .onChange((value: string) => { this.controller.changeValue(this.surfaceId, item.node.id, value, item.scope); })
        } else {
          Slider({
            value: this.number(item, 'value', 0),
            min: this.number(item, 'min', 0),
            max: Math.max(this.number(item, 'min', 0) + 1, this.number(item, 'max', 100))
          }).width('100%')
            .onChange((value: number) => { this.controller.changeValue(this.surfaceId, item.node.id, value, item.scope); })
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
                .fontSize(14).fontColor('#182431').fontWeight(index === 0 ? FontWeight.Medium : FontWeight.Normal)
                .width(112).padding(8)
            }, (_cell: string, column: number) => String(column))
          }
          .backgroundColor(index % 2 === 0 ? '#EDF3FA' : '#FFFFFF')
        }, (_row: string[], index: number) => String(index))
      }
    }
    .width('100%')
    .align(Alignment.Start)
    .scrollable(ScrollDirection.Horizontal)
  }

  @Builder
  options(item: A2uiInstance): void {
    Column({ space: 8 }) {
      if (this.text(item, 'label')) {
        Text(this.text(item, 'label')).fontSize(14).fontColor('#526175')
      }
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(item.node.options ?? [], (option: A2uiOption, index: number) => {
          Button(this.optionLabel(item, option))
            .fontSize(14)
            .height(34)
            .margin({ right: 6, bottom: 6 })
            .fontColor(this.selected(item, option) ? '#FFFFFF' : '#225ABE')
            .backgroundColor(this.selected(item, option) ? '#225ABE' : '#E9F1FF')
            .onClick(() => { this.controller.selectOption(this.surfaceId, item.node.id, index, item.scope); })
        }, (option: A2uiOption) => option.value)
      }
      .width('100%')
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
    return item.scope.length + ':' + item.scope + item.node.id;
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
