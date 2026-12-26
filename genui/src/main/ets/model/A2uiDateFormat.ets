/**
 * Date tokens ported from A2UIRender NativeFormatDateFunction (Apache-2.0).
 * Copyright (c) 2026 Huawei Device Co., Ltd.
 * Keep the calendar and wall clock supplied by the card, including on devices
 * in a different time zone. Validate calendar dates before formatting.
 */
const MONTHS: string[] = ['January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'];
const DAYS: string[] = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

export function isoDateParts(value: string): RegExpMatchArray | null {
  if (value.length > 48) { return null; }
  return value.match(/^(\d{4})-(\d\d)-(\d\d)(?:T(\d\d):(\d\d)(?::([0-5]\d)(?:\.\d{1,9})?)?(?:Z|[+-](?:[01]\d|2[0-3]):[0-5]\d)?)?$/);
}

export class A2uiDateFormat {
  private pattern: string[];

  constructor(pattern: Object) {
    if (typeof pattern !== 'string' || !pattern || pattern.length > 128) { throw new Error('Invalid date format'); }
    const tokens = pattern.match(/'[^']*'|y+|M+|d+|E+|H+|h+|m+|s+|a+|[^']/g);
    if (!tokens || tokens.join('') !== pattern) { throw new Error('Unclosed literal in date format'); }
    this.pattern = tokens;
  }

  render(value: Object | undefined): string {
    if (typeof value !== 'string') { return ''; }
    const parts = isoDateParts(value);
    if (!parts) { return ''; }
    const year = Number(parts[1]);
    const month = Number(parts[2]);
    const day = Number(parts[3]);
    const hour = Number(parts[4] ?? '0');
    const minute = Number(parts[5] ?? '0');
    const second = Number(parts[6] ?? '0');
    const date = new Date(0);
    date.setUTCFullYear(year, month - 1, day);
    if (date.getUTCFullYear() !== year || date.getUTCMonth() !== month - 1 || date.getUTCDate() !== day ||
      hour > 23 || minute > 59 || second > 59) { return ''; }
    let text = '';
    for (const token of this.pattern) {
      const key = token[0];
      const width = token.length;
      if (key === "'") { text += width === 2 ? "'" : token.slice(1, -1); }
      else if (key === 'y') { text += width === 2 ? parts[1].slice(-2) : parts[1]; }
      else if (key === 'E') {
        const name = DAYS[date.getUTCDay()];
        text += width >= 4 ? name : name.slice(0, 3);
      } else if (key === 'M' && width >= 3) {
        const name = MONTHS[month - 1];
        text += width >= 4 ? name : name.slice(0, 3);
      } else if (key === 'a') { text += hour < 12 ? 'AM' : 'PM'; }
      else if ('MdHhms'.includes(key)) {
        const number = key === 'M' ? month : key === 'd' ? day : key === 'H' ? hour :
          key === 'h' ? (hour % 12 || 12) : key === 'm' ? minute : second;
        text += width > 1 ? String(number).padStart(2, '0') : String(number);
      } else { text += token; }
    }
    return text;
  }
}
