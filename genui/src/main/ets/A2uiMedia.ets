/**
 * ArkUI Video and AVPlayer bindings adapted from A2UIRender CustomVideo and
 * CustomAudioPlayer (Huawei Device Co., Ltd., Apache-2.0).
 * Only a foreground, user-initiated play request can create a player.
 */
import { ApplicationStateChangeCallback, common } from '@kit.AbilityKit';
import { A2uiMediaPolicy, A2uiPlayback, mediaTime } from './model/A2uiPlayback';
import { A2uiTheme } from './model/A2uiAppearance';
import { AudioTrack } from './AudioTrack';

class VideoSession {
  readonly controller: VideoController = new VideoController();
  readonly src: string | Resource;
  readonly token: number;

  constructor(src: string | Resource, token: number) {
    this.src = src;
    this.token = token;
  }
}

@ComponentV2
export struct A2uiMedia {
  @Param theme: A2uiTheme = new A2uiTheme();
  @Param poster: string = '';
  @Require @Param url: string;
  @Require @Param video: boolean;
  @Require @Param description: string;
  @Require @Param allowMedia: A2uiMediaPolicy;
  @Require @Param playback: A2uiPlayback;
  @Require @Param ready: boolean;
  @Local private status: string = 'idle';
  @Local private elapsed: number = 0;
  @Local private duration: number = 0;
  @Local private movie: VideoSession | undefined = undefined;
  private audio?: AudioTrack;
  private running?: A2uiPlayback;
  private token: number = -1;
  private timer: number = -1;
  private dragging: boolean = false;
  private application?: common.ApplicationContext;
  private lifecycle: ApplicationStateChangeCallback = {
    onApplicationForeground: () => {},
    onApplicationBackground: () => { this.stop(); }
  };

  aboutToDisappear(): void { this.stop(); }

  @Monitor('ready', 'url', 'video', 'playback', 'allowMedia')
  reset(): void {
    this.stop();
    this.status = 'idle';
    this.elapsed = 0;
    this.duration = 0;
  }

  @Computed
  get available(): boolean {
    return this.ready && A2uiPlayback.authorize(this.url, this.video, this.allowMedia) !== false;
  }

  private stop(): void { this.running?.stop(this.token); }

  private async release(): Promise<void> {
    clearTimeout(this.timer);
    this.running = undefined;
    this.dragging = false;
    if (this.application) {
      try { this.application.off('applicationStateChange', this.lifecycle); } catch (_) {}
      this.application = undefined;
    }
    const audio = this.audio;
    const movie = this.movie;
    this.movie = undefined;
    this.audio = undefined;
    this.status = 'idle';
    this.elapsed = 0;
    this.duration = 0;
    if (movie) {
      try { movie.controller.stop(); } catch (_) {}
    }
    if (audio) { await audio.release(); }
  }

  private current(token: number): boolean {
    return this.token === token && this.running?.current(token) === true;
  }

  private update(token: number, state: string): void {
    if (!this.current(token)) { return; }
    if (state === 'playing' || state === 'paused') {
      clearTimeout(this.timer);
    } else if (state === 'completed' || state === 'error') {
      const length = this.duration;
      this.stop();
      if (state === 'completed') {
        this.duration = length;
        this.elapsed = length;
      }
    }
    this.status = state;
  }

  private progress(token: number, seconds: number, duration: number): void {
    if (!this.current(token) || !Number.isFinite(seconds)) { return; }
    if (Number.isFinite(duration) && duration > 0) { this.duration = duration; }
    if (!this.dragging) { this.elapsed = Math.max(0, seconds); }
  }

  private async start(): Promise<void> {
    if (!this.ready || this.status === 'loading') { return; }
    const manager = this.playback;
    const token = manager.claim(() => this.release());
    this.running = manager;
    this.token = token;
    this.elapsed = 0;
    this.duration = 0;
    this.status = 'loading';
    try {
      const context = this.getUIContext().getHostContext();
      if (!context) { throw new Error('Missing ability context'); }
      this.application = context.getApplicationContext();
      this.application.on('applicationStateChange', this.lifecycle);
      this.timer = setTimeout(() => this.update(token, 'error'), 15000);
      if (!(await manager.ready(token)) || !this.current(token)) { return; }
      const source = A2uiPlayback.authorize(this.url, this.video, this.allowMedia);
      if (source === false || !this.ready) { this.update(token, 'error'); return; }
      if (this.video) {
        this.movie = new VideoSession(source === true ? this.url : source.video as Resource, token);
      } else {
        this.audio = new AudioTrack({
          state: (state: string) => this.update(token, state),
          progress: (seconds: number, duration: number) => this.progress(token, seconds, duration),
          failed: () => this.update(token, 'error')
        });
        await this.audio.start(this.url, source === true ? '' : source.audio as string, context.resourceManager);
      }
    } catch (_) { this.update(token, 'error'); }
  }

