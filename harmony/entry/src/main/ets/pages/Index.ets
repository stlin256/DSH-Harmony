import { RemotePanel } from '../remote/RemotePanel';
import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { util } from '@kit.ArkTS';
import { KeyboardAvoidMode } from '@kit.ArkUI';
import { webview } from '@kit.ArkWeb';
import { http } from '@kit.NetworkKit';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { picker } from '@kit.CoreFileKit';
import { PocketBridge } from '../services/PocketBridge';
import { WindowAppearance } from '../services/WindowAppearance';
import { NativeHarnessClient } from '../services/NativeHarnessClient';
import { NativeWorkspace } from '../components/NativeWorkspace';
import { NativeSettings } from '../components/NativeSettings';
import { NativeExperience } from '../services/NativeExperience';
import { PushKitAdapter } from 'entry/PushKitAdapter';
import { NativeMetadataCache } from '../services/NativeMetadataCache';
import { NativeTranscriptCache } from '../services/NativeTranscriptCache';
import { NativeAttachmentCache } from '../services/NativeAttachmentCache';
import { NativeWorkspaceCache } from '../services/NativeWorkspaceCache';
import { NativeMotion } from '../services/NativeMotion';
import { StoreShowcaseClient } from '../services/StoreShowcaseClient';
import { ProductCapabilities } from 'entry/ProductCapabilities';
import { NativeLaunchFlow, NativeLaunchPhase } from '../services/NativeLaunchFlow';
import { NativeLaunchSurface } from '../components/NativeLaunchSurface';
import { UiModePreference } from '../services/UiModePreference';
import { NativeDesign } from '../services/NativeDesign';

@Entry
@Component
struct Index {
  private controller: webview.WebviewController = new webview.WebviewController();
  private context: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
  private store: preferences.Preferences | null = null;
  private bridge: PocketBridge | null = null;
  private presentation: string = '';
  private nativeClient: NativeHarnessClient = new NativeHarnessClient('');
  private showcase: boolean = false;
  @StorageLink('systemDark') @Watch('applyNativeTheme') private systemDark: boolean = false;
  @StorageLink('nativeThemeMode') @Watch('applyNativeTheme') private nativeThemeMode: string = 'system';
  @StorageLink('uiMode') @Watch('modeChanged') private uiMode: string = 'native';
  @StorageLink('nativeAuthRevision') @Watch('authenticated') private authRevision: number = 0;
  @State private authSurface: boolean = false;
  @State @Watch('settingsChanged') private nativeSettings: boolean = false;
  @State private settingsCached: boolean = false;
  @State private settingsLayer: boolean = false;
  @State private settingsOpacity: number = 0;
  @State private settingsShift: number = 16;
  @State private connectionManager: boolean = false;
  @StorageLink('nativeTitleHeight') private titleHeight: number = 56;
  @StorageLink('nativeDark') private nativeDark: boolean = false;
  @StorageLink('nativeAppActive') @Watch('activityChanged') private appActive: boolean = true;
  @StorageLink('pocketForegroundRevision') @Watch('resumePage') private foregroundRevision: number = 0;
  @StorageLink('requestedPocketRoute') @Watch('openPocketRoute') private requestedPocketRoute: string = '';
  @State private origin: string = '';
  private authOrigin: string = '';
  private proxyAuth: boolean = false;
  @State private address: string = '';
  @State private mode: string = 'native';
  @State private accessKey: string = '';
  @State private ready: boolean = false;
  @State private busy: boolean = false;
  @State private error: string = '';
  @State private progress: number = 0;
  @State private launchPhase: string = NativeLaunchPhase.booting;
  @State private launchOpacity: number = 1;
  @State private launchError: string = '';
  @State private onboardingSeen: boolean = false;
  @State private iterationNoticeSeen: boolean = false;
  private launchStartedAt: number = 0;
  private settingsExitTimer: number = -1;
  private launchFinishTimer: number = -1;
  private launchGeneration: number = 0;
  private exitGestureArmedAt: number = 0;
  @StorageLink('requestedSession') @Watch('openNotification') private requestedSession: string = '';
  @State private nativeRequestedSession: string = '';

  @State private remoteVisible: boolean = false;
  private remoteFixture: string = '';
  private remotePanel?: RemotePanel;

  aboutToAppear(): void {
    this.applyKeyboardAvoidMode();
    this.launchStartedAt = Date.now();
    this.launchPhase = NativeLaunchPhase.booting;
    this.initialize().catch((error: Error) => {
      this.failLaunch(error.message || '启动失败');
    });
  }

  aboutToDisappear(): void {
    clearTimeout(this.settingsExitTimer);
    this.cancelLaunchFinish();
  }

