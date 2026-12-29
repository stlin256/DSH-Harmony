import { RemoteClientCore } from './RemoteClientCore';
import { logInfo, logWarn, logError } from '../util/Log';
import { RemoteGateway, RemoteGatewayError, RemoteGatewayStream, StreamHandler } from './RemoteGateway';
import { jsonStr, asRecord, asArray, asBool } from '../protocol/Types';
import { parseQueuedPrompts, QueuedPrompt } from '../util/QueuedPrompts';
import { NetTrace } from '../util/NetTrace';

/** One remote Harness session row (`session/list` item). */
export class HarnessRemoteSession {
  sessionId: string = '';
  updatedAt: number = 0;
  running: boolean = false;
  /** 正在排队、等本轮结束后才发出去的消息。 */
  queued: QueuedPrompt[] = [];
  hasQueueSnapshot: boolean = false;
  blank: boolean = false;
  /** `'subagent'` 表示子代理会话；列表默认不展示（对齐 Desktop/Android）。 */
  origin: string = '';
  title: string = '';
  cwd: string = '';
  turns: number = 0;
  searchSnippet: string = '';
  /** Projected context pressure in percent of the context window; 0 when unknown. */
  contextPercent: number = 0;
}

/** One aggregated frame delivered to the UI reducer. */
export class HarnessClientFrame {
  rpcId: string = '';
  payload: Record<string, Object> = {};
}

/** One native Harness session event. */
/** prompt 里的一段图片：data 是标准 base64 的原始字节。 */
export class PromptImagePart {
  mediaType: string = 'image/jpeg';
  base64: string = '';
  name: string = '';
}

export class HarnessSessionEvent {
  type: string = '';
  seq: number = 0;
  time: number = 0;
  data: Record<string, Object> = {};
}

export class HarnessHistoryEntry {
  event: HarnessSessionEvent = new HarnessSessionEvent();
}

export class HistoryPage {
  compactOldestSeq?: number;
  entries: HarnessHistoryEntry[] = [];
  hasMore: boolean = false;
  throughSeq: number = -1;
}

class PendingRemoteEvent {
  event: string = '';
  eventId: string = '';
  sessionId: string = '';
}

class AssistantStreamState {
  attemptId: string = '';
  startedAfterSeq: number = 0;
  turn: number = 0;
  step: number = 0;
  nextIndex: number = 0;
}

/**
 * Remote Harness business client (subset of HarnessAlphaClient): session list,
 * create, prompt, cancel, history paging and the live `session/follow` stream.
 * Aggregated frames flow to `onFrame` for UI reduction.
 */
export class HarnessAlphaClient {
  private core: RemoteClientCore;
  private gateway: RemoteGateway;
  private onFrame: (frame: HarnessClientFrame) => void;
  private hostSessionFormat: number;
  readonly supportsWorkspaceGit: boolean;
  readonly supportsWorkspaceUpload: boolean;
  readonly supportsSessionListArchiveFilter: boolean;
  private sessionsCache: Map<string, HarnessRemoteSession> = new Map();
  private followCursors: Map<string, number> = new Map();
  private pendingEvents: Map<string, PendingRemoteEvent> = new Map();
  private consumed: Set<string> = new Set<string>();
  private eventsStream: RemoteGatewayStream | undefined = undefined;
  private followStream: RemoteGatewayStream | undefined = undefined;
  private assistantState: AssistantStreamState | undefined = undefined;
  private followGeneration: number = 0;
  private eventClientId: string = '';
  /** 连接已关：重开逻辑据此停手。 */
  private closed: boolean = false;

  constructor(core: RemoteClientCore, hostSessionFormat: number,
    onFrame: (frame: HarnessClientFrame) => void, capabilities: string[]) {
    this.core = core;
    this.gateway = new RemoteGateway(core, capabilities.includes('harness.remote.stream.transfer.v1'));
    this.supportsWorkspaceGit = capabilities.includes('workspace.git.read.v1');
    this.supportsWorkspaceUpload = capabilities.includes('workspace.upload.v1');
    this.supportsSessionListArchiveFilter = capabilities.includes('remote.session.list.archive-filter.v1');
    this.onFrame = onFrame;
    this.hostSessionFormat = hostSessionFormat;
  }

  /** Open the `$events` stream (approval/question waterfalls). */
  async start(): Promise<void> {
    if (this.eventsStream !== undefined || this.closed) {
      return;
    }
    const handler: StreamHandler = new StreamHandler();
    handler.onFrame = (value: Object) => {
      this.routeEventFrame(value);
    };
    handler.onClosed = (error: RemoteGatewayError | undefined) => {
      this.eventsStream = undefined;
      // Rebuild both subscriptions together so an old approval can never use a new clientId.
      if (!this.closed) this.emitStreamFailure(error ?? new RemoteGatewayError('CLOSED', 'Events closed'));
    };
    const args: Record<string, Object> = {};
    const payload: Record<string, Object> = { 'args': args };
    this.eventsStream = await this.gateway.open('$events', payload, handler);
  }

  async leaveSession(): Promise<void> {
    this.followGeneration++;
    await this.closeFollowStream();
  }

