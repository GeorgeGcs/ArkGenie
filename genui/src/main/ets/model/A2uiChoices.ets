/**
 * Selection handling ported from AGenUI's HarmonyOS choicepicker_component_utils.h
 * (Apache-2.0). Keep array-valued bindings as arrays, including single choice.
 */
export interface A2uiOption {
  label: Object;
  value: string;
}

export class A2uiChoices {
  static selected(value: Object | undefined, option: string): boolean {
    return value === option || (Array.isArray(value) && (value as Object[]).includes(option));
  }

  static toggle(value: Object | undefined, option: string, multiple: boolean): Object {
    if (!multiple) { return typeof value === 'string' ? option : [option]; }
    const selected: string[] = [];
    if (Array.isArray(value)) {
      for (const v of value as Object[]) {
        if (typeof v === 'string' && v && !selected.includes(v)) { selected.push(v); }
      }
    } else if (typeof value === 'string' && value) { selected.push(value); }
    const index = selected.indexOf(option);
    if (index < 0) { selected.push(option); }
    else { selected.splice(index, 1); }
    return selected;
  }

  static valid(value: Object): boolean {
    if (typeof value === 'string') { return true; }
    return Array.isArray(value) && value.length <= 128 &&
      (value as Object[]).every((item: Object) => typeof item === 'string');
  }
}
