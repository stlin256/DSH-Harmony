import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { asset } from '@kit.AssetStoreKit';
import { util } from '@kit.ArkTS';
import { DeviceIdentity, TokenPair } from '../model/Types';
import { randomBytes, uuidV7, toBase64Url, bytesToHex, utf8Encode } from '../crypto/Bytes';
import { sha256 } from '../crypto/Sha256';
import { x25519Public } from '../crypto/X25519';
import { jsonStr, jsonNum } from '../protocol/Types';
import { logWarn, logError } from '../util/Log';

const KEY_CONFIG = 'dshremote.server.v1';
const KEY_IDENTITY = 'dshremote.identity.v1';
const KEY_HOST_PINS = 'dshremote.hostPins.v1';
// Secrets never live in the plaintext KV. They go to the system Asset Store, which is
// guarded by the device lock credential and (with SyncType.NEVER) never leaves this device.
const ASSET_ALIAS_CREDENTIALS = 'dshremote.credentials.v1';
const ASSET_ALIAS_HOST_PINS = 'dshremote.hostPins.v1';

/** Per-identity alias: the private key is bound to one device identity. */
function identitySecretAlias(deviceId: string): string {
  return 'dshremote.identity.' + deviceId;
}

function encodeUtf8(text: string): Uint8Array {
  const encoder: util.TextEncoder = new util.TextEncoder();
  return encoder.encodeInto(text);
}

function decodeUtf8(bytes: Uint8Array): string {
  const decoder: util.TextDecoder = util.TextDecoder.create('utf-8');
  return decoder.decodeToString(bytes);
}

/** Persisted server + account config. */
/** UUIDv7 or ULID, the only shapes the Server accepts for a device id. */
function isCanonicalDeviceId(value: string): boolean {
  if (value.length === 36) {
    for (let i = 0; i < value.length; i++) {
      const c = value.charCodeAt(i);
      const dash = i === 8 || i === 13 || i === 18 || i === 23;
      if (dash) {
        if (c !== 45) { return false; }
        continue;
      }
      const isHex = (c >= 48 && c <= 57) || (c >= 97 && c <= 102) || (c >= 65 && c <= 70);
      if (!isHex) { return false; }
    }
    return true;
  }
  if (value.length === 26) {
    for (let i = 0; i < value.length; i++) {
      const c = value.charCodeAt(i);
      const ok = (c >= 48 && c <= 57) || (c >= 65 && c <= 90);
      if (!ok) { return false; }
    }
    return true;  // ULID (uppercase Crockford alphabet is a superset check here)
  }
  return false;
}

export class StoredServerConfig {
  baseUrl: string = '';
  email: string = '';
}

function credentialScope(config: StoredServerConfig): string {
  return bytesToHex(sha256(utf8Encode(JSON.stringify([config.baseUrl, config.email]))));
}

/**
 * 系统安全存储（Asset Store）写不进去时抛这个：调用方必须显式提示并保留可恢复状态。
 * 绝不能悄悄把私钥 / token 降级成明文写进 preferences —— 那等于把密钥留在应用沙箱里。
 */
export class SecureStorageUnavailableError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'SecureStorageUnavailableError';
  }
}

/** Preferences-backed persistent storage for config, identity and tokens. */
export class SecureStore {
  private prefs: preferences.Preferences | undefined = undefined;
  /** In-memory mirror of the pinned Host keys, so callers keep a synchronous read. */
  private hostPins: Record<string, string> = {};
  /** False once the system asset store refused a write; surfaced in diagnostics only. */
  private assetOk: boolean = true;

  async init(context: common.Context): Promise<void> {
    if (this.prefs === undefined) {
      const options: preferences.Options = { name: 'dshremote.store' };
      this.prefs = await preferences.getPreferences(context, options);
    }
    await this.reloadHostPins();
  }

  async loadConfig(): Promise<StoredServerConfig | undefined> {
    const text: string = this.getSync(KEY_CONFIG, '');
    if (text.length === 0) {
      return undefined;
    }
    try {
      const root: Record<string, Object> = JSON.parse(text) as Record<string, Object>;
      const config: StoredServerConfig = new StoredServerConfig();
      config.baseUrl = jsonStr(root, 'baseUrl', '');
      config.email = jsonStr(root, 'email', '');
      if (config.baseUrl.length === 0) {
        return undefined;
      }
      return config;
    } catch (e) {
      return undefined;
    }
  }

  async saveConfig(config: StoredServerConfig): Promise<void> {
    const body: Record<string, Object> = {
      'baseUrl': config.baseUrl,
      'email': config.email
    };
    await this.putSync(KEY_CONFIG, JSON.stringify(body));
  }