  async close(notifyRemote: boolean): Promise<void> {
    this.followGeneration += 1;
    const follow: RemoteGatewayStream | undefined = this.followStream;
    this.followStream = undefined;
    this.assistantState = undefined;
    const events: RemoteGatewayStream | undefined = this.eventsStream;
    this.eventsStream = undefined;
    if (follow !== undefined) {
      follow.close(notifyRemote);
    }
    if (events !== undefined) {
      events.close(notifyRemote);
    }
    this.pendingEvents.clear();
    this.eventClientId = '';
    // 主动关闭连接：重开闸门必须同时关上，否则 onClosed 的定时器会在
    // 断线后仍去开流（新的连接会新建 client，旧 client 的重开纯属浪费）。
    this.closed = true;
  }

  async sessionList(timeoutMs?: number, archivedFilter?: string): Promise<HarnessRemoteSession[]> {
    const request: Record<string, Object> = {};
    const args: Record<string, Object> = { '_request': request };
    const effectiveFilter: string | undefined = this.supportsSessionListArchiveFilter
      ? (archivedFilter !== undefined && archivedFilter.length > 0 ? archivedFilter : 'active')
      : undefined;
    const value: Object = await this.callValue('session/list', args, timeoutMs, effectiveFilter);
    const root: Record<string, Object> | undefined = asRecord(value);
    const items: Object[] | undefined = root !== undefined ? asArray(root['items']) : undefined;
    const sessions: HarnessRemoteSession[] = [];
    if (items !== undefined) {
      for (const item of items) {
        const session: HarnessRemoteSession | undefined = normalizeSession(item);
        if (session !== undefined) {
          sessions.push(session);
          this.sessionsCache.set(session.sessionId, session);
        }
      }
    }
    logInfo('session/list -> ' + sessions.length + ' item(s)');
    // 安全：会话标题通常来自用户第一句 prompt，按 protocol §25 不变量 12 不得进日志
    for (const s0 of sessions) { logInfo('  session ' + s0.sessionId + ' blank=' + s0.blank); }
    return sessions;
  }

  /**
   * 新建会话。workspaceId 与 cwd 互斥（Host 侧会拒绝同时传）；
   * 指定 workspaceId 时由 Host 决定路径。
   */
  async sessionCreate(cwd: string, workspaceId: string = ''): Promise<string> {
    const trimmedWorkspaceId: string = workspaceId.trim();
    const trimmedCwd: string = cwd.trim();
    if (trimmedWorkspaceId.length === 0 && trimmedCwd.length === 0) {
      throw new RemoteGatewayError('INVALID_MESSAGE', 'A workspaceId or explicit workspace cwd is required to create a session.');
    }
    const request: Record<string, Object> = {};
    if (trimmedWorkspaceId.length > 0) {
      request['workspaceId'] = trimmedWorkspaceId;
    } else {
      request['cwd'] = cwd;
    }
    const args: Record<string, Object> = { 'request': request };
    const value: Object = await this.callValue('session/create', args);
    const root: Record<string, Object> | undefined = asRecord(value);
    const sessionId: string = root !== undefined ? jsonStr(root, 'sessionId', '') : '';
    logInfo('session/create -> ' + sessionId);
    if (sessionId.length === 0) {
      throw new RemoteGatewayError('INVALID_MESSAGE', 'The Host returned an invalid session creation result.');
    }
    return sessionId;
  }

  /**
   * Send one prompt.
   * mode='queue' 排在本轮之后，mode='steer' 立刻插话打断当前轮的下一步行动。
   */
  async sessionPrompt(sessionId: string, text: string, requestId: string,
    mode: string = 'queue', images: PromptImagePart[] = []): Promise<void> {
    // 顺序照 DSH：图片在前、文字在后；空文字时只发图片（协议要求 content 至少一项）
    const content: Object[] = [];
    for (const image of images) {
      const part: Record<string, Object> = {
        'type': 'image',
        'mediaType': image.mediaType,
        'data': image.base64
      };
      if (image.name.length > 0) {
        part['name'] = image.name;
      }
      content.push(part);
    }
    if (text.length > 0) {
      const block: Record<string, Object> = { 'type': 'text', 'text': text };
      content.push(block);
    }
    const request: Record<string, Object> = {
      'requestId': requestId,
      'sessionId': sessionId,
      'mode': mode,
      'content': content
    };
    const args: Record<string, Object> = { 'request': request };
    logInfo('session/prompt -> ' + sessionId + ' len=' + text.length + ' images=' + images.length
      + ' mode=' + mode + ' req=' + requestId);
    try {
      await this.callValue('session/prompt', args);
      logInfo('session/prompt ok -> ' + sessionId);
    } catch (error) {
      // ArkTS 不允许 throw 任意类型（arkts-limited-throw），统一归一成 RemoteGatewayError
      if (error instanceof RemoteGatewayError) {
        logError('session/prompt failed');
        throw error;
      }
      const detail: string = error instanceof Error ? error.message : String(error);
      logError('session/prompt failed');
      throw new RemoteGatewayError('PROMPT_FAILED', detail);
    }
  }

  async sessionCancel(sessionId: string): Promise<void> {
    const request: Record<string, Object> = { 'sessionId': sessionId };
    const args: Record<string, Object> = { 'request': request };
    await this.callValue('session/cancel', args);
  }

