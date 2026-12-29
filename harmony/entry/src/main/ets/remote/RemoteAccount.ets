import { common } from '@kit.AbilityKit';
import { SecureStore, StoredServerConfig } from './services/SecureStore';
import { RemoteApiError, RemoteServerApi, normalizeServerUrl, websocketUrl, isGatewayOrigin } from './net/ServerApi';
import { TokenPair, RemoteHostDevice } from './model/Types';
import { RelayTransport, RelayTransportOptions } from './net/RelayTransport';
import { SecureTransport } from './net/SecureTransport';
import { RemoteClientCore } from './net/RemoteClientCore';
import { RemoteGateway } from './net/RemoteGateway';
import { HarnessAlphaClient, HarnessClientFrame } from './net/HarnessClient';

export class RemoteAccount {
  private store: SecureStore = new SecureStore();
  private config: StoredServerConfig = new StoredServerConfig();
  private challengeScope: string = '';
  private core?: RemoteClientCore;
  client?: HarnessAlphaClient;
  challenge: string = '';
  disposed: boolean = false;

  async init(context: common.Context): Promise<boolean> {
    await this.store.init(context);
    const saved = await this.store.loadConfig();
    if (!saved || !saved.baseUrl.startsWith('https://')) return false;
    this.config = saved;
    return true;
  }

  async login(server: string, email: string, password: string, code: string): Promise<void> {
    const origin = normalizeServerUrl(server);
    if (!origin.startsWith('https://') || !email.trim()) throw new Error('HTTPS');
    const scope = JSON.stringify([origin, email.trim()]);
    if (this.challenge && this.challengeScope !== scope) throw new Error('Account changed');
    this.challengeScope = scope;
    const api = new RemoteServerApi(origin);
    const result = this.challenge ? await api.verifyAccountLogin(this.challenge, code.trim())
      : await api.loginAccount(email.trim(), password);
    this.challenge = result.challenge;
    if (this.challenge) return;
    if (!result.token || this.disposed) throw new Error('Login');
    await this.logout();
    const identity = await this.store.loadOrCreateIdentity();
    const tokens = await api.registerDevice(identity, result.token);
    this.config.baseUrl = origin;
    this.config.email = email.trim();
    await this.store.saveCredentials(tokens, this.config);
    await this.store.saveConfig(this.config);
  }

  private async credentials(force: boolean): Promise<TokenPair> {
    const identity = await this.store.loadIdentity();
    if (!identity) throw new Error('Identity');
    const api = new RemoteServerApi(this.config.baseUrl);
    const pair = await this.store.loadCredentials(this.config);
    if (!force && pair && pair.accessTokenExpiresAt > Date.now() + 120000) return pair;
    const canRefresh = pair !== undefined && pair.refreshTokenExpiresAt > Date.now();
    let next: TokenPair;
    try {
      next = pair && canRefresh
        ? await api.refreshToken(identity.deviceId, pair.refreshToken)
        : await api.recoverDevice(identity);
    } catch (error) {
      if (!canRefresh || !(error instanceof RemoteApiError) || (error.status !== 401 && error.status !== 403)) throw new Error('Restore');
      next = await api.recoverDevice(identity);
    }
    await this.store.saveCredentials(next, this.config);
    return next;
  }

  async hosts(force: boolean = false): Promise<RemoteHostDevice[]> {
    const pair = await this.credentials(force);
    try {
      return await new RemoteServerApi(this.config.baseUrl, pair.accessToken).listDevices();
    } catch (error) {
      if (!force && error instanceof RemoteApiError && error.status === 401) return this.hosts(true);
      throw new Error('Devices');
    }
  }

  async connect(id: string, frame: (f: HarnessClientFrame) => void, lost: () => void): Promise<HarnessAlphaClient> {
    this.close();
    const identity = await this.store.loadIdentity();
    if (!identity || !id || this.disposed) throw new Error('Identity');
    const pair = await this.credentials(false);
    const api = new RemoteServerApi(this.config.baseUrl, pair.accessToken);
    const host = await api.deviceFor(id);
    const pins = this.store.loadHostPins();
    if (host.deviceId !== id || host.role !== 'host' || (pins[id] && pins[id] !== host.identityKey)) {
      throw new Error('Host');
    }
    pins[id] = host.identityKey;
    await this.store.saveHostPins(pins);
    const origin = await api.discoverHostGateway(id);
    if (this.disposed || !origin.startsWith('https://') || !isGatewayOrigin(this.config.baseUrl, origin)) {
      throw new Error('Gateway');
    }
    const options = new RelayTransportOptions();
    options.deviceId = identity.deviceId;
    options.accessToken = pair.accessToken;
    options.targetDeviceId = id;
    options.preferredTransports = ['relay'];
    options.relayFirst = true;
    const relay = new RelayTransport(websocketUrl(origin), options);
    const core = new RemoteClientCore(new SecureTransport(relay, identity, host, pins[id]), 45000);
    this.core = core;
    core.onClose(() => {
      if (this.core === core) lost();
    });
    await core.connect();
    const features = await new RemoteGateway(core).probeHostFeatures();
    if (!features.remoteGateway) throw new Error('Unsupported Host');
    if (this.core !== core) throw new Error('Closed');
    const client = new HarnessAlphaClient(core, features.sessionFormat, (f: HarnessClientFrame) => {
      if (this.core === core) frame(f);
    }, features.capabilities);
    this.client = client;
    await client.start();
    return client;
  }

  close(): void {
    const old = this.core;
    this.core = undefined;
    this.client?.close(false).catch(() => {});
    this.client = undefined;
    old?.close();
  }

  async logout(): Promise<void> {
    this.close();
    this.challenge = '';
    this.challengeScope = '';
    this.config = new StoredServerConfig();
    await this.store.saveConfig(this.config);
    await this.store.resetIdentity();
  }
}
