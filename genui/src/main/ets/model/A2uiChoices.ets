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

  static valid(value: Object, options: A2uiOption[], multiple: boolean): boolean {
    if (typeof value === 'string') {
      return value === '' || options.some((option: A2uiOption) => option.value === value);
    }
    if (!Array.isArray(value) || value.length > (multiple ? options.length : 1)) { return false; }
    const allowed = new Set<string>(options.map((option: A2uiOption) => option.value));
    for (const item of value as Object[]) {
      if (typeof item !== 'string' || !allowed.delete(item)) { return false; }
    }
    return true;
  }
}