  /** Page older history through `session/page` (needs a live follow cursor). */
  async sessionPage(sessionId: string, beforeSeq: number, maxMessages: number): Promise<HistoryPage> {
    const cursor: number | undefined = this.followCursors.get(sessionId);
    const throughSeq: number = cursor !== undefined ? cursor : beforeSeq;
    const address: Record<string, Object> = { 'kind': 'session', 'sessionId': sessionId };
    const request: Record<string, Object> = {
      'address': address,
      'throughSeq': throughSeq,
      'beforeSeq': beforeSeq,
      'maxMessages': maxMessages
    };
    const args: Record<string, Object> = { 'request': request };
    const value: Object = await this.callValue('session/page', args);
    const root: Record<string, Object> | undefined = asRecord(value);
    const records: Object[] | undefined = root !== undefined ? asArray(root['records']) : undefined;
    const page: HistoryPage = new HistoryPage();
    page.entries = records !== undefined ? entriesFromRecords(records) : [];
    const boundary: Object | undefined = root?.['compactOldestSeq'];
    if (typeof boundary === 'number' && Number.isSafeInteger(boundary) && boundary >= 0 && boundary < beforeSeq) {
      page.compactOldestSeq = boundary;
    }
    page.hasMore = root !== undefined ? asBool(root['hasMore']) === true : false;
    page.throughSeq = throughSeq;
    return page;
  }

  /**
   * Load one session: without `beforeSeq` opens a fresh `session/follow`
   * stream (snapshot + live events); with `beforeSeq` pages older history.
   */
  async sessionHistory(sessionId: string, beforeSeq: number, maxMessages: number): Promise<HistoryPage> {
    if (beforeSeq >= 0) {
      return this.sessionPage(sessionId, beforeSeq, maxMessages);
    }
    const generation: number = ++this.followGeneration;
    await this.closeFollowStream();
    if (generation !== this.followGeneration) {
      throw new RemoteGatewayError('CANCELLED', 'The session follow was superseded.');
    }
    let page: HistoryPage;
    try {
      page = await this.openFollow(sessionId, maxMessages, generation);
    } catch (error) {
      // 偶发的一次「首帧没回来」（切直连的瞬间、主机刚好在回放大快照）不该直接糊用户一脸红条：
      // 关掉这条流，等 600ms 自动重开一次。只有第二次也失败才往上抛。
      if (error instanceof RemoteGatewayError && error.code === 'CANCELLED') {
        throw error;
      }
      const detail: string = error instanceof Error ? error.message : String(error);
      logWarn('openFollow failed once (');
      NetTrace.record('session/follow 自动重开', 0, '首次打开失败', true);
      await this.closeFollowStream();
      await delay(600);
      if (generation !== this.followGeneration) {
        throw new RemoteGatewayError('CANCELLED', 'The session follow was superseded.');
      }
      page = await this.openFollow(sessionId, maxMessages, generation);
    }
    if (generation !== this.followGeneration) {
      throw new RemoteGatewayError('CANCELLED', 'The session follow was superseded.');
    }
    return page;
  }

  private async openFollow(sessionId: string, maxMessages: number, generation: number): Promise<HistoryPage> {
    logInfo('openFollow sessionId=' + sessionId + ' maxMessages=' + maxMessages);
    let firstFrameResolve: ((value: Object) => void) | undefined = undefined;
    let firstFrameReject: ((error: RemoteGatewayError) => void) | undefined = undefined;
    const firstFrame: Promise<Object> = new Promise<Object>((resolve, reject) => {
      firstFrameResolve = resolve;
      firstFrameReject = reject;
    });
    const handler: StreamHandler = new StreamHandler();
    handler.onFrame = (value: Object) => {
      const resolveFirst: ((value: Object) => void) | undefined = firstFrameResolve;
      if (resolveFirst !== undefined) {
        firstFrameResolve = undefined;
        firstFrameReject = undefined;
        resolveFirst(value);
        return;
      }
      if (this.followGeneration !== generation) {
        return;
      }
      for (const entry of this.entriesFromFollowFrame(value)) {
        const payload: Record<string, Object> = {
          'type': 'session/event',
          'sessionId': sessionId,
          'event': entry.event
        };
        this.emitFrame('', payload);
      }
    };
    handler.onClosed = (error: RemoteGatewayError | undefined) => {
      if (this.followStream !== undefined && this.followStream.isClosed()) {
        this.followStream = undefined;
      }
      const rejectFirst: ((error: RemoteGatewayError) => void) | undefined = firstFrameReject;
      if (rejectFirst !== undefined) {
        firstFrameResolve = undefined;
        firstFrameReject = undefined;
        rejectFirst(error !== undefined ? error
          : new RemoteGatewayError('CANCELLED', 'The session follow closed.'));
        return;
      }
      if (this.followGeneration === generation && !this.closed) {
        this.emitStreamFailure(error ?? new RemoteGatewayError('CLOSED', 'Follow closed'));
      }
    };
    const address: Record<string, Object> = { 'kind': 'session', 'sessionId': sessionId };
    const request: Record<string, Object> = {
      'address': address,
      'maxMessages': maxMessages
    };
    // The Host gateway requires the Typert argument envelope { args: { request } };
    // `assistantStream` is a response-side snapshot field, never a request flag.
    const inner: Record<string, Object> = { 'request': request };
    const payload: Record<string, Object> = { 'args': inner };
    // 流打开给 12 秒、首帧 20 秒：TURN 半开时干等会让用户以为卡死，
    // 快速失败才能尽快走「重连并重新打开」。实测（中继下）打开 0.85s、首帧 0.77s，
    // 留 14 倍以上余量，正常慢也不会误判。
    // 打点分两段：打开 RPC（谁在拖：链路还是主机）与首帧快照（主机回放历史要多久）。
    // 打开 RPC 本身的耗时由 RemoteClientCore 以 endpoint 为标签记，这里只补首帧这一段。
    const openStartedAt: number = Date.now();
    const stream: RemoteGatewayStream = await this.gateway.open('session/follow', payload, handler, 12000);
    const openMs: number = Date.now() - openStartedAt;
    if (generation !== this.followGeneration) {
      stream.close(false);
      throw new RemoteGatewayError('CANCELLED', 'The session follow was superseded.');
    }
    this.followStream = stream;
    const firstFrameAt: number = Date.now();
    let first: Object;
    try {
      first = await withTimeout(firstFrame, 20000);
    } catch (error) {
      // ArkTS 不允许 throw 任意类型（arkts-limited-throw），统一归一成 RemoteGatewayError
      const detail: string = error instanceof Error ? error.message : String(error);
      NetTrace.record('session/follow 首帧 ✗', Date.now() - firstFrameAt,
        '打开 ' + openMs + 'ms · 首帧失败', true);
      if (error instanceof RemoteGatewayError) {
        throw error;
      }
      throw new RemoteGatewayError('FOLLOW_TIMEOUT', 'session/follow 首帧没回来：' + detail);
    }
    NetTrace.record('session/follow 首帧', Date.now() - firstFrameAt, '打开 ' + openMs + 'ms', true);
    if (generation !== this.followGeneration) {
      throw new RemoteGatewayError('CANCELLED', 'The session follow was superseded.');
    }
    const snapshot: Record<string, Object> | undefined = asRecord(first);
    if (snapshot === undefined || jsonStr(snapshot, 'type', '') !== 'snapshot') {
      await this.closeFollowStream();
      throw new RemoteGatewayError('INVALID_MESSAGE', 'The Host returned an invalid session follow snapshot.');
    }
    const cursorRaw: Object | undefined = snapshot['cursor'];
    if (typeof cursorRaw === 'number') {
      this.followCursors.set(sessionId, cursorRaw);
    }
    if (this.hostSessionFormat === 3) {
      this.assistantState = assistantStreamBaseline(snapshot['assistantStream']);
    }
    const records: Object[] | undefined = asArray(snapshot['records']);
    const page: HistoryPage = new HistoryPage();
    page.entries = records !== undefined ? entriesFromRecords(records) : [];
    const boundary: Object | undefined = snapshot['compactOldestSeq'];
    if (typeof boundary === 'number' && Number.isSafeInteger(boundary) && boundary >= 0) {
      page.compactOldestSeq = boundary;
    }
    page.hasMore = asBool(snapshot['hasMore']) === true;
    if (typeof cursorRaw === 'number') {
      page.throughSeq = cursorRaw;
    }
    return page;
  }