  private async initialize(): Promise<void> {
    this.presentation = util.TextDecoder.create('utf-8').decodeToString(
      await this.context.resourceManager.getRawFileContent('presentation.js'));
    this.store = await preferences.getPreferences(this.context, { name: 'dsh-pocket' });
    if (AppStorage.get<boolean>('storeShowcase') === true) {
      this.showcase = true;
      if (AppStorage.get<string>('storeShowcaseScreen') === 'remote') {
        this.remoteFixture = AppStorage.get<string>('storeShowcaseState') || 'remote-login';
        this.remoteVisible = true;
      }
      this.uiMode = 'native';
      this.applyKeyboardAvoidMode();
      AppStorage.setOrCreate<boolean>('nativeUserReduceMotion',
        AppStorage.get<boolean>('showcaseReduceMotion') === true);
      AppStorage.setOrCreate<boolean>('nativeReduceTransparency',
        AppStorage.get<boolean>('showcaseReduceTransparency') === true);
      const showcaseTheme = AppStorage.get<string>('storeShowcaseTheme');
      this.nativeThemeMode = showcaseTheme === 'dark' || showcaseTheme === 'light' ? showcaseTheme : 'system';
      this.nativeClient = new StoreShowcaseClient(
        AppStorage.get<string>('storeShowcaseState') || 'completed');
      this.address = '';
      this.origin = '';
      this.error = '';
      this.ready = true;
      this.settingsCached = true;
      if (AppStorage.get<string>('storeShowcaseScreen') === 'launch') {
        this.ready = false;
        this.settingsCached = false;
        this.launchOpacity = 1;
        this.launchPhase = NativeLaunchPhase.iterationNotice;
        this.applyNativeTheme();
        return;
      }
      this.launchOpacity = 0;
      this.launchPhase = NativeLaunchPhase.hidden;
      this.applyNativeTheme();
      if (AppStorage.get<string>('storeShowcaseScreen') === 'settings') this.openSettings();
      this.openNotification();
      return;
    }
    const savedMode = this.store.hasSync(UiModePreference.MODE_KEY) ?
      this.store.getSync(UiModePreference.MODE_KEY, '') as string : '';
    const modeResolution = UiModePreference.resolve(savedMode,
      this.store.getSync(UiModePreference.MIGRATED_KEY, false) === true);
    this.uiMode = modeResolution.mode;
    this.applyKeyboardAvoidMode();
    if (modeResolution.shouldPersist) {
      this.store.putSync(UiModePreference.MODE_KEY, modeResolution.mode);
      if (modeResolution.shouldMigrate) {
        this.store.putSync(UiModePreference.MIGRATED_KEY, true);
      }
      await this.store.flush();
    }
    this.address = this.store.getSync('origin', '') as string;
    this.onboardingSeen = this.store.getSync('onboardingSeen', false) === true;
    this.iterationNoticeSeen = this.store.getSync('iterationNoticeSeen', false) === true;
    const savedLoginMode = this.store.getSync('mode', 'native') as string;
    this.mode = ProductCapabilities.supportsPasskey && savedLoginMode === 'passkey' ? 'passkey' : 'native';
    if (!ProductCapabilities.supportsPasskey && savedLoginMode === 'passkey') {
      this.store.putSync('mode', 'native');
      await this.store.flush();
    }
    const next = this.normalize(this.address);
    const phase = NativeLaunchFlow.initialPhase(
      next.length > 0, this.onboardingSeen, this.iterationNoticeSeen);
    if (phase === NativeLaunchPhase.iterationNotice) {
      await this.revealLaunch();
      this.launchPhase = NativeLaunchPhase.iterationNotice;
      return;
    }
    if (phase === NativeLaunchPhase.intro) {
      await this.revealLaunch();
      this.launchPhase = NativeLaunchPhase.intro;
      return;
    }
    this.launchPhase = NativeLaunchPhase.restoring;
    try {
      await this.connect(true);
      await this.revealLaunch();
      if (this.uiMode !== 'native' || this.authSurface) this.finishLaunch();
    } catch (error) {
      await this.revealLaunch();
      this.failLaunch(NativeLaunchFlow.safeMessage(
        error instanceof Error ? error : null, '无法恢复上次连接'));
    }
  }

  private async revealLaunch(): Promise<void> {
    const minimum = NativeExperience.reducedMotion() ? 80 : 520;
    const remaining = minimum - (Date.now() - this.launchStartedAt);
    if (remaining > 0) {
      await new Promise<void>((resolve: () => void): void => {
        setTimeout(resolve, remaining);
      });
    }
  }

  private failLaunch(message: string): void {
    this.ready = false;
    this.busy = false;
    this.error = '';
    const value = NativeLaunchFlow.safeMessage(null, message);
    this.setLaunchError(value, NativeLaunchFlow.needsLogin(value)
      ? NativeLaunchPhase.login : NativeLaunchPhase.error);
    this.applyNativeTheme();
  }

  private setLaunchError(message: string, phase: string = ''): void {
    NativeMotion.animate(this.getUIContext(), 'micro', (): void => {
      this.launchError = message;
      if (phase) this.launchPhase = phase;
    });
  }

  private attemptConnect(): void {
    if (this.busy) return;
    const failurePhase = this.launchPhase === NativeLaunchPhase.error
      ? NativeLaunchPhase.error : NativeLaunchPhase.login;
    this.setLaunchError('');
    this.connect(false).then((): void => {
      if (this.uiMode === 'native' && !this.authSurface) {
        this.launchPhase = NativeLaunchPhase.restoring;
        this.applyNativeTheme();
      } else {
        this.finishLaunch();
      }
    }).catch((error: Error): void => {
      const value = NativeLaunchFlow.safeMessage(error, '连接失败');
      this.setLaunchError(value, NativeLaunchFlow.needsLogin(value)
        ? NativeLaunchPhase.login : failurePhase);
    });
  }

  private async setOnboardingSeen(value: boolean): Promise<void> {
    this.onboardingSeen = value;
    this.store?.putSync('onboardingSeen', value);
    try { await this.store?.flush(); } catch (_) {}
  }

  private async setIterationNoticeSeen(value: boolean): Promise<void> {
    this.iterationNoticeSeen = value;
    this.store?.putSync('iterationNoticeSeen', value);
    try { await this.store?.flush(); } catch (_) {}
  }

  private async confirmIterationNotice(): Promise<void> {
    await this.setIterationNoticeSeen(true);
    if (this.showcase) {
      NativeMotion.animate(this.getUIContext(), 'brand', (): void => {
        this.launchError = '';
        this.launchPhase = NativeLaunchPhase.intro;
      });
      return;
    }
    const next = this.normalize(this.address);
    const phase = NativeLaunchFlow.afterPreferences(next.length > 0, this.onboardingSeen);
    NativeMotion.animate(this.getUIContext(), 'brand', (): void => {
      this.launchError = '';
      this.launchPhase = phase;
    });
    if (phase === NativeLaunchPhase.restoring) {
      this.connect(true).then((): void => {
        if (this.uiMode !== 'native' || this.authSurface) this.finishLaunch();
      }).catch((error: Error): void => {
        this.failLaunch(NativeLaunchFlow.safeMessage(error, '无法恢复上次连接'));
      });
    }
  }

  private skipOnboarding(): void {
    this.setOnboardingSeen(true).catch((): void => {});
    NativeMotion.animate(this.getUIContext(), 'brand', (): void => {
      this.launchError = '';
      this.launchPhase = NativeLaunchPhase.login;
    });
  }

  private openGuide(): void {
    NativeMotion.animate(this.getUIContext(), 'brand', (): void => {
      this.launchPhase = NativeLaunchPhase.guide;
    });
  }

