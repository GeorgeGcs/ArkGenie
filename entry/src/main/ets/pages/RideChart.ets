/*
 * Chart setup and axis formatters adapted from AGenUI's HarmonyOS
 * CustomChartComponent.ets (Apache-2.0). Only a local four-stop series
 * reaches MPChart. The library itself has no dependency on the chart kit.
 */
import { A2uiComponentContext, A2uiTheme, ComponentCatalog } from '@arkgenie/genui';
import {
  AxisBase, BarChart, BarChartModel, BarData, BarDataSet, BarEntry, EntryOhos, JArrayList,
  LineChart, LineChartModel, LineData, LineDataSet, Mode, PieChart, PieChartModel,
  PieData, PieDataSet, PieEntry, ViewPortHandler, XAxisPosition
} from '@ohos/mpchart';
import { RIDE_CATALOG, RIDE_LABELS, rideSeries } from '../config/RidePlan';

const COLORS: number[] = [0xFF2273CC, 0xFF068578, 0xFF7652BC, 0xFFBD561A];

function color(hex: string): number {
  return Number.parseInt('FF' + hex.slice(1), 16);
}

function setup(model: BarChartModel | LineChartModel | PieChartModel): void {
  model.getDescription()?.setEnabled(false);
  model.getLegend()?.setEnabled(false);
  model.setTouchEnabled(false);
}

function axes(model: BarChartModel | LineChartModel, theme: A2uiTheme, max: number): void {
  setup(model);
  const x = model.getXAxis();
  x?.setPosition(XAxisPosition.BOTTOM);
  x?.setDrawGridLines(false);
  x?.setDrawAxisLine(false);
  x?.setGranularity(1);
  x?.setAxisMinimum(-0.5);
  x?.setAxisMaximum(RIDE_LABELS.length - 0.5);
  x?.setLabelCount(RIDE_LABELS.length);
  x?.setTextSize(11);
  x?.setTextColor(color(theme.secondary));
  x?.setValueFormatter({
    getFormattedValue(value: number, _axis: AxisBase): string {
      return RIDE_LABELS[Math.round(value)] ?? '';
    }
  });
  const y = model.getAxisLeft();
  y?.setDrawGridLines(true);
  y?.setGridColor(color(theme.border));
  y?.setDrawAxisLine(false);
  y?.setDrawLabels(false);
  y?.setAxisMinimum(0);
  y?.setAxisMaximum(Math.ceil(max * 1.32));
  y?.setLabelCount(4, true);
  model.getAxisRight()?.setEnabled(false);
  model.setExtraOffsets(0, 6, 0, 6);
}

class Minutes {
  getFormattedValue(value: number, _entry: EntryOhos, _index: number, _viewport: ViewPortHandler): string {
    return Math.round(value) + ' 分';
  }
}

function bars(values: number[], theme: A2uiTheme): BarChartModel {
  const model = new BarChartModel();
  axes(model, theme, Math.max(...values));
  const entries = new JArrayList<BarEntry>();
  values.forEach((value: number, i: number): void => { entries.add(new BarEntry(i, value)); });
  const set = new BarDataSet(entries, '分段用时');
  set.setColorsByVariable(COLORS);
  set.setDrawValues(true);
  set.setValueTextSize(12);
  set.setValueTextColor(color(theme.foreground));
  set.setValueFormatter(new Minutes());
  const sets = new JArrayList<BarDataSet>();
  sets.add(set);
  const data = new BarData(sets);
  data.setTopRadius(6);
  data.setBarWidth(0.5);
  model.setDrawValueAboveBar(true);
  model.setFitBars(false);
  model.setData(data);
  return model;
}

function line(values: number[], theme: A2uiTheme): LineChartModel {
  const model = new LineChartModel();
  axes(model, theme, Math.max(...values));
  const entries = new JArrayList<EntryOhos>();
  values.forEach((value: number, i: number): void => { entries.add(new EntryOhos(i, value)); });
  const set = new LineDataSet(entries, '累计骑行');
  const ink = color(theme.accent);
  set.setLineWidth(2.5);
  set.setColorsByVariable([ink]);
  set.setCircleColor(ink);
  set.setDrawCircles(true);
  set.setCircleRadius(4);
  set.setDrawCircleHole(false);
  set.setMode(Mode.LINEAR);
  set.setDrawValues(true);
  set.setValueTextSize(12);
  set.setValueTextColor(color(theme.foreground));
  set.setValueFormatter(new Minutes());
  const sets = new JArrayList<LineDataSet>();
  sets.add(set);
  model.setData(new LineData(sets));
  return model;
}

