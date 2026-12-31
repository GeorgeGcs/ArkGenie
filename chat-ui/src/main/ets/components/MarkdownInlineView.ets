import { ChatTheme } from '../theme/ChatTheme';
import { MarkdownInline, MarkdownInlineParser, MarkdownSpanCache } from './MarkdownInlineParser';
import { MarkdownReferences } from './MarkdownLinks';

@ComponentV2
export struct MarkdownInlineView {
  @Require @Param content: string;
  @Param theme: ChatTheme = ChatTheme.default();
  @Param textSize: Length = 15;
  @Param color: ResourceColor = '#182431';
  @Param bold: boolean = false;
  @Param alignment: TextAlign = TextAlign.Start;
  @Param references: MarkdownReferences = new MarkdownReferences();
  @Param allowImage: (url: string) => boolean = () => false;
  @Param selectable: boolean = true;
  @Event onLink: (url: string) => void = () => {};
  @Event onCitation: (index: number) => void = () => {};
  @Local private image: string = '';
  private spans: MarkdownSpanCache = new MarkdownSpanCache();

  @Monitor('content', 'allowImage')
  dismissImage(): void {
    this.image = '';
  }

  private interactive(part: MarkdownInline): boolean {
    return Boolean(part.href || (part.anchor && this.references.navigation) || part.note ||
      part.citation || (part.image && MarkdownInlineParser.allowImage(part.image, this.allowImage)));
  }

  private activate(part: MarkdownInline): void {
    if (part.anchor) { this.references.navigation?.jump(this.references.outline.get(part.anchor)); return; }
    if (part.href) { this.onLink(part.href); }
    if (part.note) {
      const note = this.references.notes.get(part.note);
      const target = this.references.outline.get('^' + part.note);
      if (note && (note.length > 100 || note.includes('\n')) && target && this.references.navigation) {
        this.references.navigation.jump(target);
      } else if (note) {
        this.getUIContext().showAlertDialog({ title: '注释 ' + part.text, message: note,
          confirm: { value: '关闭', action: () => {} } });
      }
    }
    if (part.citation && part.citation <= this.references.citations) { this.onCitation(part.citation); }
    if (part.image && MarkdownInlineParser.allowImage(part.image, this.allowImage)) { this.image = part.image; }
  }

  @Builder
  imagePreview(): void {
    Column() {
      if (this.image && MarkdownInlineParser.allowImage(this.image, this.allowImage)) {
        Image(this.image).objectFit(ImageFit.Contain).width('100%').height('100%')
      }
    }.width('100%').height('100%').padding(24)
  }

  build() {
    Text() {
      ForEach(this.spans.update(this.content, this.references), (part: MarkdownInline) => {
        Span(part.text)
          .fontWeight(this.bold || part.bold || part.citation ? FontWeight.Bold : FontWeight.Normal)
          .fontStyle(part.italic ? FontStyle.Italic : FontStyle.Normal)
          .fontFamily(part.code ? 'monospace' : 'sans-serif')
          .fontColor(part.code ? this.theme.codeTextColor :
            (this.interactive(part) ? this.theme.quoteBorderColor : this.color))
          .decoration({ type: part.strike ? TextDecorationType.LineThrough :
            (part.href || (part.anchor && this.references.navigation) ? TextDecorationType.Underline : TextDecorationType.None) })
          .onClick(this.interactive(part) ? () => this.activate(part) : undefined)
      }, (part: MarkdownInline) => this.spans.key(part))
    }
    .fontSize(this.textSize)
    .fontColor(this.color)
    .textAlign(this.alignment)
    .width('100%')
    .copyOption(this.selectable ? CopyOptions.LocalDevice : CopyOptions.None)
    .bindSheet(this.image.length > 0, this.imagePreview(), {
      height: SheetSize.LARGE, showClose: true, onDisappear: () => { this.image = ''; }
    })
  }
}