  async loadIdentity(): Promise<DeviceIdentity | undefined> {
    const text: string = this.getSync(KEY_IDENTITY, '');
    if (text.length === 0) {
      return undefined;
    }
    let root: Record<string, Object>;
    try {
      root = JSON.parse(text) as Record<string, Object>;
    } catch (e) {
      return undefined;
    }
    const identity: DeviceIdentity = new DeviceIdentity();
    identity.deviceId = jsonStr(root, 'deviceId', '');
    identity.name = jsonStr(root, 'name', '');
    identity.platform = jsonStr(root, 'platform', '');
    identity.publicKey = jsonStr(root, 'publicKey', '');
    if (identity.deviceId.length === 0 || identity.publicKey.length === 0) {
      return undefined;
    }
    const privateKey = await this.readSecret(identitySecretAlias(identity.deviceId));
    if (privateKey === undefined || privateKey.length === 0) {
      return undefined;
    }
    identity.privateKey = privateKey;
    return identity;
  }

  async saveIdentity(identity: DeviceIdentity): Promise<void> {
    const stored: boolean = await this.writeSecretVerified(identitySecretAlias(identity.deviceId),
      identity.privateKey);
    if (!stored) {
      // 不再提供「明文兜底」：私钥落进 preferences 等于绕开系统安全存储。
      // 明确报错并保持旧记录不动，让调用方提示用户（通常是设备锁着）。
      throw new SecureStorageUnavailableError(
        '设备私钥无法写入系统安全存储，已中止保存（未写入明文）。请解锁设备后重试。');
    }
    await this.putPublicIdentity(identity);
  }

  /** Public half of the identity: identifiers and the X25519 public key are not secrets. */
  private async putPublicIdentity(identity: DeviceIdentity): Promise<void> {
    const body: Record<string, Object> = {
      'deviceId': identity.deviceId,
      'name': identity.name,
      'platform': identity.platform,
      'publicKey': identity.publicKey
    };
    await this.putSync(KEY_IDENTITY, JSON.stringify(body));
  }

  async loadCredentials(config: StoredServerConfig | undefined): Promise<TokenPair | undefined> {
    if (!config || !config.baseUrl || !config.email) return undefined;
    const text = await this.readSecret(ASSET_ALIAS_CREDENTIALS);
    if (!text) return undefined;
    try {
      const root: Record<string, Object> = JSON.parse(text) as Record<string, Object>;
      if (root['scope'] !== credentialScope(config)) return undefined;
      const pair: TokenPair = new TokenPair();
      pair.accessToken = jsonStr(root, 'accessToken', '');
      pair.accessTokenExpiresAt = jsonNum(root, 'accessTokenExpiresAt', 0);
      pair.refreshToken = jsonStr(root, 'refreshToken', '');
      pair.refreshTokenExpiresAt = jsonNum(root, 'refreshTokenExpiresAt', 0);
      if (pair.accessToken.length === 0 || pair.refreshToken.length === 0) {
        return undefined;
      }
      return pair;
    } catch (e) {
      return undefined;
    }
  }

  async saveCredentials(pair: TokenPair, config: StoredServerConfig): Promise<void> {
    if (!config.baseUrl || !config.email) throw new Error('Missing credential scope.');
    const body: Record<string, Object> = {
      'scope': credentialScope(config),
      'accessToken': pair.accessToken,
      'accessTokenExpiresAt': pair.accessTokenExpiresAt,
      'refreshToken': pair.refreshToken,
      'refreshTokenExpiresAt': pair.refreshTokenExpiresAt
    };
    // Await the flush: a rotated refresh token must reach disk before we continue, or a
    // crash right after the Server spent the old one would strand this device offline.
    const json: string = JSON.stringify(body);
    if (!await this.writeSecretVerified(ASSET_ALIAS_CREDENTIALS, json)) {
      // 同上：token 也不许落明文。旧凭据留在原处，调用方可重试。
      throw new SecureStorageUnavailableError(
        '登录凭据无法写入系统安全存储，已中止保存（未写入明文）。请解锁设备后重试。');
    }
  }

  async clearCredentials(): Promise<void> {
    await this.deleteSecret(ASSET_ALIAS_CREDENTIALS);
  }

