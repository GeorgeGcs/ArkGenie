/*
 * Copyright (c) 2026 Huawei Device Co., Ltd.
 * Breakpoints adapted from A2UIRender BreakpointUtils.ets (Apache-2.0).
 * Use the width inside the host card instead of the physical screen.
 */
export class A2uiBreakpoint {
  static resolve(width: number): string {
    if (width < 320) { return 'xs'; }
    if (width < 600) { return 'sm'; }
    if (width < 840) { return 'md'; }
    return width < 1440 ? 'lg' : 'xl';
  }

  static stack(width: number, count: number, controls: boolean, panels: boolean = false): boolean {
    if (count < 2 || width <= 0) { return false; }
    if (panels) { return width < count * 260; }
    if (!controls) { return false; }
    const size = A2uiBreakpoint.resolve(width);
    if (size === 'xs') { return count > 2 || width < 232; }
    if (size === 'sm') { return width < count * 116; }
    return width < count * 108;
  }
}

export class A2uiTheme {
  foreground: string = '#182431';
  secondary: string = '#536174';
  background: string = '#FFFFFF';
  card: string = '#F5F7FA';
  field: string = '#EEF2F7';
  border: string = '#DFE5EC';
  selected: string = '#EAF2FF';
  accent: string = '#105ACC';
  primary: string = '#1765E9';
  danger: string = '#B42121';
  disabled: string = '#687484';

  static dark(): A2uiTheme {
    const theme = new A2uiTheme();
    theme.foreground = '#F0F3F8';
    theme.secondary = '#BBC5D2';
    theme.background = '#1B2028';
    theme.card = '#222932';
    theme.field = '#303945';
    theme.border = '#465463';
    theme.selected = '#193D6C';
    theme.accent = '#9EC7FF';
    theme.primary = '#2164CA';
    theme.danger = '#FFA299';
    theme.disabled = '#AFBAC8';
    return theme;
  }
}

export interface A2uiTextStyle {
  text: string;
  size: number;
  color: string;
  bold: boolean;
  align: string;
  button: boolean;
}
