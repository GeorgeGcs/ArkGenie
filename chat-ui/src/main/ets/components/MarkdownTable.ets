/**
 * Table cells, alignment and tasks adapted from ArkMark's MarkdownParser
 * (QZRuoCheng, Apache-2.0). Keep escaped pipes and bound native cell counts.
 */
export interface MarkdownTable {
  rows: string[][];
  align: string[];
}

export class MarkdownTableParser {
  static readonly MAX_COLUMNS: number = 24;
  static readonly MAX_CELLS: number = 1024;

  static splitRowCells(line: string): string[] {
    const content = line.trim();
    const cells: string[] = [];
    let buffer = '';
    let backticks = 0;
    let pos = content.startsWith('|') ? 1 : 0;
    while (pos < content.length) {
      const ch = content[pos++];
      if (ch === '\\' && pos < content.length) {
        buffer += ch + content[pos++];
      } else if (ch === '`') {
        const start = pos - 1;
        while (content[pos] === '`') { pos++; }
        const length = pos - start;
        if (backticks === 0) { backticks = length; }
        else if (backticks === length) { backticks = 0; }
        buffer += content.slice(start, pos);
      } else if (ch === '|' && backticks === 0) {
        cells.push(buffer.trim());
        if (cells.length > MarkdownTableParser.MAX_COLUMNS) { return []; }
        buffer = '';
        if (pos === content.length) { return cells; }
      } else {
        buffer += ch;
      }
    }
    cells.push(buffer.trim());
    return cells.length > MarkdownTableParser.MAX_COLUMNS ? [] : cells;
  }

  static header(line: string, delimiter: string): MarkdownTable | undefined {
    if (!line.includes('|') || !delimiter.includes('|') || !/^[\s|:\-]+$/.test(delimiter)) { return undefined; }
    const columns = MarkdownTableParser.splitRowCells(delimiter);
    if (columns.length < 2 || !columns.every((cell: string) => /^:?-+:?$/.test(cell))) { return undefined; }
    const header = MarkdownTableParser.splitRowCells(line);
    if (header.length !== columns.length) { return undefined; }
    const align = columns.map((cell: string): string => {
      if (!cell.endsWith(':')) { return 'left'; }
      return cell.startsWith(':') ? 'center' : 'right';
    });
    return { rows: [header], align };
  }

  static task(content: string): boolean | undefined {
    if (content[0] !== '[' || content[2] !== ']' || (content.length > 3 && !/[ \t]/.test(content[3]))) {
      return undefined;
    }
    if (content[1] === ' ') { return false; }
    return content[1] === 'X' || content[1] === 'x' ? true : undefined;
  }
}

/** ArkMark TableRender (Apache-2.0), with cached measurements for complete rows. */
export class MarkdownTableWidths {
  private header?: string[];
  private widths: number[] = [];
  private count: number = 0;
  private previous?: string[];
  private cached: number[] = [];
  private available: number = 0;

  measure(table: MarkdownTable, available: number, streaming: boolean): number[] {
    const rows = table.rows;
    const limit = Math.max(1, Math.min(32, rows.length - (streaming ? 1 : 0)));
    if (this.header !== rows[0] || limit < this.count || rows[this.count - 1] !== this.previous) {
      this.header = rows[0];
      this.widths = new Array<number>(table.align.length).fill(2);
      this.count = 0;
    }
    let changed = this.count === 0 || available !== this.available;
    for (let row = this.count; row < limit; row++) {
      for (let col = 0; col < this.widths.length; col++) {
        const cell = rows[row][col];
        let width = 0;
        for (let pos = 0; pos < cell.length && width < 36; pos++) {
          const ch = cell.charCodeAt(pos);
          width += ch < 128 ? 1 : 1.8;
          if (ch >= 0xD800 && ch <= 0xDBFF) { pos++; }
        }
        if (width > this.widths[col]) {
          this.widths[col] = width;
          changed = true;
        }
      }
    }
    this.count = limit;
    this.previous = rows[limit - 1];
    if (!changed) { return this.cached; }
    this.available = available;
    const avg = this.widths.reduce((a: number, b: number) => a + b, 0) / this.widths.length;
    const lower = Math.max(3, avg * 0.5);
    const upper = Math.max(lower + 1, avg * 2.5);
    const weights = this.widths.map((w: number) => Math.min(upper, Math.max(lower, w)));
    const total = weights.reduce((a: number, b: number) => a + b, 0);
    const minimum = this.widths.map((w: number) => Math.min(220, Math.max(60, Math.ceil(w * 8.2 + 24))));
    const extra = Math.max(0, available - minimum.reduce((a: number, b: number) => a + b, 0));
    this.cached = minimum.map((w: number, col: number) => w + extra * weights[col] / total);
    return this.cached;
  }
}
