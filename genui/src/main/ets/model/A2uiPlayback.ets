/**
 * Playback coordination adapted from A2UIRender CustomAudioPlayer.ets
 * (Copyright 2026 Huawei Device Co., Ltd., Apache-2.0).
 * A chat owns one coordinator for both audio and video. Release the previous
 * owner before starting a new one, even if multiple taps race preparation.
 */
export interface A2uiLocalMedia {
  audio?: string;
  video?: Resource;
}

export type A2uiMediaPolicy = (url: string, kind: string) => boolean | A2uiLocalMedia;

export class A2uiPlayback {
  private generation: number = 0;
  private release?: () => Promise<void>;
  private pending: Promise<void> = Promise.resolve();

  static authorize(url: string, video: boolean, policy: A2uiMediaPolicy): boolean | A2uiLocalMedia {
    if (url.length > 8192 || /[\s\u0000-\u001f\u007f\\<>]/.test(url)) { return false; }
    const origin = /^https:\/\/(?:[^\[\]\/?#@:%]+|\[[0-9a-f:.]+\])(?::(\d{1,5}))?(?:[/?#]|$)/i.exec(url);
    if (!origin || (origin[1] && (Number(origin[1]) < 1 || Number(origin[1]) > 65535))) { return false; }
    try {
      const result = policy(url, video ? 'video' : 'audio');
      if (typeof result === 'boolean') { return result; }
      if (video) { return result.video ? result : false; }
      const path = result.audio;
      return path && !path.startsWith('/') && !path.includes('..') && !/[:\\\0]/.test(path) ? result : false;
    } catch (_) { return false; }
  }

  claim(release: () => Promise<void>): number {
    this.stop();
    this.release = release;
    return this.generation;
  }

  async ready(token: number): Promise<boolean> {
    await this.pending;
    return this.current(token);
  }

  current(token: number): boolean {
    return token === this.generation && this.release !== undefined;
  }

  stop(token?: number): void {
    if (token !== undefined && !this.current(token)) { return; }
    this.generation++;
    const release = this.release;
    this.release = undefined;
    if (release) {
      const previous = this.pending;
      const closing = release();
      this.pending = Promise.all([previous, closing]).then(() => {}).catch(() => {});
    }
  }
}

export function mediaTime(seconds: number): string {
  const n = Number.isFinite(seconds) ? Math.max(0, Math.floor(seconds)) : 0;
  return String(Math.floor(n / 60)).padStart(2, '0') + ':' + String(n % 60).padStart(2, '0');
}
