import { A2uiComponentContext, ComponentCatalog } from '@arkgenie/genui';

function fareText(value: Object): string {
  return typeof value === 'number' && value > 0 && value < 10000 ? '¥' + value.toFixed(2) : '待查询';
}

@Builder
function fareBadge(context: A2uiComponentContext): void {
  Row({ space: 8 }) {
    SymbolGlyph($r('sys.symbol.train_ticket')).fontSize(20).fontColor(['#1558BE'])
    Text(typeof context.props['seat'] === 'string' ? context.props['seat'] as string : '座席')
      .fontSize(14).fontColor('#234569').layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
    Text(fareText(context.props['price'])).fontSize(19).fontWeight(FontWeight.Bold).fontColor('#1558BE')
  }
  .padding({ left: 14, right: 14, top: 10, bottom: 10 })
  .width('100%').backgroundColor('#F0F6FF').borderRadius(12)
}

export function createDemoCatalog(): ComponentCatalog {
  const catalog = new ComponentCatalog();
  catalog.registerComponent('FareBadge', wrapBuilder(fareBadge), ['seat', 'price']);
  return catalog;
}