  /** Answer an `approval/requested` frame ('allowed-once' | 'rejected'). */
  async respondApproval(frameRpcId: string, sessionId: string, approvalId: string, outcome: string): Promise<void> {
    const eventId = frameRpcId;
    const pending = this.pendingEvents.get(eventId);
    if (!pending || pending.event !== 'approval/request' || pending.sessionId !== sessionId ||
      eventId !== approvalId || (outcome !== 'allowed-once' && outcome !== 'rejected')) {
      throw new Error('Invalid approval');
    }
    this.pendingEvents.delete(eventId);
    this.consumed.add(eventId);
    await this.respondEvent(eventId, outcome);
    const payload: Record<string, Object> = {
      'type': 'approval/resolved',
      'sessionId': sessionId,
      'approvalId': approvalId,
      'outcome': outcome
    };
    this.emitFrame('', payload);
  }

  private async respondEvent(eventId: string, value: Object): Promise<void> {
    if (this.eventClientId.length === 0) {
      throw new RemoteGatewayError('INVALID_MESSAGE', 'The Host event stream is not ready.');
    }
    const outcome: Record<string, Object> = {
      'kind': 'result',
      'value': value
    };
    const args: Record<string, Object> = {
      'clientId': this.eventClientId,
      'eventId': eventId,
      'outcome': outcome
    };
    const payload: Record<string, Object> = { 'args': args };
    await this.gateway.call('$events/result', payload);
  }

  private async callValue(endpoint: string, args: Record<string, Object>, timeoutMs?: number,
    archivedFilter?: string): Promise<Object> {
    const payload: Record<string, Object> = { 'args': args };
    const value: Object = await this.gateway.call(endpoint, payload, timeoutMs, archivedFilter);
    const root: Record<string, Object> | undefined = asRecord(value);
    if (root !== undefined) {
      const okValue: Object | undefined = root['ok'];
      if (okValue === true) {
        const inner: Object | undefined = root['value'];
        return inner !== undefined ? inner : new Object();
      }
      if (okValue === false) {
        const error: Record<string, Object> | undefined = asRecord(root['error']);
        if (error !== undefined) {
          throw new RemoteGatewayError(
            jsonStr(error, 'code', 'internal'),
            jsonStr(error, 'message', 'The Host rejected the Remote request.'));
        }
      }
    }
    return value;
  }

