export interface DemoExample {
  title: string;
  detail: string;
  prompt: string;
  icon: () => Resource;
  color: string;
}

export const markdown: DemoExample[] = [
  {
    title: '混合排版', detail: '表格、任务与公式', prompt: '周六的徒步怎么安排？',
    icon: () => $r('sys.symbol.doc_text'), color: '#1765E9'
  },
  {
    title: '代码块', detail: '高亮、折叠与复制', prompt: '用 TypeScript 估算徒步用时',
    icon: () => $r('sys.symbol.code'), color: '#7155CF'
  }
];

export const cards: DemoExample[] = [
  {
    title: '短片和播客', detail: '弹窗视频与语音导览', prompt: '播放湖边的短片和语音导览',
    icon: () => $r('sys.symbol.play_fill'), color: '#00796B'
  },
  {
    title: '放映设置', detail: '调整音量、亮度和对比度', prompt: '打开我的放映设置',
    icon: () => $r('sys.symbol.slider_vertical_3'), color: '#1765E9'
  },
  {
    title: '表单校验', detail: '核对手机号和邮编', prompt: '我想领取纸质路书',
    icon: () => $r('sys.symbol.checkmark_square'), color: '#7155CF'
  },
  {
    title: '活动报名', detail: '填写表单，验证报名信息', prompt: '我想报名东湖徒步',
    icon: () => $r('sys.symbol.square_and_pencil'), color: '#1765E9'
  },
  {
    title: '路线对比', detail: '切换路线，按偏好推荐', prompt: '帮我对比东湖的两条路线',
    icon: () => $r('sys.symbol.map'), color: '#00866B'
  },
  {
    title: '集合时间', detail: '选择日期和往返时间', prompt: '定一下周末骑行的集合时间',
    icon: () => $r('sys.symbol.calendar_badge_clock'), color: '#D76B1B'
  },
  {
    title: '徒步清单', detail: '勾选装备，查看打包进度', prompt: '列一份徒步装备清单',
    icon: () => $r('sys.symbol.checkmark_square'), color: '#00866B'
  },
  {
    title: '高铁车次', detail: '弹窗核对行程，提交与重试', prompt: '武汉到长沙有哪些高铁？',
    icon: () => $r('sys.symbol.train_ticket'), color: '#1765E9'
  },
  {
    title: '双卡片', detail: '同时核对装备和车次', prompt: '帮我核对装备和车次',
    icon: () => $r('sys.symbol.rectangle_on_rectangle'), color: '#7155CF'
  }
];

export function exampleTitle(prompt: string): string {
  return markdown.find(item => item.prompt === prompt)?.title ?? cards.find(item => item.prompt === prompt)?.title ?? '对话';
}
