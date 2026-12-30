/**
 * Adapted from A2UIRender CustomAudioPlayer.ets (Apache-2.0).
 * Copyright (c) 2026 Huawei Device Co., Ltd.
 * Each instance represents one user-initiated source. A late createAVPlayer()
 * or state event must never start playback on a recycled card.
 */
import { media } from '@kit.MediaKit';
import { resourceManager } from '@kit.LocalizationKit';

export interface AudioListener {
  state: (state: media.AVPlayerState) => void;
  progress: (seconds: number, duration: number) => void;
  failed: () => void;
}

export class AudioTrack {
  private player?: media.AVPlayer;
  private resources?: resourceManager.ResourceManager;
  private path: string = '';
  private closed: boolean = false;
  private listener: AudioListener;

  constructor(listener: AudioListener) { this.listener = listener; }

  async start(url: string, path: string, resources?: resourceManager.ResourceManager): Promise<void> {
    if (this.closed) { return; }
    try {
      if (!canIUse('SystemCapability.Multimedia.Media.Core') ||
        !canIUse('SystemCapability.Multimedia.Media.AVPlayer')) {
        this.error();
        return;
      }
      const player = await media.createAVPlayer();
      if (!player) { this.error(); return; }
      if (this.closed) { await player.release(); return; }
      this.player = player;
      this.listen(player);
      if (path) {
        if (!resources) { throw new Error('Missing resource manager'); }
        const file = resources.getRawFdSync(path);
        this.resources = resources;
        this.path = path;
        player.fdSrc = { fd: file.fd, offset: file.offset, length: file.length };
      } else {
        player.url = url;
      }
    } catch (_) { this.error(); }
  }

  private listen(player: media.AVPlayer): void {
    player.on('stateChange', (state: media.AVPlayerState) => {
      if (player !== this.player) { return; }
      if (state === 'initialized') {
        player.prepare().catch(() => this.error());
      } else if (state === 'prepared') {
        this.position(0);
        player.play().catch(() => this.error());
      } else if (state === 'error') {
        this.error();
      } else if (state === 'playing' || state === 'paused' || state === 'completed') {
        this.listener.state(state);
      }
    });
    player.on('timeUpdate', (time: number) => this.position(time));
    player.on('seekDone', (time: number) => this.position(time));
    player.on('durationUpdate', () => {
      if (player === this.player) { this.position(player.currentTime); }
    });
    player.on('error', () => this.error());
  }

  private position(time: number): void {
    if (this.player) { this.listener.progress(time / 1000, this.player.duration / 1000); }
  }

  private error(): void {
    if (!this.closed) { this.listener.failed(); }
  }

  toggle(): void {
    const player = this.player;
    if (!player) { return; }
    if (player.state === 'playing') { player.pause().catch(() => this.error()); }
    else if (player.state === 'paused') { player.play().catch(() => this.error()); }
  }

  seek(seconds: number): void {
    try {
      if (canIUse('SystemCapability.Multimedia.Media.Core')) {
        this.player?.seek(Math.floor(seconds * 1000), media.SeekMode.SEEK_CLOSEST);
      }
    } catch (_) { this.error(); }
  }

  async release(): Promise<void> {
    if (this.closed) { return; }
    this.closed = true;
    const player = this.player;
    this.player = undefined;
    try { await player?.release(); } catch (_) {}
    if (this.path) {
      try { this.resources?.closeRawFdSync(this.path); } catch (_) {}
    }
  }
}