  private backGuide(): void {
    NativeMotion.animate(this.getUIContext(), 'brand', (): void => {
      this.launchPhase = NativeLaunchPhase.intro;
    });
  }

  private openInstallDetails(): void {
    NativeMotion.animate(this.getUIContext(), 'navigation', (): void => {
      this.launchPhase = NativeLaunchPhase.install;
    });
  }

  private closeInstallDetails(): void {
    NativeMotion.animate(this.getUIContext(), 'navigation', (): void => {
      this.launchPhase = NativeLaunchPhase.guide;
    });
  }

  private finishGuide(): void {
    this.skipOnboarding();
  }

  private cancelLaunchFinish(): void {
    this.launchGeneration++;
    clearTimeout(this.launchFinishTimer);
    this.launchFinishTimer = -1;
  }

  private finishLaunch(): void {
    this.cancelLaunchFinish();
    const generation = this.launchGeneration;
    this.launchError = '';
    this.setOnboardingSeen(true).catch((): void => {});
    this.launchPhase = NativeLaunchPhase.entering;
    this.launchOpacity = 1;
    NativeMotion.animate(this.getUIContext(), 'surface', (): void => {
      this.launchOpacity = 0;
    });
    this.launchFinishTimer = setTimeout((): void => {
      if (generation !== this.launchGeneration || this.launchPhase !== NativeLaunchPhase.entering) return;
      this.launchPhase = NativeLaunchPhase.hidden;
      this.launchOpacity = 0;
      this.applyNativeTheme();
    }, NativeMotion.enabled() ? NativeMotion.duration('surface') + 20 : 0);
    this.applyNativeTheme();
  }

  private normalize(input: string): string {
    const value = input.trim().replace(/\/+$/, '').toLowerCase();
    if (!/^https?:\/\/(?:[a-z0-9](?:[a-z0-9.-]*[a-z0-9])?|\[[0-9a-f:]+\])(?::[0-9]{1,5})?$/.test(value)) return '';
    const port = value.match(/:([0-9]+)$/);
    if (port && (Number(port[1]) < 1 || Number(port[1]) > 65535)) return '';
    if (!this.loopbackHttp(value)) return '';
    return value;
  }

  /** Cleartext is only safe on the device itself: the access key, session
   * cookie and live transcript must never cross the network unencrypted. */
  private loopbackHttp(value: string): boolean {
    const match = /^http:\/\/(\[[0-9a-f:]+\]|[a-z0-9](?:[a-z0-9.-]*[a-z0-9])?)(?::[0-9]{1,5})?$/.exec(value);
    if (!match) return true;
    const host = match[1];
    return host === 'localhost' || host === '[::1]' || host === '[::ffff:127.0.0.1]' || /^127\./.test(host);
  }

  private async connect(restoring: boolean = false): Promise<void> {
    if (!this.loopbackHttp(this.address.trim().toLowerCase())) {
      throw new Error('HTTP 仅限本机地址，远程服务请使用 HTTPS');
    }
    const next = this.normalize(this.address);
    if (!next) throw new Error('请输入有效的服务地址');
    if (!ProductCapabilities.supportsPasskey && this.mode === 'passkey') this.mode = 'native';
    if (this.mode === 'passkey' && !next.startsWith('https://')) throw new Error('Passkey 登录需要 HTTPS');
    this.busy = true;
    try {
      if (this.origin && this.origin !== next) throw new Error('请先退出当前连接');
      this.origin = next;
      const reviewOrigin = this.normalize(ProductCapabilities.storeReviewOrigin);
      const storedReview = ProductCapabilities.supportsStoreReview &&
        next === reviewOrigin &&
        this.store?.getSync('storeReviewMode', false) === true;
      if (storedReview || await this.storeReviewCredentialMatches(next, this.accessKey)) {
        await this.activateStoreReview(next);
        return;
      }
      this.nativeClient = new NativeHarnessClient(next);
      let state = await this.nativeClient.state();
      if (this.mode === 'native') {
        if (state.mode !== 'host') throw new Error('此服务需要 Passkey 登录');
        if (!state.authenticated) {
          if (!this.accessKey.trim()) throw new Error(restoring ? '上次登录已失效，请重新连接' : '请输入访问密钥');
          await this.nativeClient.loginNative(this.accessKey.trim());
          state = await this.nativeClient.state();
          if (!state.authenticated) throw new Error('登录失败，请检查访问密钥');
        }
      } else if (state.mode !== 'proxy' && state.mode !== 'passkey') throw new Error('此服务未启用 Passkey 登录');
      this.proxyAuth = state.mode === 'proxy';
      this.authOrigin = this.proxyAuth ? this.normalize(state.authOrigin) : '';
      if (this.authOrigin && !this.authOrigin.startsWith('https://')) throw new Error('认证服务需要 HTTPS');
      if (this.proxyAuth && !this.authOrigin) throw new Error('网关未提供有效的认证服务地址');
      if (this.mode === 'passkey') {
        this.authSurface = true;
        AppStorage.setOrCreate<boolean>('nativeAuthSurface', true);
      }
      this.bridge = new PocketBridge(this.context, this.controller, next, async (): Promise<void> => {
        await this.resetConnectionState();
      });
      this.store?.putSync('origin', next);
      this.store?.putSync('mode', this.mode);
      await this.store?.flush();
      this.error = '';
      this.accessKey = '';
      this.ready = true;
      // Mount the settings tree while hidden so the first open paints from cache.
      this.settingsCached = true;
      if (this.uiMode === 'native') this.openPocketRoute();
      if (this.uiMode === 'native' && !this.authSurface) this.openNotification();
      this.applyNativeTheme();
    } catch (error) {
      this.origin = ''; this.ready = false;
      throw new Error(error instanceof Error ? error.message : '连接失败');
    } finally { this.busy = false; }
  }