function donut(values: number[], theme: A2uiTheme): PieChartModel {
  const model = new PieChartModel();
  setup(model);
  const entries = new JArrayList<PieEntry>();
  values.forEach((value: number, i: number): void => { entries.add(new PieEntry(value, RIDE_LABELS[i])); });
  const set = new PieDataSet(entries, '');
  set.setColorsByVariable(COLORS);
  set.setSliceSpace(2);
  set.setDrawValues(false);
  model.setDrawEntryLabels(false);
  model.setDrawHoleEnabled(true);
  model.setHoleColor(color(theme.card));
  model.setHoleRadius(66);
  model.setTransparentCircleRadius(67);
  model.setRotationEnabled(false);
  model.setCenterText(values.reduce((sum: number, v: number) => sum + v, 0) + ' 分');
  model.setCenterTextSize(15);
  model.setCenterTextColor(color(theme.foreground));
  model.setData(new PieData(set));
  return model;
}

@ComponentV2
struct RouteChart {
  @Require @Param kind: string;
  @Require @Param values: number[];
  @Require @Param theme: A2uiTheme;

  private percent(i: number): string {
    const total = this.values.reduce((sum: number, v: number) => sum + v, 0);
    return (100 * this.values[i] / total).toFixed(1) + '%';
  }

  build() {
    Column() {
      if (this.kind === 'bar') {
        BarChart({ model: bars(this.values, this.theme) })
      } else if (this.kind === 'line') {
        LineChart({ model: line(this.values, this.theme) })
      } else {
        Row({ space: 8 }) {
          Column() {
            PieChart({ model: donut(this.values, this.theme) })
          }.layoutWeight(1).height('100%')
          Column({ space: 8 }) {
            ForEach(RIDE_LABELS, (label: string, index: number) => {
              Row({ space: 6 }) {
                Row().width(8).height(8).borderRadius(4).backgroundColor(COLORS[index])
                Text(label).fontColor(this.theme.foreground).fontSize(13)
                Blank()
                Text(this.percent(index)).fontColor(this.theme.secondary).fontSize(13)
              }.width('100%')
            }, (label: string) => label)
          }.width('51%').constraintSize({ maxWidth: 180 })
        }.width('100%').height('100%')
      }
    }.width('100%').height(152).hitTestBehavior(HitTestMode.None)
      .accessibilityText(this.kind === 'line' ? '累计骑行用时，单位为分钟' :
        (this.kind === 'donut' ? '各路段骑行时间占比' : '分段骑行用时，数据见下方列表'))
  }
}

@Builder
function rideChart(context: A2uiComponentContext): void {
  if (rideSeries(String(context.props['kind']), context.props['speed']).length === 4) {
    RouteChart({ kind: String(context.props['kind']), theme: context.theme ?? new A2uiTheme(),
      values: rideSeries(String(context.props['kind']), context.props['speed']) })
  }
}

function duration(minutes: Object): string {
  const value = Number(minutes);
  return Math.floor(value / 60) + '小时' + (value % 60 ? (value % 60) + '分' : '');
}

@Builder
function rideSummary(context: A2uiComponentContext): void {
  Stack({ alignContent: Alignment.End }) {
    Image($r('app.media.lake_ride')).width('41%').height(82).margin({ bottom: 16 })
      .objectFit(ImageFit.Contain).accessibilityLevel('no')
    Column({ space: 2 }) {
      Text('预计到达绿道南门').fontSize(14).fontColor(context.theme?.secondary)
      Text(String(context.props['eta'])).fontSize(40).fontWeight(FontWeight.Bold)
        .fontColor(context.theme?.foreground)
      Text('骑行 ' + duration(context.props['minutes']) +
        (Number(context.props['rest']) ? ' · 休息 ' + String(context.props['rest']) + '分' : ' · 不休息'))
        .fontSize(13).fontColor(context.theme?.foreground).constraintSize({ maxWidth: '88%' })
    }.width('100%').alignItems(HorizontalAlign.Start).padding({ left: 14, top: 12, bottom: 12 })
  }
  .width('100%').borderRadius(16).clip(true)
  .backgroundColor(context.theme?.background === '#FFFFFF' ? '#E0F4F1' : '#153F40')
}

export function rideCatalog(charts: boolean): ComponentCatalog {
  if (!charts) { return new ComponentCatalog('1.0'); }
  const catalog = new ComponentCatalog('1.0', RIDE_CATALOG);
  catalog.registerComponent('RideSummary', wrapBuilder(rideSummary), ['eta', 'minutes', 'rest']);
  catalog.registerComponent('RideChart', wrapBuilder(rideChart), ['kind', 'speed']);
  return catalog;
}