  /** Load the persisted device identity or create + persist a fresh one. */
  async loadOrCreateIdentity(): Promise<DeviceIdentity> {
    const stored: DeviceIdentity | undefined = await this.loadIdentity();
    if (stored !== undefined && isCanonicalDeviceId(stored.deviceId)) {
      return stored;
    }
    // 安全存储读不出来 ≠ 没有身份。若本地仍留有身份记录却拿不到私钥，
    // 直接生成新身份会把设备变成「新设备」：服务器侧凭据、Host 固定记录全部失效。
    // 这种情况宁可报错让用户重试，也不静默轮换身份。
    if (stored === undefined && this.getSync(KEY_IDENTITY, '').length > 0) {
      const code: number = this.assetErrorCode();
      // 24000002/24000001 = 安全存储里确实没有这条记录（例如换签名证书后系统不再允许
      // 旧条目、或数据被系统清理）；24000003 = 设备未解锁，属于可重试
      const lost: boolean = code === 24000002 || code === 24000001;
      const reason: string = code === 24000003
        ? '（错误码 24000003：设备未解锁）'
        : (code === 0 ? '' : '（错误码 ' + code + (lost ? '：安全存储条目已丢失' : '') + '）');
      const tail: string = lost
        ? '。私钥已不在安全存储里，无法恢复原身份；如需继续使用，请点「重置设备身份」后重新登录。'
        : '。为避免设备身份被轮换，已中止；请解锁设备后重试。';
      throw new Error('设备身份读取失败（系统安全存储不可用）' + reason + tail);
    }
    if (stored !== undefined) {
      // Older builds generated 32 raw hex characters, which the Server rejects: a device id
      // must be a UUIDv7 or a ULID. Such an identity can never register, so start clean.
      await this.clearCredentials();
    }
    const identity: DeviceIdentity = new DeviceIdentity();
    const privateKeyBytes: Uint8Array = randomBytes(32);
    const publicKeyBytes: Uint8Array = x25519Public(privateKeyBytes);
    identity.deviceId = uuidV7();
    identity.name = 'HarmonyOS · DSH Remote';
    identity.platform = 'harmonyos';
    identity.privateKey = toBase64Url(privateKeyBytes);
    identity.publicKey = toBase64Url(publicKeyBytes);
    await this.saveIdentity(identity);
    return identity;
  }

  /**
   * 彻底重置设备身份：私钥已从安全存储丢失时的唯一出路。
   * 清掉 KV 里的身份/凭据/主机固定，下次 loadOrCreateIdentity 会生成全新身份。
   */
  async resetIdentity(): Promise<void> {
    await this.clearCredentials();
    await this.clearHostPins();
    try {
      const raw: string = this.getSync(KEY_IDENTITY, '');
      if (raw.length > 0) {
        const root: Record<string, Object> = JSON.parse(raw) as Record<string, Object>;
        const deviceId: string = jsonStr(root, 'deviceId', '');
        if (deviceId.length > 0) {
          await this.deleteSecret(identitySecretAlias(deviceId));
        }
      }
    } catch (error) {
      throw new SecureStorageUnavailableError('无法清除设备身份');
    }
    this.deleteSyncKey(KEY_IDENTITY);
    await this.prefs?.flush();
    logWarn('device identity reset by user');
  }

  /** Locally pinned Host identity keys (protocol §2 / §12.1), keyed by Host deviceId.
   *  A Host whose key no longer matches its pin must never be connected silently. */
  loadHostPins(): Record<string, string> {
    return this.hostPins;
  }

  async saveHostPins(pins: Record<string, string>): Promise<void> {
    this.hostPins = pins;
    const json: string = JSON.stringify(pins);
    if (await this.writeSecret(ASSET_ALIAS_HOST_PINS, json)) {
      this.deleteSyncKey(KEY_HOST_PINS);
      return;
    }
    throw new SecureStorageUnavailableError('无法保存主机公钥');
  }

  /** Remove all pinned Host identities when changing Server/account. */
  async clearHostPins(): Promise<void> {
    await this.deleteSecret(ASSET_ALIAS_HOST_PINS);
    const prefs = this.prefs!;
    prefs.deleteSync(KEY_HOST_PINS);
    await prefs.flush();
    this.hostPins = {};
  }

  private async reloadHostPins(): Promise<void> {
    const raw = await this.readSecret(ASSET_ALIAS_HOST_PINS) ?? '{}';
    const result: Record<string, string> = {};
    try {
      const parsed: Object = JSON.parse(raw);
      if (typeof parsed === 'object' && parsed !== null && !Array.isArray(parsed)) {
        const rec: Record<string, Object> = parsed as Record<string, Object>;
        for (const key of Object.keys(rec)) {
          const value: Object | undefined = rec[key];
          if (typeof value === 'string' && value.length > 0) {
            result[key] = value;
          }
        }
      }
    } catch (error) {
      throw new SecureStorageUnavailableError('主机公钥记录损坏');
    }
    this.hostPins = result;
  }

  // ─── Asset Store Kit primitives ─────────────────────────────────────────────
  // Accessible only while the device is unlocked, and never synced off this device,
  // which is the HarmonyOS equivalent of Android's WHEN_UNLOCKED_THIS_DEVICE_ONLY.

