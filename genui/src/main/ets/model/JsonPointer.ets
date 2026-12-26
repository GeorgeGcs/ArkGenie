/**
 * Adapted from jsonpointer 5.0.1 (MIT), compilePointer/get/setter.
 * Copyright (c) 2011-2015 Jan Lehnardt & Marc Bachmann.
 * https://github.com/janl/node-jsonpointer/tree/v5.0.1
 * Full license: src/main/resources/rawfile/third_party/jsonpointer.LICENSE
 */

export class JsonPointer {
  static parts(pointer: string): string[] {
    if (pointer.length > 4096 || (pointer !== '' && pointer[0] !== '/')) { throw new Error('Invalid JSON pointer'); }
    if (pointer === '') { return []; }
    const parts = pointer.slice(1).split('/');
    if (parts.length > 64) { throw new Error('JSON pointer is too deep'); }
    return parts.map((part: string): string => {
      if (/~(?![01])/.test(part)) { throw new Error('Invalid JSON pointer escape'); }
      const value = part.replace(/~1/g, '/').replace(/~0/g, '~');
      if (value === '__proto__' || value === 'constructor' || value === 'prototype') {
        throw new Error('Reserved JSON pointer segment');
      }
      return value;
    });
  }

  static get(object: Object, pointer: string): Object | undefined {
    let value: Object | undefined = object;
    for (const part of JsonPointer.parts(pointer)) {
      if (value === null || typeof value !== 'object') { return undefined; }
      if (Array.isArray(value)) {
        if (!/^(0|[1-9]\d*)$/.test(part)) { return undefined; }
        value = (value as Object[])[Number(part)];
      } else {
        const record = value as Record<string, Object>;
        value = Object.keys(record).indexOf(part) >= 0 ? record[part] : undefined;
      }
    }
    return value;
  }

  /** 修改调用方提供的副本；根替换由 SurfaceStore 处理。 */
  static set(object: Object, pointer: string, value: Object): void {
    const parts = JsonPointer.parts(pointer);
    if (parts.length === 0) { throw new Error('Root replacement requires a data object'); }
    let target = object;
    for (let pos = 0; pos < parts.length; pos++) {
      if (target === null || typeof target !== 'object') { throw new Error('JSON pointer crosses a scalar value'); }
      const part = parts[pos];
      const last = pos === parts.length - 1;
      if (Array.isArray(target)) {
        const array = target as Object[];
        const index = part === '-' && last ? array.length : (/^(0|[1-9]\d*)$/.test(part) ? Number(part) : -1);
        if (index < 0 || index > array.length || index >= 10000) { throw new Error('Invalid JSON pointer array index'); }
        if (last) { array[index] = value; return; }
        if (array[index] === undefined) {
          array[index] = /^(0|[1-9]\d*)$/.test(parts[pos + 1]) ? ([] as Object[]) : ({} as Record<string, Object>);
        }
        target = array[index];
      } else {
        const record = target as Record<string, Object>;
        if (last) { record[part] = value; return; }
        if (Object.keys(record).indexOf(part) < 0) {
          record[part] = /^(0|[1-9]\d*)$/.test(parts[pos + 1]) || parts[pos + 1] === '-' ?
            ([] as Object[]) : ({} as Record<string, Object>);
        }
        target = record[part];
      }
    }
  }
}

export class A2uiBinding {
  static pointer(path: string, scope: string): string {
    if (path.startsWith('/')) { JsonPointer.parts(path); return path; }
    // AGenUI DataBindingDataValue::cloneAsTemplate. Normalize relative paths
    // only, leaving absolute RFC 6901 segments and escapes intact.
    JsonPointer.parts('/' + path);
    const parts = scope === '' ? [] as string[] : scope.slice(1).split('/');
    for (const segment of path.split('/')) {
      if (segment === '' || segment === '.') { continue; }
      if (segment === '..') { parts.pop(); }
      else { parts.push(segment); }
    }
    const full = parts.length > 0 ? '/' + parts.join('/') : '';
    JsonPointer.parts(full);
    return full;
  }

  static validate(value: Object | undefined): void {
    if (value === null || typeof value !== 'object' || Array.isArray(value)) { return; }
    const object = value as Record<string, Object>;
    const keys = Object.keys(object);
    if (keys.indexOf('@path') < 0 && keys.indexOf('path') < 0) { return; }
    const path = A2uiBinding.path(value);
    if (path === undefined) { throw new Error('Binding requires a single string path'); }
    JsonPointer.parts(path);
  }

  static path(value: Object | undefined): string | undefined {
    if (value === null || typeof value !== 'object' || Array.isArray(value)) { return undefined; }
    const object = value as Record<string, Object>;
    const keys = Object.keys(object);
    if (keys.length !== 1) { return undefined; }
    const path = object['@path'] ?? object['path'];
    return typeof path === 'string' ? path : undefined;
  }

  static resolve(value: Object | undefined, data: Record<string, Object>): Object | undefined {
    const path = A2uiBinding.path(value);
    if (path === undefined) { return value; }
    try { return JsonPointer.get(data, path); } catch (e) { return undefined; }
  }
}
