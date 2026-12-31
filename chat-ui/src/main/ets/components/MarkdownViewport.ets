import { UIContext } from '@kit.ArkUI';
import { MarkdownAnchor, MarkdownNavigation } from './MarkdownOutline';

let readers: number = 0;

/** Attach to the Scroll/List containing a reply. Each reply gets its own return position. */
export class MarkdownViewport {
  readonly id: string = 'ark-md-reader-' + (++readers);
  private scroller: Scroller;
  private timer: number = -1;

  constructor(scroller: Scroller) { this.scroller = scroller; }

  connect(ui: UIContext): MarkdownNavigation {
    let from = 0;
    const nav: MarkdownNavigation = new MarkdownNavigation((target?: MarkdownAnchor) => {
      clearTimeout(this.timer);
      if (target) {
        from = this.scroller.currentOffset().yOffset;
        this.locate(ui, nav, target, 0, false);
      } else {
        this.scroller.scrollTo({ xOffset: 0, yOffset: from });
      }
    });
    return nav;
  }

  private locate(ui: UIContext, nav: MarkdownNavigation, target: MarkdownAnchor,
    step: number, aligned: boolean): void {
    if (nav.current !== target.key) { return; }
    let exact = false;
    try {
      const utils = ui.getComponentUtils();
      const top = utils.getRectangleById(this.id).windowOffset.y;
      let delta: number | undefined = undefined;
      try {
        const row = utils.getRectangleById(nav.node(target.slot, target.offset));
        if (row.size.height > 0) {
          delta = ui.px2vp(row.windowOffset.y - top) - 12;
          exact = Math.abs(delta) <= 1;
          if (exact && aligned) { return; }
        }
      } catch (_) { /* The heading may not be mounted yet. */ }
      // A group only brings the placeholder into view. Wait for the
      // actual row even if the group's own offset is already correct.
      if (delta === undefined && target.group) {
        const group = utils.getRectangleById(target.group);
        if (group.size.height > 0) { delta = ui.px2vp(group.windowOffset.y - top) - 12; }
      }
      if (delta !== undefined && Math.abs(delta) > 1) { this.scroller.scrollBy(0, delta); }
    } catch (_) { /* The host may still be laying out the reply. */ }
    if (step < 12) {
      this.timer = setTimeout(() => this.locate(ui, nav, target, step + 1, exact), 50);
    }
  }
}
