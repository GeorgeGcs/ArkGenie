/** 时间戳与随机数生成的本地消息 ID。 */

export function genId(prefix: string): string {
  const rand = Math.floor(Math.random() * 0xFFFFFF).toString(16);
  return `${prefix}_${Date.now().toString(36)}_${rand}`;
}