  private routeEventFrame(value: Object): void {
    const root: Record<string, Object> | undefined = asRecord(value);
    if (root === undefined) {
      return;
    }
    const type: string = jsonStr(root, 'type', '');
    if (type === 'ready') {
      this.eventClientId = jsonStr(root, 'clientId', '');
      return;
    }
    if (type === 'emit') {
      const event: string = jsonStr(root, 'event', '');
      const args: Object[] | undefined = asArray(root['args']);
      if (event.length > 0 && args !== undefined) {
        this.routeForwardedEvent(event, args);
      }
      return;
    }
    if (type === 'waterfall') {
      const eventId: string = jsonStr(root, 'eventId', '');
      const agentId: string = jsonStr(root, 'agentId', '');
      const event: string = jsonStr(root, 'event', '');
      const request: Record<string, Object> | undefined = asRecord(root['request']);
      if (eventId.length > 0 && agentId.length > 0 && request !== undefined) {
        this.routeWaterfall(event, eventId, agentId, request);
      }
      return;
    }
    if (type === 'cancel') {
      const eventId: string = jsonStr(root, 'eventId', '');
      if (eventId.length > 0) {
        this.cancelRemoteEvent(eventId);
      }
    }
  }

  /**
   * Forwarded session lifecycle (`{type:'emit', event, args}`)。
   *
   * 这些帧以前被整类丢掉，后果是：桌面上新建/改名的会话在手机上永远不出现，
   * 开跑的会话也一直显示原样，用户以为界面卡死。只取能驱动会话列表的几类，
   * 其余（policy/analytics 等）与聊天无关，不转发。
   */
  private routeForwardedEvent(event: string, args: Object[]): void {
    if (event === 'api-session/added' || event === 'api-session/updated') {
      // 这两类的 args[0] 是对象（带 sessionId/title/projections），不是裸 id。
      const raw: Record<string, Object> | undefined = args.length > 0 ? asRecord(args[0]) : undefined;
      if (raw === undefined) {
        return;
      }
      const added: HarnessRemoteSession | undefined = sessionFromForwarded(raw);
      if (added === undefined) {
        return;
      }
      const payload: Record<string, Object> = { 'type': 'session/add', 'session': added };
      if (event === 'api-session/added') {
        payload['known'] = this.sessionsCache.has(added.sessionId);
      }
      this.sessionsCache.set(added.sessionId, added);
      this.emitFrame('', payload);
      return;
    }
    if (event === 'api-session/removed') {
      const removed: string = args.length > 0 && typeof args[0] === 'string' ? args[0] as string : '';
      if (removed.length === 0) {
        return;
      }
      this.emitFrame('', { 'type': 'session/remove', 'sessionId': removed });
      return;
    }
    const sessionId: string = args.length > 0 && typeof args[0] === 'string' ? args[0] as string : '';
    if (sessionId.length === 0) {
      return;
    }
    if (event === 'api-session/status') {
      const running: boolean = args.length > 1 && args[1] === true;
      this.emitFrame('', { 'type': 'session/status', 'sessionId': sessionId, 'running': running });
      return;
    }
    if (event === 'api-session/activity') {
      const updatedAt: Object | undefined = args.length > 1 ? args[1] : undefined;
      if (typeof updatedAt !== 'number') {
        return;
      }
      this.emitFrame('', { 'type': 'session/activity', 'sessionId': sessionId, 'updatedAt': updatedAt });
      return;
    }
    if (event === 'api-session/error') {
      const message: string = args.length > 1 && typeof args[1] === 'string' ? args[1] as string : '';
      const payload: Record<string, Object> = { 'type': 'session/error', 'sessionId': sessionId };
      if (message.length > 0) {
        payload['message'] = message;
      }
      this.emitFrame('', payload);
    }
  }

  private routeWaterfall(event: string, eventId: string, sessionId: string,
    request: Record<string, Object>): void {
    if (event === 'approval/request') {
      if (this.consumed.has(eventId) || this.pendingEvents.has(eventId)) return;
      const pending: PendingRemoteEvent = new PendingRemoteEvent();
      pending.event = event;
      pending.eventId = eventId;
      pending.sessionId = sessionId;
      this.pendingEvents.set(eventId, pending);
      const payload: Record<string, Object> = {
        'type': 'approval/requested',
        'sessionId': sessionId,
        'approvalId': eventId,
        'toolName': jsonStr(request, 'toolName', 'Harness tool')
      };
      const callId: string = jsonStr(request, 'callId', '');
      if (callId.length > 0) {
        payload['callId'] = callId;
      }
      const reason: string = jsonStr(request, 'reason', '');
      if (reason.length > 0) {
        payload['reason'] = reason;
      }
      this.emitFrame(eventId, payload);
      return;
    }
    if (event === 'user-questions/request') {
      const pending: PendingRemoteEvent = new PendingRemoteEvent();
      pending.event = event;
      pending.eventId = eventId;
      pending.sessionId = sessionId;
      this.pendingEvents.set(eventId, pending);
      const questions: Object | undefined = request['questions'];
      const payload: Record<string, Object> = {
        'type': 'question/requested',
        'sessionId': sessionId,
        'questions': questions !== undefined ? questions : []
      };
      this.emitFrame(eventId, payload);
    }
  }

  private cancelRemoteEvent(eventId: string): void {
    const pending: PendingRemoteEvent | undefined = this.pendingEvents.get(eventId);
    if (pending === undefined) {
      return;
    }
    this.pendingEvents.delete(eventId);
    if (pending.event === 'approval/request') {
      const payload: Record<string, Object> = {
        'type': 'approval/resolved',
        'sessionId': pending.sessionId,
        'approvalId': eventId,
        'outcome': 'cancelled'
      };
      this.emitFrame('', payload);
      return;
    }
    const payload: Record<string, Object> = {
      'type': 'question/resolved',
      'sessionId': pending.sessionId,
      'questionRpcId': eventId,
      'outcome': 'cancelled'
    };
    this.emitFrame('', payload);
  }

