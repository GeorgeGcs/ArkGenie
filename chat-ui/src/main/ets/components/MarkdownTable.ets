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
