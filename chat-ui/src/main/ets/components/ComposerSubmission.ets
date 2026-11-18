/** 提交成功后才清空草稿；与 ArkUI 无关，供键盘和按钮共用。 */
export function submitComposerDraft(draft: string, isGenerating: boolean,
  send: (text: string) => boolean): string {
  if (isGenerating || draft.trim().length === 0) {
    return draft;
  }
  return send(draft.trim()) ? '' : draft;
}