  private toggle(): void {
    if (!this.available || this.status === 'loading') { return; }
    try {
      if (this.audio) { this.audio.toggle(); }
      else if (this.movie) {
        if (this.status === 'playing') { this.movie.controller.pause(); }
        else { this.movie.controller.start(); }
      } else { this.start(); }
    } catch (_) { this.update(this.token, 'error'); }
  }

  private seek(seconds: number, mode: SliderChangeMode): void {
    if (!this.running || this.duration <= 0) { return; }
    this.elapsed = Math.max(0, Math.min(this.duration, seconds));
    this.dragging = mode === SliderChangeMode.Begin || mode === SliderChangeMode.Moving;
    if (this.dragging) { return; }
    try {
      if (this.audio) { this.audio.seek(this.elapsed); }
      if (this.movie) { this.movie.controller.setCurrentTime(this.elapsed); }
    } catch (_) { this.update(this.token, 'error'); }
  }

  @Computed
  get action(): string {
    if (this.status === 'loading') { return '加载中'; }
    if (this.status === 'error') { return '重试'; }
    if (this.status === 'completed') { return '重播'; }
    if (this.status === 'playing') { return '暂停'; }
    if (this.status === 'paused') { return '继续'; }
    return '播放';
  }

  @Builder
  screen(): void {
    Stack() {
      if (this.movie) {
        ForEach([this.movie], (session: VideoSession) => {
          Video({ src: session.src, controller: session.controller })
            .width('100%').height('100%').objectFit(ImageFit.Contain)
            .autoPlay(false).controls(false)
            .onPrepared((event: PreparedInfo) => {
              if (this.current(session.token)) {
                this.progress(session.token, 0, event.duration);
                session.controller.start();
              }
            })
            .onStart(() => this.update(session.token, 'playing'))
            .onPause(() => this.update(session.token, 'paused'))
            .onFinish(() => this.update(session.token, 'completed'))
            .onUpdate((event: PlaybackInfo) => this.progress(session.token, event.time, this.duration))
            .onSeeked((event: PlaybackInfo) => this.progress(session.token, event.time, this.duration))
            .onError(() => this.update(session.token, 'error'))
        }, (session: VideoSession) => String(session.token))
      } else if (this.status === 'loading') {
        LoadingProgress().width(32).height(32).color(Color.White)
      } else {
        if (this.poster) {
          Image(this.poster).objectFit(ImageFit.Cover).width('100%').height('100%').accessibilityLevel('no')
        }
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.play_fill')).fontSize(24).fontColor([Color.White])
        }
        .width(54).height(54).backgroundColor(this.poster ? '#80000000' : '#30FFFFFF').accessibilityText(this.action + '视频')
        .onClick(() => this.toggle())
      }
    }
    .width('100%').aspectRatio(16 / 9).backgroundColor('#152538').borderRadius(14).clip(true)
  }

  build() {
    Column({ space: 10 }) {
      if (this.description) {
        Text(this.description).fontSize(15).fontColor(this.theme.foreground).fontWeight(FontWeight.Medium).width('100%')
      }
      if (this.available) {
        if (this.video) { this.screen() }
        Row({ space: 12 }) {
          Button({ type: ButtonType.Circle }) {
            if (this.status === 'loading') {
              LoadingProgress().width(20).height(20).color(Color.White)
            } else {
              SymbolGlyph(this.status === 'playing' ? $r('sys.symbol.pause_fill') : $r('sys.symbol.play_fill'))
                .fontSize(19).fontColor([Color.White])
            }
          }
          .accessibilityText(this.action + (this.video ? '视频' : '音频'))
          .width(42).height(42).backgroundColor(this.theme.primary)
          .enabled(this.status !== 'loading').onClick(() => this.toggle())
          Column() {
            Row() {
              Text(this.action).fontSize(13).fontColor(this.theme.accent).onClick(() => this.toggle())
              Blank()
              Text(mediaTime(this.elapsed) + ' / ' + mediaTime(this.duration))
                .fontSize(12).fontColor(this.theme.secondary).fontFamily('monospace')
            }.width('100%')
            Slider({
              min: 0, max: Math.max(1, this.duration), step: 0.1, value: this.elapsed
            }).width('100%').height(28).blockSize({ width: 14, height: 14 })
              .selectedColor(this.theme.primary).trackColor(this.theme.border)
              .enabled(this.duration > 0 && (this.status === 'playing' || this.status === 'paused'))
              .onChange((value: number, mode: SliderChangeMode) => this.seek(value, mode))
          }.layoutWeight(1)
        }.width('100%')
        if (this.status === 'error') {
          Text('暂时无法播放，请检查资源后重试。').fontColor(this.theme.danger).fontSize(13).width('100%')
        }
      } else {
        Text(!this.ready ? '内容接收中' : (this.video ? '视频未授权' : '音频未授权'))
          .fontSize(14).fontColor(this.theme.secondary).width('100%')
      }
    }
    .padding(14).width('100%').backgroundColor(this.theme.field).borderRadius(16)
    .onVisibleAreaChange([0], (visible: boolean) => { if (!visible) { this.stop(); } })
  }
}