  private async writeSecret(alias: string, secret: string): Promise<boolean> {
    try {
      const attrs: asset.AssetMap = new Map<asset.Tag, asset.Value>();
      attrs.set(asset.Tag.ALIAS, encodeUtf8(alias));
      attrs.set(asset.Tag.SECRET, encodeUtf8(secret));
      attrs.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_UNLOCKED);
      attrs.set(asset.Tag.SYNC_TYPE, asset.SyncType.NEVER);
      attrs.set(asset.Tag.CONFLICT_RESOLUTION, asset.ConflictResolution.OVERWRITE);
      await asset.add(attrs);
      this.assetOk = true;
      return true;
    } catch (error) {
      this.assetOk = false;
      logError('asset add failed for');
      return false;
    }
  }

  /**
   * 写入后回读比对，只有读回来的内容完全一致才算成功。
   * 迁移/覆盖信任记录这类「写完就要删旧数据」的场景必须用它。
   */
  private async writeSecretVerified(alias: string, secret: string): Promise<boolean> {
    if (!await this.writeSecret(alias, secret)) {
      return false;
    }
    const readBack: string | undefined = await this.readSecretQuiet(alias);
    if (readBack === secret) {
      return true;
    }
    logError('asset verify failed for ' + alias);
    return false;
  }

  private async readSecretQuiet(alias: string): Promise<string | undefined> {
    try {
      const query: asset.AssetMap = new Map<asset.Tag, asset.Value>();
      query.set(asset.Tag.ALIAS, encodeUtf8(alias));
      query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
      const rows: Array<asset.AssetMap> = await asset.query(query);
      if (rows.length === 0) {
        return undefined;
      }
      const secret: asset.Value | undefined = rows[0].get(asset.Tag.SECRET);
      if (secret instanceof Uint8Array) {
        return decodeUtf8(secret);
      }
      return undefined;
    } catch (error) {
      return undefined;
    }
  }

  /** 最近一次 Asset Store 读取失败的错误码（0 表示没有失败），给上层区分「未解锁」和「没有数据」。 */
  private lastAssetErrorCode: number = 0;

  assetErrorCode(): number {
    return this.lastAssetErrorCode;
  }

  private async readSecret(alias: string, requireAvailable: boolean = true): Promise<string | undefined> {
    try {
      const query: asset.AssetMap = new Map<asset.Tag, asset.Value>();
      query.set(asset.Tag.ALIAS, encodeUtf8(alias));
      query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
      const rows: Array<asset.AssetMap> = await asset.query(query);
      if (rows.length === 0) {
        return undefined;
      }
      const secret: asset.Value | undefined = rows[0].get(asset.Tag.SECRET);
      if (secret instanceof Uint8Array) {
        return decodeUtf8(secret);
      }
      return undefined;
    } catch (error) {
      const code: number = (error as Record<string, Object>)['code'] as number;
      if (typeof code === 'number') {
        this.lastAssetErrorCode = code;
      }
      if (code === 24000002) return undefined;
      this.assetOk = false;
      if (requireAvailable) {
        throw new SecureStorageUnavailableError('无法读取系统安全存储，请解锁设备后重试。');
      }
      logError('asset query failed for');
      return undefined;
    }
  }

  private async deleteSecret(alias: string): Promise<void> {
    try {
      const query: asset.AssetMap = new Map<asset.Tag, asset.Value>();
      query.set(asset.Tag.ALIAS, encodeUtf8(alias));
      await asset.remove(query);
    } catch (error) {
      // 24000002 = not found, which is the desired end state anyway.
      const code: number = (error as Record<string, Object>)['code'] as number;
      if (code !== 24000002) {
        throw new SecureStorageUnavailableError('无法清理系统安全存储，请解锁设备后重试。');
      }
    }
  }

  private deleteSyncKey(key: string): void {
    const prefs: preferences.Preferences | undefined = this.prefs;
    if (prefs === undefined) {
      return;
    }
    prefs.deleteSync(key);
    prefs.flush().catch(() => undefined);
  }

  private getSync(key: string, fallback: string): string {
    const prefs: preferences.Preferences | undefined = this.prefs;
    if (prefs === undefined) {
      return fallback;
    }
    const value: preferences.ValueType = prefs.getSync(key, fallback);
    return typeof value === 'string' ? value : fallback;
  }

  private async putSync(key: string, value: string): Promise<void> {
    const prefs: preferences.Preferences | undefined = this.prefs;
    if (prefs === undefined) {
      return;
    }
    prefs.putSync(key, value);
    await prefs.flush();
  }
}
