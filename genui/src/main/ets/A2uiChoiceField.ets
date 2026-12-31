/*
 * Copyright 2024 Google LLC
 * Filtering and selection adapted from A2UI ChoicePicker.ts (Apache-2.0).
 * Keep search text local to one template instance. Filtered positions are
 * never used as indices in the original option list.
 */
import { LengthMetrics } from '@kit.ArkUI';
import { A2uiRendererController } from './A2uiRendererController';
import { A2uiChoices } from './model/A2uiChoices';
import { A2uiInstance } from './model/A2uiLayout';
import { A2uiTheme } from './model/A2uiAppearance';

@ComponentV2
export struct A2uiChoiceField {
  @Require @Param controller: A2uiRendererController;
  @Require @Param surfaceId: string;
  @Require @Param item: A2uiInstance;
  @Require @Param theme: A2uiTheme;
  @Param enableKeyboardOnFocus: boolean = true;
  @Local private query: string = '';

  private label(index: number): string {
    const version = this.controller.version;
    const option = this.item.node.options?.[index];
    return option ? this.controller.optionLabel(this.surfaceId, option, this.item.scope) : '';
  }

  @Computed
  get matches(): number[] {
    const filter = this.query.toLowerCase();
    const indices: number[] = [];
    for (let index = 0; index < (this.item.node.options?.length ?? 0); index++) {
      if (!filter || this.label(index).toLowerCase().includes(filter)) { indices.push(index); }
    }
    return indices;
  }

  private selected(index: number): boolean {
    const version = this.controller.version;
    const value = this.controller.resolve(this.surfaceId, this.item.node.id, 'value', this.item.scope);
    return A2uiChoices.selected(value, this.item.node.options?.[index]?.value ?? '');
  }

  private select(index: number): void {
    this.controller.selectOption(this.surfaceId, this.item.node.id, index, this.item.scope);
  }

  private mark(index: number): Resource {
    if (this.item.node.props.get('multiple') === true) {
      return this.selected(index) ? $r('sys.symbol.checkmark_square_fill') : $r('sys.symbol.square');
    }
    return this.selected(index) ? $r('sys.symbol.circle_inset_filled') : $r('sys.symbol.circle');
  }

  build() {
    Column({ space: 8 }) {
      if (this.item.node.style?.filterable) {
        TextInput({ text: this.query, placeholder: '筛选选项' }).width('100%').height(40)
          .enableKeyboardOnFocus(this.enableKeyboardOnFocus)
          .fontSize(15).fontColor(this.theme.foreground).placeholderColor(this.theme.disabled)
          .backgroundColor(this.theme.field).maxLength(128).accessibilityText('筛选选项')
          .onChange((text: string) => { this.query = text; })
      }
      if (!this.matches.length) {
        Text('没有匹配的选项').fontColor(this.theme.secondary).fontSize(14)
      } else if (this.item.node.style?.choiceStyle !== 'checkbox') {
        Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(8), cross: LengthMetrics.vp(8) } }) {
          ForEach(this.matches, (i: number) => {
            Button(this.label(i), { type: ButtonType.Normal })
              .fontSize(14).height(40).padding({ left: 14, right: 14 })
              .fontColor(this.selected(i) ? this.theme.accent : this.theme.secondary)
              .backgroundColor(this.selected(i) ? this.theme.selected : this.theme.field)
              .border({ width: 1, color: this.selected(i) ? this.theme.accent : Color.Transparent, radius: 12 })
              .accessibilityText(this.label(i) + (this.selected(i) ? '，已选中' : ''))
              .onClick(() => this.select(i))
          }, (i: number) => String(i))
        }.width('100%')
      } else {
        ForEach(this.matches, (i: number) => {
          Row({ space: 10 }) {
            SymbolGlyph(this.mark(i)).fontSize(19).fontColor([this.selected(i) ? this.theme.accent : this.theme.secondary])
            Text(this.label(i)).fontSize(15).fontColor(this.theme.foreground).layoutWeight(1)
          }.width('100%').padding(10).constraintSize({ minHeight: 44 }).borderRadius(12)
          .backgroundColor(this.selected(i) ? this.theme.selected : this.theme.field)
          .accessibilityGroup(true).accessibilityText(this.label(i) + (this.selected(i) ? '，已选中' : '，未选中'))
          .onClick(() => this.select(i))
        }, (i: number) => String(i))
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}