  private async storeReviewCredentialMatches(origin: string, credential: string): Promise<boolean> {
    if (!ProductCapabilities.supportsStoreReview ||
      origin !== this.normalize(ProductCapabilities.storeReviewOrigin) ||
      !credential.trim()) return false;
    try {
      const md = cryptoFramework.createMd('SHA256');
      const encoder = util.TextEncoder.create();
      await md.update({ data: encoder.encodeInto(origin + '\n' + credential.trim()) });
      const digest = await md.digest();
      let hash = '';
      for (let index = 0; index < digest.data.length; index++) {
        hash += digest.data[index].toString(16).padStart(2, '0');
      }
      return hash.toUpperCase() === ProductCapabilities.storeReviewCredentialSha256.toUpperCase();
    } catch (_) {
      return false;
    }
  }

  private loadStoreReviewPresentation(): void {
    const theme = this.store?.getSync('storeReviewTheme', 'system') as string;
    AppStorage.setOrCreate<string>('storeShowcaseTheme',
      theme === 'dark' || theme === 'light' ? theme : 'system');
    AppStorage.setOrCreate<boolean>('showcaseReduceMotion',
      this.store?.getSync('storeReviewReduceMotion', false) === true);
    AppStorage.setOrCreate<boolean>('showcaseReduceTransparency',
      this.store?.getSync('storeReviewReduceTransparency', false) === true);
    AppStorage.setOrCreate<boolean>('showcaseWidgetDetails',
      this.store?.getSync('storeReviewWidgetDetails', true) === true);
    AppStorage.setOrCreate<boolean>('showcaseBackgroundMonitor',
      this.store?.getSync('storeReviewBackgroundMonitor', false) === true);
    AppStorage.setOrCreate<string>('showcaseNotifyCompleted',
      this.store?.getSync('storeReviewNotifyCompleted', 'quiet') as string);
    AppStorage.setOrCreate<string>('showcaseNotifyFailed',
      this.store?.getSync('storeReviewNotifyFailed', 'standard') as string);
    AppStorage.setOrCreate<string>('showcaseNotifyApproval',
      this.store?.getSync('storeReviewNotifyApproval', 'standard') as string);
    AppStorage.setOrCreate<string>('showcaseNotifyConnection',
      this.store?.getSync('storeReviewNotifyConnection', 'off') as string);
  }

  private async persistStoreReviewValue(key: string, value: string | boolean): Promise<void> {
    this.store?.putSync(key, value);
    try { await this.store?.flush(); } catch (_) {}
  }

  private async clearStoreReviewPresentation(): Promise<void> {
    if (!this.store) return;
    this.store.putSync('storeReviewTheme', 'system');
    this.store.putSync('storeReviewNotifyCompleted', 'quiet');
    this.store.putSync('storeReviewNotifyFailed', 'standard');
    this.store.putSync('storeReviewNotifyApproval', 'standard');
    this.store.putSync('storeReviewNotifyConnection', 'off');
    ['storeReviewReduceMotion', 'storeReviewReduceTransparency',
      'storeReviewBackgroundMonitor'].forEach((key: string): void => {
      this.store?.putSync(key, false);
    });
    this.store.putSync('storeReviewWidgetDetails', true);
    try { await this.store.flush(); } catch (_) {}
  }

  private async activateStoreReview(origin: string): Promise<void> {
    this.showcase = true;
    this.uiMode = 'native';
    this.applyKeyboardAvoidMode();
    this.loadStoreReviewPresentation();
    AppStorage.setOrCreate<boolean>('storeReviewPresentationActive', true);
    AppStorage.setOrCreate<boolean>('nativeUserReduceMotion',
      AppStorage.get<boolean>('showcaseReduceMotion') === true);
    AppStorage.setOrCreate<boolean>('nativeReduceTransparency',
      AppStorage.get<boolean>('showcaseReduceTransparency') === true);
    const reviewTheme = AppStorage.get<string>('storeShowcaseTheme');
    this.nativeThemeMode = reviewTheme === 'dark' || reviewTheme === 'light' ?
      reviewTheme : 'system';
    NativeExperience.changed();
    this.nativeClient = new StoreShowcaseClient('showcase-plan', true);
    this.address = origin;
    this.origin = origin;
    this.authOrigin = '';
    this.proxyAuth = false;
    this.authSurface = false;
    AppStorage.setOrCreate<boolean>('nativeAuthSurface', false);
    this.bridge = null;
    this.error = '';
    this.accessKey = '';
    this.ready = true;
    this.settingsCached = true;
    this.store?.putSync('origin', origin);
    this.store?.putSync('mode', 'native');
    this.store?.putSync('storeReviewMode', true);
    await this.store?.flush();
    if (this.uiMode === 'native') this.openPocketRoute();
    if (this.uiMode === 'native') this.openNotification();
    this.applyNativeTheme();
  }

  private allowed(url: string): boolean {
    return url === this.origin || url.startsWith(this.origin + '/');
  }
  private allowedNavigation(url: string): boolean {
    return this.allowed(url) || (this.authOrigin.length > 0 && (url === this.authOrigin || url.startsWith(this.authOrigin + '/')));
  }
  private async checkAuthentication(): Promise<void> {
    if (!this.proxyAuth || !this.ready || !this.authSurface) return;
    try {
      const state = await this.nativeClient.state();
      if (state.authenticated) await this.invokeNative('nativeAuthenticated', '');
    } catch (_) {}
  }

  private openNotification(): void {
    if (!this.ready || !this.requestedSession) return;
    if (this.uiMode === 'native') {
      if (this.authSurface) return;
      this.connectionManager = false;
      this.hideSettingsImmediately();
      this.nativeRequestedSession = this.requestedSession;
      this.requestedSession = '';
      return;
    }
    if (!this.allowed(this.controller.getUrl())) return;
    // Gateway persists the session hint; it does not invent a Harness SPA route.
    this.controller.loadUrl(this.origin + '/?dshHarmonySession=' + encodeURIComponent(this.requestedSession));
    this.requestedSession = '';
  }

  private resumePage(): void {
    if (!this.ready || (this.uiMode === 'native' && !this.authSurface)) return;
    try {
      if (this.allowed(this.controller.getUrl())) {
        this.controller.runJavaScript('window.__pocketResumeOverview?.()').catch(() => {});
      }
    } catch (_) {}
  }

  private activityChanged(): void {
    if (this.appActive) { this.resumePage(); return; }
    this.nativeClient.pause();
    try { this.controller.runJavaScript('window.__pocketSuspendOverview?.()').catch(() => {}); } catch (_) {}
  }