  /** Follow frames: `event`/`chunks` records or v3 `assistant-stream` frames. */
  private entriesFromFollowFrame(value: Object): HarnessHistoryEntry[] {
    const root: Record<string, Object> | undefined = asRecord(value);
    if (root === undefined) {
      return [];
    }
    const type: string = jsonStr(root, 'type', '');
    if (this.hostSessionFormat === 3 && type === 'assistant-stream') {
      return this.entriesFromAssistantStream(root);
    }
    if (type === 'event') {
      const event: Record<string, Object> | undefined = asRecord(root['event']);
      return event !== undefined ? historyEntryFromEvent(event) : [];
    }
    if (type === 'chunks') {
      const event: Record<string, Object> | undefined = asRecord(root['event']);
      return event !== undefined ? entriesFromChunkRun(event) : [];
    }
    return [];
  }

  private entriesFromAssistantStream(frame: Record<string, Object>): HarnessHistoryEntry[] {
    const inner: Record<string, Object> | undefined = asRecord(frame['frame']);
    if (inner === undefined) {
      return [];
    }
    const type: string = jsonStr(inner, 'type', '');
    if (type === 'start') {
      const attempt: AssistantStreamState | undefined = assistantStreamAttempt(inner, 0);
      if (attempt !== undefined) {
        this.assistantState = attempt;
      }
      return [];
    }
    const attempt: AssistantStreamState | undefined = this.assistantState;
    if (type === 'end') {
      if (attempt !== undefined && jsonStr(inner, 'attemptId', '') === attempt.attemptId) {
        this.assistantState = undefined;
      }
      return [];
    }
    if (type !== 'chunk' || attempt === undefined
      || jsonStr(inner, 'attemptId', '') !== attempt.attemptId) {
      return [];
    }
    const indexRaw: Object | undefined = inner['index'];
    const timeRaw: Object | undefined = inner['time'];
    const chunk: Record<string, Object> | undefined = asRecord(inner['chunk']);
    if (typeof indexRaw !== 'number' || indexRaw !== attempt.nextIndex
      || typeof timeRaw !== 'number' || chunk === undefined) {
      return [];
    }
    attempt.nextIndex += 1;
    const data: Record<string, Object> = {
      'turn': attempt.turn,
      'step': attempt.step,
      'chunk': chunk
    };
    const event: HarnessSessionEvent = new HarnessSessionEvent();
    event.type = 'assistant/chunk';
    event.seq = attempt.startedAfterSeq + 1 - 1 / (attempt.nextIndex + 1);
    event.time = timeRaw;
    event.data = data;
    const entry: HarnessHistoryEntry = new HarnessHistoryEntry();
    entry.event = event;
    return [entry];
  }

  private emitStreamFailure(error: RemoteGatewayError): void {
    const errorObj: Record<string, Object> = {
      'code': error.code,
      'message': error.message
    };
    const payload: Record<string, Object> = {
      'type': 'stream/closed',
      'reason': 'failed',
      'error': errorObj
    };
    this.emitFrame('', payload);
  }

  private emitFrame(rpcId: string, payload: Record<string, Object>): void {
    const frame: HarnessClientFrame = new HarnessClientFrame();
    frame.rpcId = rpcId;
    frame.payload = payload;
    this.onFrame(frame);
  }

  private async closeFollowStream(): Promise<void> {
    const follow: RemoteGatewayStream | undefined = this.followStream;
    this.followStream = undefined;
    this.assistantState = undefined;
    if (follow !== undefined) {
      follow.close(true);
    }
  }
}

function delay(ms: number): Promise<void> {
  return new Promise<void>((resolve) => {
    setTimeout(() => {
      resolve();
    }, ms);
  });
}

function withTimeout(work: Promise<Object>, budgetMs: number): Promise<Object> {
  return new Promise<Object>((resolve, reject) => {
    const timer: number = setTimeout(() => {
      reject(new RemoteGatewayError('STREAM_TIMEOUT', 'The session follow did not open in time.'));
    }, budgetMs);
    work.then((value: Object) => {
      clearTimeout(timer);
      resolve(value);
    }, (error: Error) => {
      clearTimeout(timer);
      reject(error);
    });
  });
}

/** 时间字段既可能是毫秒也可能是秒；统一成毫秒。 */
function toMs(value: Object | undefined): number {
  if (typeof value !== 'number' || value <= 0) {
    return 0;
  }
  return value >= 1e12 ? value : value * 1000;
}

