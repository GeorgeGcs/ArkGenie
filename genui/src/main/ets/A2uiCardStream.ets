import { A2uiRendererController } from './A2uiRendererController';
import { A2uiOp, A2uiParser, ComponentCatalog } from './model/A2uiMessage';
import { A2uiStream } from './model/A2uiStream';

/** One fenced card or editor preview. Partial results must remain read-only until end() succeeds. */
@ObservedV2
export class A2uiCardStream {
  readonly controller: A2uiRendererController;
  private stream: A2uiStream = new A2uiStream((frame: string) => this.accept(frame));
  private id: string = '';
  private removed: boolean = false;
  private commands: number = 0;
  @Trace private complete: boolean = false;
  private failed: boolean = false;

  constructor(catalog?: ComponentCatalog) {
    this.controller = new A2uiRendererController(catalog, () => this.complete);
  }

  get surfaceId(): string { return this.id; }
  get deleted(): boolean { return this.removed; }

  feed(chunk: string): void {
    if (this.complete || this.failed) { throw new Error('Card stream is closed'); }
    try { this.stream.feed(chunk); }
    catch (e) { this.failed = true; throw e as Error; }
  }

  end(): void {
    if (this.failed) { throw new Error('Invalid card stream'); }
    if (this.complete) { return; }
    this.failed = true;
    this.stream.end();
    if (!this.removed) {
      const surface = this.controller.surface(this.id);
      if (!surface?.rootIds.length) { throw new Error('Missing card root'); }
      if (surface.version && surface.layout?.pending) { throw new Error('Incomplete Basic component tree'); }
      for (const node of surface.components.values()) {
        if (node.type === 'grid' && node.children.some((child: string) => !surface.components.has(child))) {
          throw new Error('Incomplete grid on ' + node.id);
        }
        if (node.type === 'modal' && node.children.some((child: string) => !surface.components.has(child))) {
          throw new Error('Incomplete Modal on ' + node.id);
        }
      }
    }
    this.failed = false;
    this.complete = true;
  }

  private accept(frame: string): void {
    const messages = A2uiParser.parse(frame, this.controller.catalog);
    if (messages.length === 0) { throw new Error('Empty A2UI batch'); }
    for (const message of messages) {
      if (++this.commands > A2uiStream.MAX_FRAMES) { throw new Error('Too many A2UI commands'); }
      if (this.id && message.surfaceId !== this.id) { throw new Error('Mixed surface IDs'); }
      this.id = message.surfaceId;
      const errors = this.controller.apply(message);
      if (errors.length) { throw new Error(errors[0]); }
      this.removed = message.op === A2uiOp.REMOVE_SURFACE;
    }
  }
}