  private openPocketRoute(): void {
    if (!this.ready || !this.requestedPocketRoute) return;
    if (this.requestedPocketRoute === 'settings') {
      this.openSettings(); this.requestedPocketRoute = ''; return;
    }
    if (this.uiMode === 'native' && !this.authSurface) {
      if (this.requestedPocketRoute !== 'workspace') this.openSettings();
      else this.closeSettings();
      this.requestedPocketRoute = ''; return;
    }
    try { if (!this.allowed(this.controller.getUrl())) return; } catch (_) { return; }
    const route = this.requestedPocketRoute;
    this.requestedPocketRoute = '';
    const path = route === 'workspace' ? '/' : route === 'overview' ? '/pocket/?section=widgets' : '/pocket/';
    this.controller.loadUrl(this.origin + path);
  }

  private modeChanged(): void {
    this.applyKeyboardAvoidMode();
    this.nativeClient.pause();
    this.authSurface = false; AppStorage.setOrCreate<boolean>('nativeAuthSurface', false); this.hideSettingsImmediately();
    this.error = '';
    if (this.uiMode === 'native') {
      this.applyNativeTheme();
      try { this.controller.runJavaScript('window.__pocketSuspendOverview?.()').catch(() => {}); } catch (_) {}
      this.openPocketRoute();
      this.openNotification();
    }
  }
  private applyKeyboardAvoidMode(): void {
    this.getUIContext().setKeyboardAvoidMode(
      this.uiMode === 'native' ? KeyboardAvoidMode.RESIZE : KeyboardAvoidMode.OFFSET);
  }
  private applyNativeTheme(): void {
    const shell = !this.ready || this.launchPhase !== NativeLaunchPhase.hidden ||
      this.nativeSettings || this.connectionManager ||
      (this.uiMode === 'native' && !this.authSurface);
    AppStorage.setOrCreate<boolean>('nativeShellForeground', shell);
    AppStorage.setOrCreate<boolean>('pocketPageThemeKnown', true);
    WindowAppearance.apply(this.nativeThemeMode === 'dark' || (this.nativeThemeMode === 'system' && this.systemDark));
    if (!shell && AppStorage.get<boolean>('nativeWebThemeKnown') === true) WindowAppearance.applyBars(AppStorage.get<boolean>('nativeWebDark') === true);
  }
  private loginSurface(): void {
    this.cancelLaunchFinish();
    this.invokeNative('widgetDisconnected', '').catch(() => {});
    AppStorage.setOrCreate<boolean>('nativeAuthSurface', false);
    this.authSurface = false;
    this.launchError = '';
    this.launchOpacity = 1;
    this.launchPhase = NativeLaunchPhase.login;
    this.applyNativeTheme();
  }
  private authenticated(): void {
    // The auth page and the WebView page-end probe can both report success.
    // Once the auth surface is closed, a late duplicate must not reopen the
    // launch layer: the already-mounted workspace has no second ready event.
    if (this.uiMode !== 'native' || !this.authSurface) return;
    this.authSurface = false;
    AppStorage.setOrCreate<boolean>('nativeAuthSurface', false);
    this.openNotification();
    if (this.launchPhase === NativeLaunchPhase.entering ||
      this.launchPhase === NativeLaunchPhase.hidden) {
      this.launchOpacity = 1;
      this.launchPhase = NativeLaunchPhase.restoring;
    }
    this.applyNativeTheme();
  }
  private async invokeNative(command: string, value: string): Promise<string> {
    if (this.showcase) {
      if (command === 'nativeState') return StoreShowcaseClient.initialState();
      if (command === 'themeMode') {
        this.nativeThemeMode = value;
        AppStorage.setOrCreate<string>('storeShowcaseTheme', value);
        await this.persistStoreReviewValue('storeReviewTheme', value);
        this.applyNativeTheme();
        NativeExperience.changed();
      }
      if (command === 'reduceMotion' || command === 'reduceTransparency') {
        const enabled = value === 'true';
        const motionKey = command === 'reduceMotion' ? 'showcaseReduceMotion' : 'showcaseReduceTransparency';
        const runtimeKey = command === 'reduceMotion' ? 'nativeUserReduceMotion' : 'nativeReduceTransparency';
        const reviewKey = command === 'reduceMotion' ?
          'storeReviewReduceMotion' : 'storeReviewReduceTransparency';
        AppStorage.setOrCreate<boolean>(motionKey, enabled);
        AppStorage.setOrCreate<boolean>(runtimeKey, enabled);
        await this.persistStoreReviewValue(reviewKey, enabled);
        NativeExperience.changed();
        return JSON.stringify({
          reduceMotion: AppStorage.get<boolean>('nativeUserReduceMotion') === true,
          reduceTransparency: AppStorage.get<boolean>('nativeReduceTransparency') === true,
          themeMode: this.nativeThemeMode
        });
      }
      if (command === 'widgetDetails') {
        const enabled = value === 'true';
        AppStorage.setOrCreate<boolean>('showcaseWidgetDetails', enabled);
        await this.persistStoreReviewValue('storeReviewWidgetDetails', enabled);
        return JSON.stringify({ widgetDetails: enabled });
      }
      if (command === 'backgroundMonitor') {
        const enabled = value === 'true';
        AppStorage.setOrCreate<boolean>('showcaseBackgroundMonitor', enabled);
        AppStorage.setOrCreate<boolean>('nativeBackgroundMonitor', enabled);
        await this.persistStoreReviewValue('storeReviewBackgroundMonitor', enabled);
        return JSON.stringify({ backgroundMonitor: enabled });
      }
      if (command === 'notificationLevels') {
        const preferences = JSON.parse(value) as Record<string, Object>;
        const completed = typeof preferences.completed === 'string' ? preferences.completed as string : 'quiet';
        const failed = typeof preferences.failed === 'string' ? preferences.failed as string : 'standard';
        const approval = typeof preferences.approval === 'string' ? preferences.approval as string : 'standard';
        const connection = typeof preferences.connection === 'string' ? preferences.connection as string : 'off';
        AppStorage.setOrCreate<string>('showcaseNotifyCompleted', completed);
        AppStorage.setOrCreate<string>('showcaseNotifyFailed', failed);
        AppStorage.setOrCreate<string>('showcaseNotifyApproval', approval);
        AppStorage.setOrCreate<string>('showcaseNotifyConnection', connection);
        await Promise.all([
          this.persistStoreReviewValue('storeReviewNotifyCompleted', completed),
          this.persistStoreReviewValue('storeReviewNotifyFailed', failed),
          this.persistStoreReviewValue('storeReviewNotifyApproval', approval),
          this.persistStoreReviewValue('storeReviewNotifyConnection', connection)
        ]);
        return value;
      }
      if (command === 'nativeCompatibilityActive') return '{}';
      return JSON.stringify({ reduceMotion: false, reduceTransparency: false, themeMode: value });
    }
    if (!this.bridge) throw new Error('Not connected');
    return await this.bridge.performNative(command, value);
  }
  private async resetConnectionState(): Promise<void> {
    this.cancelLaunchFinish();
    const leavingStoreReview = ProductCapabilities.supportsStoreReview &&
      this.store?.getSync('storeReviewMode', false) === true;
    const retainedAddress = this.origin || this.address;
    if (this.origin) {
      const scope = this.nativeClient.cacheKey();
      NativeMetadataCache.clear(this.context, scope);
      try { await NativeTranscriptCache.clearScope(this.context, scope); } catch (_) {}
      try { await NativeAttachmentCache.clearScope(this.context, scope); } catch (_) {}
      try { await NativeWorkspaceCache.clearScope(this.context, scope); } catch (_) {}
    }
    WindowAppearance.apply(this.context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
    this.nativeClient.pause(); this.nativeClient.drafts.clear(); this.nativeClient.images.clear(); this.nativeClient.uncertain.clear();
    AppStorage.setOrCreate<boolean>('nativeBackgroundMonitor', false);
    try {
      const notices = preferences.getPreferencesSync(this.context, { name: 'dsh-notifications' });
      notices.clearSync();
      await notices.flush();
    } catch (_) {}
    this.authSurface = false; AppStorage.setOrCreate<boolean>('nativeAuthSurface', false);
    this.hideSettingsImmediately(); this.settingsCached = false; this.connectionManager = false;
    this.ready = false; this.origin = ''; this.authOrigin = ''; this.proxyAuth = false;
    this.address = retainedAddress; this.accessKey = ''; this.error = '';
    this.bridge = null; this.controller = new webview.WebviewController();
    this.nativeClient = new NativeHarnessClient('');
    if (leavingStoreReview) {
      this.showcase = false;
      AppStorage.setOrCreate<boolean>('storeShowcase', false);
      AppStorage.setOrCreate<boolean>('storeReviewPresentationActive', false);
      this.store?.putSync('storeReviewMode', false);
      await this.clearStoreReviewPresentation();
      NativeExperience.refresh(this.context);
      this.nativeThemeMode = AppStorage.get<string>('nativeThemeMode') || 'system';
    }
    this.requestedPocketRoute = ''; this.requestedSession = '';
    this.nativeRequestedSession = '';
    try { this.store?.putSync('origin', retainedAddress); await this.store?.flush(); } catch (_) {}
    this.onboardingSeen = false;
    this.iterationNoticeSeen = false;
    try {
      this.store?.putSync('onboardingSeen', false);
      this.store?.putSync('iterationNoticeSeen', false);
      await this.store?.flush();
    } catch (_) {}
    this.launchError = '';
    this.launchOpacity = 1;
    this.launchPhase = NativeLaunchFlow.initialPhase(
      this.normalize(this.address).length > 0, false, false);
    this.applyNativeTheme();
  }
  private async disconnectConnection(): Promise<void> {
    this.busy = true;
    try {
      // Server logout is best effort: a failed or expired login must still be
      // escapable, so local cookies and the saved origin are always cleared.
      try { await this.nativeClient.request('/pocket/api/logout', http.RequestMethod.POST, '{}'); } catch (_) {}
      if (this.bridge) {
        try { await this.bridge.performNative('clearSession', ''); } catch (_) {}
      }
      try { await webview.WebCookieManager.clearAllCookies(); } catch (_) {}
      try { webview.WebStorage.deleteAllData(); } catch (_) {}
      await this.resetConnectionState();
    } finally { this.busy = false; }
  }
  private compatibility(): void {
    this.getUIContext().getPromptAction().showToast({
      message: '此功能暂不支持原生显示',
      duration: 1600
    });
  }
  @Builder
  private settingsSheet() {
    NativeSettings({ client: this.nativeClient, serverOrigin: this.origin,
      invoke: (command: string, value: string): Promise<string> => this.invokeNative(command, value),
      onReturn: (): void => { this.closeSettings(); },
      onConnection: (): void => { this.closeSettings(); this.connectionManager = true; },
      onLogin: (): void => { this.closeSettings(); this.loginSurface(); },
      onLogout: (): Promise<void> => this.disconnectConnection() })
  }
  private settingsChanged(): void {
    this.applyNativeTheme();
  }
  private openSettings(): void {
    clearTimeout(this.settingsExitTimer);
    this.settingsCached = true;
    this.settingsLayer = true;
    if (!this.nativeSettings) {
      const showcasePermission = AppStorage.get<boolean>('storeShowcase') === true &&
        AppStorage.get<string>('storeShowcaseState') === 'permission-default-setting';
      AppStorage.setOrCreate<string>('nativeSettingsPage', showcasePermission ? 'dsh' : 'root');
    }
    NativeMotion.animate(this.getUIContext(), 'surface', (): void => {
      this.nativeSettings = true;
      this.settingsOpacity = 1;
      this.settingsShift = 0;
    });
    this.applyNativeTheme();
  }
  private closeSettings(): void {
    if (!this.nativeSettings && !this.settingsLayer) return;
    clearTimeout(this.settingsExitTimer);
    NativeMotion.animate(this.getUIContext(), 'surface', (): void => {
      this.nativeSettings = false;
      this.settingsOpacity = 0;
      this.settingsShift = -12;
    });
    this.settingsExitTimer = setTimeout((): void => {
      this.settingsLayer = false;
      this.settingsOpacity = 0;
      this.settingsShift = 16;
      AppStorage.setOrCreate<string>('nativeSettingsPage', 'root');
      this.applyNativeTheme();
    }, NativeMotion.enabled() ? NativeMotion.duration('surface') + 20 : 0);
    this.applyNativeTheme();
  }
  private hideSettingsImmediately(): void {
    clearTimeout(this.settingsExitTimer);
    this.nativeSettings = false;
    this.settingsLayer = false;
    this.settingsOpacity = 0;
    this.settingsShift = 16;
    AppStorage.setOrCreate<string>('nativeSettingsPage', 'root');
    this.applyNativeTheme();
  }
  private changeSettingsPage(page: string): void {
    const update = (): void => { AppStorage.setOrCreate<string>('nativeSettingsPage', page); };
    NativeMotion.animate(this.getUIContext(), 'navigation', update);
  }
  private refreshContent(): void {
    if (this.uiMode === 'native' && !this.authSurface) {
      this.closeSettings();
      AppStorage.setOrCreate<number>('nativeRefreshRevision', (AppStorage.get<number>('nativeRefreshRevision') || 0) + 1);
    } else this.controller.refresh();
  }

  onBackPress(): boolean {
    if (this.remoteVisible) {
      this.remotePanel?.back();
      return true;
    }
    if (this.launchPhase === NativeLaunchPhase.booting ||
      this.launchPhase === NativeLaunchPhase.iterationNotice ||
      this.launchPhase === NativeLaunchPhase.restoring ||
      this.launchPhase === NativeLaunchPhase.entering) return true;
    if (this.launchPhase === NativeLaunchPhase.install) { this.closeInstallDetails(); return true; }
    if (this.launchPhase === NativeLaunchPhase.guide) { this.backGuide(); return true; }
    if (this.launchPhase === NativeLaunchPhase.login) {
      this.launchPhase = NativeLaunchPhase.intro;
      return true;
    }
    if (this.launchPhase === NativeLaunchPhase.error) {
      this.launchPhase = NativeLaunchPhase.login;
      return true;
    }
    if (!this.ready) return false;
    if (this.nativeSettings) {
      if ((AppStorage.get<string>('nativeSettingsPage') || 'root') !== 'root') {
        this.changeSettingsPage('root');
      } else this.closeSettings();
      return true;
    }
    if (this.connectionManager) { this.connectionManager = false; return true; }
    if (this.uiMode === 'native' && !this.authSurface) {
      if (AppStorage.get<boolean>('nativeWorkspaceCanGoBack') === true) {
        AppStorage.setOrCreate<number>('nativeBackRevision', (AppStorage.get<number>('nativeBackRevision') || 0) + 1); return true;
      }
      if (AppStorage.get<boolean>('nativeWorkspaceHasSelection') === true) {
        this.confirmChatExit();
        return true;
      }
      return false;
    }
    if (this.ready && this.controller.accessBackward()) { this.controller.backward(); return true; }
    return false;
  }
  private confirmChatExit(): void {
    const now = Date.now();
    if (now - this.exitGestureArmedAt <= 2000) {
      this.exitGestureArmedAt = 0;
      this.context.terminateSelf().catch((): void => {});
      return;
    }
    this.exitGestureArmedAt = now;
    this.getUIContext().getPromptAction().showToast({
      message: '再次返回退出App',
      duration: 1500
    });
  }

  @Builder
  private pageContent() {
    Stack() {
    Column() {
      if (this.connectionManager) {
        Scroll() {
          Column({ space: 16 }) {
            Text('连接管理').fontSize(24).fontWeight(FontWeight.Medium)
              .fontColor(NativeDesign.textPrimary(this.nativeDark))
            Text('当前服务').fontSize(13)
              .fontColor(NativeDesign.textSecondary(this.nativeDark))
            Text(this.origin).fontSize(14)
              .fontColor(NativeDesign.textPrimary(this.nativeDark)).copyOption(CopyOptions.InApp)
            Text('退出后可更换服务地址。')
              .fontSize(13).lineHeight(20)
              .fontColor(NativeDesign.textSecondary(this.nativeDark))
            if (this.uiMode !== 'native' || this.authSurface) {
              Button('打开网页设置', { type: ButtonType.Normal }).height(44).fontSize(13).borderRadius(12)
                .backgroundColor(NativeDesign.field(this.nativeDark))
                .fontColor(NativeDesign.textPrimary(this.nativeDark))
                .onClick(() => { this.connectionManager = false; this.controller.loadUrl(this.origin + '/pocket/'); })
            }
            Button(this.busy ? '正在退出…' : '退出当前连接', { type: ButtonType.Normal }).height(48).fontSize(14).borderRadius(12)
              .width('100%').enabled(!this.busy)
              .backgroundColor(NativeDesign.dangerSurface(this.nativeDark))
              .fontColor(NativeDesign.danger(this.nativeDark))
              .onClick(() => { this.disconnectConnection().catch(() => { this.error = '退出失败，请重试'; }); })
            Button('返回', { type: ButtonType.Normal }).height(44).fontSize(13).borderRadius(12)
              .backgroundColor(Color.Transparent)
              .fontColor(NativeDesign.textSecondary(this.nativeDark))
              .onClick(() => { this.connectionManager = false; })
          }.padding(24).width('100%').constraintSize({ maxWidth: 600 }).alignItems(HorizontalAlign.Start)
        }.layoutWeight(1).width('100%')
      } else if (this.ready &&
        (this.launchPhase === NativeLaunchPhase.entering ||
          this.launchPhase === NativeLaunchPhase.hidden ||
          (this.uiMode === 'native' && !this.authSurface &&
            this.launchPhase === NativeLaunchPhase.restoring))) {
        if (this.uiMode === 'native' && !this.authSurface) {
          NativeWorkspace({ client: this.nativeClient, context: this.context, supportsPush: PushKitAdapter.supported,
            requestedSession: $nativeRequestedSession,
            onLogin: (): void => { this.loginSurface(); },
            onSettings: (): void => { this.openSettings(); },
            onSnapshot: async (value: string): Promise<void> => {
              if (!this.showcase) await this.invokeNative('widgetSnapshot', value);
            },
            onLocalNotification: async (sessionId: string, title: string, state: string): Promise<void> => {
              if (!this.showcase) {
                await this.invokeNative('publishLocalNotification', JSON.stringify({ sessionId, title, state }));
              }
            },
            onCompatibility: (): void => { this.compatibility(); },
            onWorkspaceReady: (): void => { this.finishLaunch(); } })
        } else {
          if (this.progress < 100) {
            Progress({ value: this.progress, total: 100 }).width('100%')
              .color(NativeDesign.accent(this.nativeDark)).height(2)
          }
          Web({ src: this.origin + '/pocket/?mode=' + this.mode, controller: this.controller })
            .width('100%').layoutWeight(1)
            .javaScriptAccess(true).domStorageAccess(true).databaseAccess(true)
            .keyboardAvoidMode(WebKeyboardAvoidMode.RESIZE_CONTENT)
            .onRenderExited(() => { this.error = '网页渲染已中断，请点击刷新恢复'; })
            .fileAccess(false).mixedMode(MixedMode.None)
            .darkMode(WebDarkMode.Auto).forceDarkAccess(false)
            .backgroundColor(NativeDesign.base(this.nativeDark))
            .onControllerAttached(() => {
              if (this.bridge !== null) this.controller.registerJavaScriptProxy(this.bridge, 'dshPocket', ['request']);
            })
            .onLoadIntercept((event) => {
              const blocked = !this.allowedNavigation(event.data.getRequestUrl());
              if (blocked) this.error = '已阻止站外跳转；请在系统浏览器打开外部链接';
              return blocked;
            })
            .onWindowNew((event) => {
              if (this.allowedNavigation(event.targetUrl)) this.controller.loadUrl(event.targetUrl);
            })
            .onProgressChange((event) => { this.progress = event.newProgress; })
            .onPageEnd(() => {
              if (this.allowed(this.controller.getUrl())) this.controller.runJavaScript(this.presentation).catch(() => {});
              if (this.allowed(this.controller.getUrl())) this.checkAuthentication();
              this.openNotification();
              this.openPocketRoute();
            })
            .onErrorReceive((event) => {
              if (event.request.isMainFrame()) this.error = '加载失败，请检查网络和 HTTPS 证书，然后点击刷新';
            })
            .onShowFileSelector((event) => {
              const options = new picker.DocumentSelectOptions();
              options.maxSelectNumber = event.fileSelector.getMode() === FileSelectorMode.FileOpenMultipleMode ? 10 : 1;
              new picker.DocumentViewPicker(this.context).select(options)
                .then((uris: string[]) => event.result.handleFileList(uris))
                .catch(() => event.result.handleFileList([]));
              return true;
            })
        }
      }
      if (this.error && this.launchPhase === NativeLaunchPhase.hidden) {
        Text(this.error).fontColor(NativeDesign.danger(this.nativeDark)).fontSize(13).padding(10)
      }
    }.width('100%').height('100%').backgroundColor(NativeDesign.base(this.nativeDark))
      .visibility(this.nativeSettings || this.settingsLayer ? Visibility.Hidden : Visibility.Visible)
      if (this.ready && this.settingsCached && this.settingsLayer) {
        Column() { this.settingsSheet() }.width('100%').height('100%')
          .opacity(this.settingsOpacity)
          .translate({ x: this.settingsShift })
          .hitTestBehavior(this.nativeSettings ? HitTestMode.Default : HitTestMode.None)
      }
      if (this.launchPhase !== NativeLaunchPhase.hidden) {
        Column() {
          NativeLaunchSurface({
            phase: this.launchPhase,
            address: this.address,
            accessKey: this.accessKey,
            mode: this.mode,
            showPasskey: ProductCapabilities.supportsPasskey,
            busy: this.busy,
            errorText: this.launchError,
            onAddressChange: (value: string): void => { this.address = value; },
            onAccessKeyChange: (value: string): void => { this.accessKey = value; },
            onModeChange: (value: string): void => {
              this.mode = value;
              if (value === 'passkey') this.accessKey = '';
            },
            onRemote: (): void => { this.accessKey = ''; this.remoteVisible = true; },
            onConnect: (): void => { this.attemptConnect(); },
            onOpenGuide: (): void => { this.openGuide(); },
            onConfirmIterationNotice: (): void => {
              this.confirmIterationNotice().catch((): void => {});
            },
            onCloseGuide: (): void => { this.backGuide(); },
            onOpenInstall: (): void => { this.openInstallDetails(); },
            onCloseInstall: (): void => { this.closeInstallDetails(); },
            onDirect: (): void => {
              if (this.launchPhase === NativeLaunchPhase.guide) this.finishGuide();
              else this.skipOnboarding();
            },
            onEditAddress: (): void => {
              this.launchError = '';
              this.launchPhase = this.launchPhase === NativeLaunchPhase.error
                ? NativeLaunchPhase.login : NativeLaunchPhase.intro;
            },
            onRetry: (): void => { this.attemptConnect(); }
          })
        }
        .width('100%').height('100%').opacity(this.launchOpacity)
        .backgroundColor(NativeDesign.base(this.nativeDark))
        .hitTestBehavior(this.launchOpacity > 0 ? HitTestMode.Default : HitTestMode.None)
      }
    }.width('100%').height('100%').backgroundColor(NativeDesign.base(this.nativeDark))
  }

  build() {
    WithTheme({ colorMode: this.nativeDark ? ThemeColorMode.DARK : ThemeColorMode.LIGHT }) {
    Navigation() {
      if (this.remoteVisible) {
        RemotePanel({ dark: this.nativeDark, fixture: this.remoteFixture,
          register: (panel: RemotePanel): void => { this.remotePanel = panel; },
          exit: (): void => { this.remotePanel = undefined; this.remoteVisible = false; } })
      } else {
        this.pageContent()
      }
    }
    .mode(NavigationMode.Stack)
    .hideTitleBar(true)
    .hideBackButton(true)
    .hideToolBar(true)
    .width('100%').height('100%')
    .backgroundColor(NativeDesign.base(this.nativeDark))
    }
  }

}
