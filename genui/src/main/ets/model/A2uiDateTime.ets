/**
 * Adapted from A2UIRender CustomDateTimeInput (Apache-2.0).
 * Copyright (c) 2026 Huawei Device Co., Ltd.
 * Picker values use wall time to the minute. Preserve any explicit zone when
 * writing a combined date and time back to the data model.
 */
import { isoDateParts } from './A2uiDateFormat';

function digits(value: number): string {
  return String(value).padStart(2, '0');
}

export class A2uiDateTime {
  readonly date: boolean;
  readonly time: boolean;
  readonly start: Date;
  readonly end: Date;
  readonly selected: Date;
  readonly label: string;
  private zone: string = '';

  constructor(date: boolean, time: boolean, value?: Object, min?: Object, max?: Object) {
    if (!date && !time) { throw new Error('DateTimeInput needs a date or time'); }
    this.date = date;
    this.time = time;
    const first = date ? new Date(1900, 0, 31) : new Date(2000, 0, 1);
    const last = date ? new Date(2100, 11, 31, time ? 23 : 0, time ? 59 : 0) : new Date(2000, 0, 1, 23, 59);
    this.start = min === undefined || min === '' ? first : this.parse(min);
    this.end = max === undefined || max === '' ? last : this.parse(max);
    if (this.start > this.end || this.start < first || this.end > last) { throw new Error('Invalid picker range'); }
    const empty = value === undefined || value === '';
    const current = empty ? this.normalize(new Date()) : this.parse(value as Object);
    if (this.date && this.time && typeof value === 'string') {
      this.zone = value.match(/(?:Z|[+-]\d\d:\d\d)$/)?.[0] ?? '';
    }
    this.selected = current < this.start ? this.start : (current > this.end ? this.end : current);
    this.label = empty ? (date ? (time ? '选择日期和时间' : '选择日期') : '选择时间') : this.display(current);
  }

  private parse(value: Object): Date {
    if (typeof value !== 'string' || value.length > 48) { throw new Error('Invalid picker value'); }
    const text = this.date ? value : '2000-01-01T' + value;
    const match = isoDateParts(text);
    if (!match || this.time !== (match[4] !== undefined)) { throw new Error('Invalid picker format'); }
    const year = Number(match[1]);
    const month = Number(match[2]) - 1;
    const day = Number(match[3]);
    const hour = Number(match[4] ?? 0);
    const minute = Number(match[5] ?? 0);
    const date = new Date(year, month, day, hour, minute);
    if (date.getFullYear() !== year || date.getMonth() !== month || date.getDate() !== day ||
      date.getHours() !== hour || date.getMinutes() !== minute) { throw new Error('Invalid picker date'); }
    return date;
  }

  private normalize(value: Date): Date {
    const hour = this.time ? value.getHours() : 0;
    const minute = this.time ? value.getMinutes() : 0;
    return this.date ? new Date(value.getFullYear(), value.getMonth(), value.getDate(), hour, minute) :
      new Date(2000, 0, 1, hour, minute);
  }

  private display(value: Date): string {
    const date = value.getFullYear() + '-' + digits(value.getMonth() + 1) + '-' + digits(value.getDate());
    const time = digits(value.getHours()) + ':' + digits(value.getMinutes());
    return this.date ? date + (this.time ? ' ' + time : '') : time;
  }

  accepts(value: Object): boolean {
    if (value === '') { return true; }
    try {
      const date = this.parse(value);
      return date >= this.start && date <= this.end;
    } catch (error) { return false; }
  }

  encode(value: Date): string {
    const date = this.normalize(value);
    if (!Number.isFinite(date.getTime()) || date < this.start || date > this.end) {
      throw new Error('Date outside picker range');
    }
    const display = this.display(date);
    return this.date && this.time ? display.replace(' ', 'T') + ':00' + this.zone : display;
  }
}
