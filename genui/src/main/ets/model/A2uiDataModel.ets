import { JsonPointer } from './JsonPointer';

interface DataFrame {
  value: Object;
  depth: number;
}

export class A2uiDataModel {
  static validate(value: Object, allowShared: boolean = false): void {
    const stack: DataFrame[] = [{ value, depth: 0 }];
    const seen: Set<Object> = new Set();
    let count = 0;
    let characters = 0;
    while (stack.length > 0) {
      const frame = stack.pop() as DataFrame;
      const item = frame.value;
      if (++count > 10000 || frame.depth > 32) { throw new Error('Data model exceeds structural limits'); }
      if (item === null || typeof item === 'boolean') { continue; }
      if (typeof item === 'string') { characters += item.length; }
      else if (typeof item === 'number') {
        if (!Number.isFinite(item)) { throw new Error('Data model requires finite numbers'); }
      } else if (typeof item === 'object') {
        if (!allowShared) {
          if (seen.has(item)) { throw new Error('Data model requires an acyclic JSON tree'); }
          seen.add(item);
        }
        if (Array.isArray(item)) {
          for (const child of item as Object[]) { stack.push({ value: child, depth: frame.depth + 1 }); }
        } else {
          const object = item as Record<string, Object>;
          for (const key of Object.keys(object)) {
            if (key === '__proto__' || key === 'constructor' || key === 'prototype') {
              throw new Error('Data model contains a reserved key');
            }
            characters += key.length;
            stack.push({ value: object[key], depth: frame.depth + 1 });
          }
        }
      } else { throw new Error('Data model must contain JSON values'); }
      if (characters > 1048576 || stack.length > 10000) { throw new Error('Data model exceeds size limits'); }
    }
  }

  static object(value: Object, allowShared: boolean = false): Record<string, Object> {
    if (value === null || typeof value !== 'object' || Array.isArray(value)) {
      throw new Error('Surface data root must be an object');
    }
    A2uiDataModel.validate(value, allowShared);
    return JSON.parse(JSON.stringify(value)) as Record<string, Object>;
  }

  // AGenUI DataModel::recursiveMergeAppend (Apache-2.0). Merge only validated
  // copies so a rejected update never changes the current data tree.
  static mergeRoot(current: Record<string, Object>, value: Object): Record<string, Object> {
    const next = A2uiDataModel.object(current);
    A2uiDataModel.mergeFields(next, A2uiDataModel.object(value));
    A2uiDataModel.validate(next);
    return next;
  }

  private static mergeFields(target: Record<string, Object>, patch: Record<string, Object>): void {
    for (const key of Object.keys(patch)) {
      const old = target[key];
      const value = patch[key];
      if (old && value && typeof old === 'object' && typeof value === 'object' &&
        !Array.isArray(old) && !Array.isArray(value)) {
        A2uiDataModel.mergeFields(old as Record<string, Object>, value as Record<string, Object>);
      } else { target[key] = value; }
    }
  }

  // A2UI collection positions are stable. Removing an array entry clears its
  // value instead of moving every following template to a different scope.
  static remove(current: Record<string, Object>, path: string): Record<string, Object> {
    if (!path) { return {}; }
    const parts = JsonPointer.parts(path);
    const next = A2uiDataModel.object(current);
    const parent = JsonPointer.get(next, path.slice(0, path.lastIndexOf('/')));
    const key = parts[parts.length - 1];
    if (Array.isArray(parent)) {
      if (/^(0|[1-9]\d*)$/.test(key) && Number(key) < parent.length) {
        (parent as (Object | null)[])[Number(key)] = null;
      }
    } else if (parent !== null && typeof parent === 'object') {
      const record = parent as Record<string, Object>;
      if (Object.keys(record).includes(key)) {
        const remaining: Record<string, Object> = {};
        for (const name of Object.keys(record)) { if (name !== key) { remaining[name] = record[name]; } }
        if (parts.length === 1) { return remaining; }
        JsonPointer.set(next, path.slice(0, path.lastIndexOf('/')), remaining);
      }
    }
    return next;
  }

  static update(current: Record<string, Object>, data?: Record<string, Object>, path?: string,
    value?: Object): Record<string, Object> {
    const next = A2uiDataModel.object(current);
    if (path !== undefined) {
      if (value === undefined) { throw new Error('Path update requires a value'); }
      A2uiDataModel.validate(value);
      if (path === '') { return A2uiDataModel.object(value); }
      JsonPointer.set(next, path, JSON.parse(JSON.stringify(value)) as Object);
    } else if (data !== undefined) {
      const incoming = A2uiDataModel.object(data);
      for (const key of Object.keys(incoming)) { next[key] = incoming[key]; }
    }
    A2uiDataModel.validate(next);
    return next;
  }
}