function normalizeSession(value: Object): HarnessRemoteSession | undefined {
  const root: Record<string, Object> | undefined = asRecord(value);
  if (root === undefined) {
    return undefined;
  }
  const session: HarnessRemoteSession = new HarnessRemoteSession();
  session.sessionId = jsonStr(root, 'sessionId', '');
  const updatedAt: Object | undefined = root['updatedAt'];
  const running: Object | undefined = root['running'];
  const blank: Object | undefined = root['blank'];
  if (session.sessionId.length === 0 || typeof updatedAt !== 'number'
    || typeof running !== 'boolean' || typeof blank !== 'boolean') {
    return undefined;
  }
  session.updatedAt = updatedAt >= 1e12 ? updatedAt : updatedAt * 1000;
  session.running = running;
  session.blank = blank;
  session.title = jsonStr(root, 'title', '');
  session.cwd = jsonStr(root, 'cwd', '');
  session.origin = jsonStr(root, 'origin', '');
  const projections: Record<string, Object> | undefined = asRecord(root['projections']);
  const values: Record<string, Object> | undefined = projections !== undefined
    ? asRecord(projections['values']) : undefined;
  if (session.title.length === 0 && values !== undefined) {
    // Hosts surface the display title through the whitelisted projection values
    // (`title`, `sessionTitle`, `conversationTitle`) rather than the row top level.
    const candidates: string[] = ['title', 'sessionTitle', 'conversationTitle'];
    for (const key of candidates) {
      const projected: string = jsonStr(values, key, '');
      if (projected.length > 0) {
        session.title = projected;
        break;
      }
    }
  }
  session.queued = parseQueuedPrompts(values);
  session.hasQueueSnapshot = asArray(asRecord(values?.['inbox'])?.['next-turn']) !== undefined;
  if (values !== undefined) {
    const stats: Record<string, Object> | undefined = asRecord(values['sessionStats']);
    const turnsRaw: Object | undefined = stats !== undefined ? stats['turns'] : undefined;
    if (typeof turnsRaw === 'number' && turnsRaw > 0) {
      session.turns = Math.floor(turnsRaw);
    }
    const pressure: Record<string, Object> | undefined = asRecord(values['contextPressure']);
    const projectedTokens: Object | undefined = pressure !== undefined ? pressure['projectedTokens'] : undefined;
    const contextWindow: Object | undefined = pressure !== undefined ? pressure['contextWindow'] : undefined;
    if (typeof projectedTokens === 'number' && typeof contextWindow === 'number' && contextWindow > 0) {
      const pct: number = Math.round(projectedTokens * 100 / contextWindow);
      session.contextPercent = Math.min(100, Math.max(1, pct));
    }
  }
  return session;
}

/**
 * 增量会话帧（`api-session/added|updated`）的宽松解析。
 *
 * 不能复用 `normalizeSession`：它要求 `updatedAt`/`running`/`blank` 都在，
 * 而这些增量帧往往只带 `sessionId` + `title`。以前正是因为这一层被拒，
 * 桌面新建的会话在手机列表里永远不出现、也没有名字。
 * 这里只要有 id 就收下，缺的字段由列表侧按现状补齐。
 */
function sessionFromForwarded(raw: Record<string, Object>): HarnessRemoteSession | undefined {
  const sessionId: string = jsonStr(raw, 'sessionId', jsonStr(raw, 'id', ''));
  if (sessionId.length === 0) {
    return undefined;
  }
  const session: HarnessRemoteSession = new HarnessRemoteSession();
  session.sessionId = sessionId;
  session.updatedAt = toMs(raw['updatedAt']);
  session.running = raw['running'] === true;
  // 增量帧通常不带 blank。缺字段时按「还没有内容」处理：没标题的会话本来就
  // 是刚建的，显示「新会话」比显示一串 sessionId 更贴近事实。
  session.blank = raw['blank'] !== false;
  session.origin = jsonStr(raw, 'origin', '');
  session.cwd = jsonStr(raw, 'cwd', '');
  session.title = jsonStr(raw, 'title', jsonStr(raw, 'name', ''));
  const projections: Record<string, Object> | undefined = asRecord(raw['projections']);
  const values: Record<string, Object> | undefined = projections !== undefined
    ? asRecord(projections['values']) : undefined;
  if (session.title.length === 0 && values !== undefined) {
    // 标题通常只在 projections.values 里，桌面也是从这里取。
    const candidates: string[] = ['title', 'sessionTitle', 'conversationTitle'];
    for (const key of candidates) {
      const projected: string = jsonStr(values, key, '');
      if (projected.length > 0) {
        session.title = projected;
        break;
      }
    }
  }
  return session;
}

function entriesFromRecords(records: Object[]): HarnessHistoryEntry[] {
  const entries: HarnessHistoryEntry[] = [];
  for (const record of records) {
    const root: Record<string, Object> | undefined = asRecord(record);
    if (root === undefined) {
      continue;
    }
    const type: string = jsonStr(root, 'type', '');
    const event: Record<string, Object> | undefined = asRecord(root['event']);
    if (event === undefined) {
      continue;
    }
    if (type === 'event') {
      const list: HarnessHistoryEntry[] = historyEntryFromEvent(event);
      for (const entry of list) {
        entries.push(entry);
      }
    } else if (type === 'chunks') {
      const list: HarnessHistoryEntry[] = entriesFromChunkRun(event);
      for (const entry of list) {
        entries.push(entry);
      }
    }
  }
  return entries;
}

function historyEntryFromEvent(event: Record<string, Object>): HarnessHistoryEntry[] {
  const type: string = jsonStr(event, 'type', '');
  const seqRaw: Object | undefined = event['seq'];
  const timeRaw: Object | undefined = event['time'];
  if (type.length === 0 || typeof seqRaw !== 'number' || typeof timeRaw !== 'number') {
    return [];
  }
  const sessionEvent: HarnessSessionEvent = new HarnessSessionEvent();
  sessionEvent.type = type;
  sessionEvent.seq = seqRaw;
  sessionEvent.time = timeRaw;
  const data: Record<string, Object> | undefined = asRecord(event['data']);
  sessionEvent.data = data !== undefined ? data : {};
  const entry: HarnessHistoryEntry = new HarnessHistoryEntry();
  entry.event = sessionEvent;
  return [entry];
}

