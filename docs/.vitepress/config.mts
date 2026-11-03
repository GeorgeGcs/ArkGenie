import { defineConfig } from 'vitepress'

export default defineConfig({
  lang: 'zh-CN',
  title: 'ArkGenie',
  description: 'HarmonyOS 对话与声明式 UI 组件库',
  themeConfig: {
    nav: [
      { text: '指南', link: '/guide/quick-start' },
      { text: 'API', link: '/guide/api' }
    ],
    sidebar: [
      { text: '开始使用', items: [{ text: '快速开始', link: '/guide/quick-start' }, { text: 'API 概览', link: '/guide/api' }, { text: 'Preferences 持久化', link: '/guide/storage' }] },
      { text: '生成式 UI', items: [{ text: '消息格式与组件目录', link: '/guide/a2ui' }] }
    ]
  }
})
