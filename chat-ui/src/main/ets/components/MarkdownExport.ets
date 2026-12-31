// TSV escaping and formula handling adapted from Streamdown (Vercel, Apache-2.0).
import { MarkdownTable } from './MarkdownTable';
import { MarkdownInline, MarkdownInlineParser } from './MarkdownInlineParser';
import { MarkdownReferences } from './MarkdownLinks';
import { StreamingMarkdownParser } from './StreamingMarkdownParser';

export class MarkdownExport {
  static escapeCell(text: string): string {
    const value = /^[\s\p{Cc}]*[=+@-]|^[\t\r\n]/u.test(text) ? "'" + text : text;
    return value.replace(/\t/g, '\\t').replace(/\n/g, '\\n').replace(/\r/g, '\\r');
  }

  static tsv(table: MarkdownTable, refs?: MarkdownReferences): string {
    return table.rows.map((row: string[]) => row.map((cell: string) => {
      const text = MarkdownInlineParser.parse(cell, refs).map((part: MarkdownInline) => part.text).join('');
      return MarkdownExport.escapeCell(text);
    }).join('\t')).join('\n');
  }

  static fromSource(source: string, refs?: MarkdownReferences): string {
    const blocks = new StreamingMarkdownParser().update(source);
    const table = blocks[0]?.table;
    return table && blocks.length === 1 ? MarkdownExport.tsv(table, refs) : '';
  }
}