/** Expand one compact `chunkrow/*` history record into `assistant/chunk` events. */
function entriesFromChunkRun(event: Record<string, Object>): HarnessHistoryEntry[] {
  const type: string = jsonStr(event, 'type', '');
  const seqRaw: Object | undefined = event['seq'];
  const timeRaw: Object | undefined = event['time'];
  const data: Record<string, Object> | undefined = asRecord(event['data']);
  if (type.length === 0 || typeof seqRaw !== 'number' || typeof timeRaw !== 'number'
    || data === undefined) {
    return [];
  }
  const seq: number = seqRaw;
  const time: number = timeRaw;
  const turnRaw: Object | undefined = data['turn'];
  const stepRaw: Object | undefined = data['step'];
  const indexRaw: Object | undefined = data['index'];
  const dt: number[] = [];
  const dtRaw: Object[] | undefined = asArray(data['dt']);
  if (dtRaw !== undefined) {
    for (const item of dtRaw) {
      if (typeof item === 'number') {
        dt.push(item);
      }
    }
  }
  const entries: HarnessHistoryEntry[] = [];
  if (type === 'chunkrow/text-chunks' || type === 'chunkrow/reasoning-chunks') {
    const texts: string[] = [];
    const textsRaw: Object[] | undefined = asArray(data['texts']);
    if (textsRaw !== undefined) {
      for (const item of textsRaw) {
        if (typeof item === 'string') {
          texts.push(item);
        }
      }
    }
    let currentTime: number = time;
    for (let offset = 0; offset < texts.length; offset++) {
      if (offset > 0 && offset - 1 < dt.length) {
        currentTime += dt[offset - 1];
      }
      const chunk: Record<string, Object> = {
        'type': type === 'chunkrow/text-chunks' ? 'text-delta' : 'reasoning-delta',
        'text': texts[offset]
      };
      if (typeof indexRaw === 'number') {
        chunk['index'] = indexRaw;
      }
      entries.push(chunkEntry(chunk, seq + offset, currentTime, turnRaw, stepRaw));
    }
    return entries;
  }
  if (type !== 'chunkrow/tool-call-chunks') {
    return entries;
  }
  const args: string[] = [];
  const argsRaw: Object[] | undefined = asArray(data['args']);
  if (argsRaw !== undefined) {
    for (const item of argsRaw) {
      if (typeof item === 'string') {
        args.push(item);
      }
    }
  }
  let currentTime: number = time;
  for (let offset = 0; offset < args.length; offset++) {
    if (offset > 0 && offset - 1 < dt.length) {
      currentTime += dt[offset - 1];
    }
    const chunk: Record<string, Object> = {
      'type': 'tool-call-delta',
      'argumentsDelta': args[offset]
    };
    if (typeof indexRaw === 'number') {
      chunk['index'] = indexRaw;
    }
    const id: string = jsonStr(data, 'id', '');
    if (id.length > 0) {
      chunk['id'] = id;
    }
    const name: string = jsonStr(data, 'name', '');
    if (name.length > 0) {
      chunk['name'] = name;
    }
    entries.push(chunkEntry(chunk, seq + offset, currentTime, turnRaw, stepRaw));
  }
  return entries;
}

function chunkEntry(chunk: Record<string, Object>, seq: number, time: number,
  turnRaw: Object | undefined, stepRaw: Object | undefined): HarnessHistoryEntry {
  const data: Record<string, Object> = { 'chunk': chunk };
  if (typeof turnRaw === 'number') {
    data['turn'] = turnRaw;
  }
  if (typeof stepRaw === 'number') {
    data['step'] = stepRaw;
  }
  const event: HarnessSessionEvent = new HarnessSessionEvent();
  event.type = 'assistant/chunk';
  event.seq = seq;
  event.time = time;
  event.data = data;
  const entry: HarnessHistoryEntry = new HarnessHistoryEntry();
  entry.event = event;
  return entry;
}

function assistantStreamBaseline(value: Object | undefined): AssistantStreamState | undefined {
  const root: Record<string, Object> | undefined = asRecord(value);
  if (root === undefined) {
    return undefined;
  }
  const attempt: Record<string, Object> | undefined = asRecord(root['activeAttempt']);
  return attempt !== undefined ? assistantStreamAttempt(attempt, 0) : undefined;
}

function assistantStreamAttempt(value: Record<string, Object>, defaultNextIndex: number):
  AssistantStreamState | undefined {
  const nextIndexRaw: Object | undefined = value['nextIndex'];
  const nextIndex: number = typeof nextIndexRaw === 'number' ? nextIndexRaw : defaultNextIndex;
  const startedAfterSeq: Object | undefined = value['startedAfterSeq'];
  const turnRaw: Object | undefined = value['turn'];
  const stepRaw: Object | undefined = value['step'];
  if (typeof startedAfterSeq !== 'number' || typeof turnRaw !== 'number'
    || typeof stepRaw !== 'number') {
    return undefined;
  }
  const state: AssistantStreamState = new AssistantStreamState();
  state.attemptId = jsonStr(value, 'attemptId', '');
  state.startedAfterSeq = startedAfterSeq;
  state.turn = turnRaw;
  state.step = stepRaw;
  state.nextIndex = nextIndex;
  if (state.attemptId.length === 0) {
    return undefined;
  }
  return state;
}
