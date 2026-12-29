import { NativeDesign } from '../services/NativeDesign';
import { RemoteAccount } from './RemoteAccount';
import { RemoteLine, RemoteThread } from './RemoteThread';
import { RemoteHostDevice } from './model/Types';
import { HarnessClientFrame, HarnessRemoteSession, HarnessSessionEvent, HistoryPage } from './net/HarnessClient';
import { jsonStr } from './protocol/Types';
import { randomId } from './crypto/Bytes';

@Component
export struct RemotePanel {
  @StorageLink('nativeSafeTop') private safeTop: number = 0;
  @StorageLink('nativeSafeBottom') private safeBottom: number = 0;

  dark: boolean = false;
  fixture: string = '';
  register: (panel: RemotePanel) => void = () => {};
  exit: () => void = () => {};
  private account: RemoteAccount = new RemoteAccount();
  private thread: RemoteThread = new RemoteThread();
  private scroll: Scroller = new Scroller();
  private followTail: boolean = true;
  private before: number = -1;
  @State private more: boolean = false;
  @State private hostLabel: string = '';
  private host: string = '';
  private session: string = '';
  private pending: HarnessClientFrame[] = [];
  private buffer?: HarnessSessionEvent[];
  private timer: number = -1;
  private attempts: number = 0;
  @State private page: string = 'login';
  @State private server: string = '';
  @State private email: string = '';
  @State private password: string = '';
  @State private code: string = '';
  @State private text: string = '';
  @State private cwd: string = '';
  @State private busy: boolean = false;
  @State private error: string = '';
  @State private hosts: RemoteHostDevice[] = [];
  @State private sessions: HarnessRemoteSession[] = [];
  @State private lines: RemoteLine[] = [];
  @State private running: boolean = false;
  @State private approval: string = '';

  aboutToAppear(): void {
    this.register(this);
    if (this.fixture) {
      this.server = 'https://remote.example.org';
      this.email = 'demo@example.org';
      if (this.fixture === 'remote-chat') this.demoChat();
      if (this.fixture === 'remote-verify') this.page = 'verify';
      if (this.fixture === 'remote-hosts') {
        this.page = 'hosts';
        this.run(() => this.refresh());
      }
      if (this.fixture === 'remote-sessions') {
        this.hostLabel = '演示电脑';
        this.run(() => this.connect());
      }
      if (this.fixture === 'remote-offline') this.page = 'offline';
      return;
    }
    this.run(async () => {
      if (await this.account.init(this.getUIContext().getHostContext()!)) {
        this.page = 'hosts';
        this.hosts = await this.account.hosts();
      }
    });
  }

  aboutToDisappear(): void {
    this.account.disposed = true;
    this.disconnect();
  }

  private run(task: () => Promise<void>, write: boolean = false): void {
    if (this.busy || this.account.disposed) return;
    this.busy = true;
    this.error = '';
    task().catch(() => {
      this.error = write ? '结果未确认，请核对会话。不会自动重发。' : '操作失败，请检查 HTTPS 地址、账号或主机连接';
    }).finally(() => {
      this.busy = false;
    });
  }

  private disconnect(): void {
    clearTimeout(this.timer);
    this.account.close();
    this.pending = [];
    this.approval = '';
    this.buffer = undefined;
    this.lines = [];
    this.thread = new RemoteThread();
    this.more = false;
    this.running = false;
    this.text = '';
  }

  private lost(): void {
    this.disconnect();
    this.page = 'offline';
    if (this.attempts++ < 3) this.retry();
  }

  private retry(): void {
    this.timer = setTimeout(() => {
      if (this.page !== 'offline' || this.account.disposed) return;
      if (this.busy) this.retry();
      else this.run(() => this.connect());
    }, 1500 * this.attempts);
  }

  private async connect(): Promise<void> {
    clearTimeout(this.timer);
    if (this.fixture) {
      const row = new HarnessRemoteSession();
      row.sessionId = 'sample';
      row.title = '发布检查';
      this.sessions = [row];
      if (this.session) this.demoChat();
      else this.page = 'sessions';
      return;
    }
    try {
      const client = await this.account.connect(this.host, (f: HarnessClientFrame) => this.receive(f),
        () => this.lost());
      const rows = await client.sessionList();
      if (this.account.client !== client) return;
      this.sessions = rows;
      if (this.session) await this.open(this.session);
      else this.page = 'sessions';
      this.attempts = 0;
    } catch (error) {
      if (this.page === 'offline') this.lost();
      else this.disconnect();
      throw new Error('Connect');
    }
  }

  private showApproval(): void {
    const request = this.pending.find((f: HarnessClientFrame) => f.payload['sessionId'] === this.session);
    this.approval = request ? jsonStr(request.payload, 'toolName', '') + ' ' + jsonStr(request.payload, 'reason', '') : '';
  }

  private receive(f: HarnessClientFrame): void {
    const p = f.payload;
    if (p['type'] === 'stream/closed') {
      this.lost();
      return;
    }
    if (p['type'] === 'approval/requested' && f.rpcId && p['sessionId'] && p['approvalId'] === f.rpcId) {
      if (!this.pending.some((item: HarnessClientFrame) => item.rpcId === f.rpcId)) this.pending.push(f);
    }
    if (p['type'] === 'approval/resolved') {
      this.pending = this.pending.filter((item: HarnessClientFrame) => item.rpcId !== p['approvalId']);
    }
    if (!this.session || p['sessionId'] !== this.session) return;
    this.showApproval();
    if (p['type'] === 'session/status') {
      this.running = this.thread.running = p['running'] === true;
    }
    if (p['type'] === 'session/event') {
      const event = p['event'] as HarnessSessionEvent;
      if (this.buffer) this.buffer.push(event);
      else {
        this.thread.apply(event.type, event.data, event.seq);
        this.renderThread();
      }
    }
  }

  private renderThread(): void {
    this.lines = this.thread.lines.slice();
    this.running = this.thread.running;
  }

  private cursor(page: HistoryPage): void {
    let oldest = page.compactOldestSeq ?? -1;
    for (const entry of page.entries) {
      const seq = entry.event.seq;
      if (Number.isSafeInteger(seq) && seq > 0 && (oldest < 0 || seq < oldest)) oldest = seq;
    }
    this.more = page.hasMore && oldest > 0 && (this.before < 0 || oldest < this.before);
    this.before = oldest;
  }

  private async earlier(): Promise<void> {
    const older = new RemoteThread();
    if (this.fixture) {
      this.more = false;
      const row = new RemoteLine();
      row.text = '准备发布检查。';
      this.lines = [row].concat(this.lines);
      return;
    }
    const client = this.account.client;
    if (!client || this.before < 0) return;
    const page = await client.sessionPage(this.session, this.before, 100);
    if (client !== this.account.client) return;
    for (const entry of page.entries) older.apply(entry.event.type, entry.event.data, entry.event.seq);
    this.cursor(page);
    this.thread.lines = older.lines.concat(this.thread.lines);
    this.renderThread();
  }

  private async open(id: string): Promise<void> {
    if (this.fixture) {
      this.demoChat();
      return;
    }
    const client = this.account.client;
    if (!client || !id) throw new Error('Offline');
    this.followTail = true;
    this.session = id;
    this.buffer = [];
    try {
      const page = await client.sessionHistory(id, -1, 100);
      if (this.account.client !== client) return;
      this.thread = new RemoteThread();
      this.before = -1;
      this.cursor(page);
      this.thread.running = this.sessions.find((s: HarnessRemoteSession) => s.sessionId === id)?.running === true;
      for (const entry of page.entries) this.thread.apply(entry.event.type, entry.event.data, entry.event.seq);
      for (const event of this.buffer) this.thread.apply(event.type, event.data, event.seq);
      this.renderThread();
      this.showApproval();
      this.page = 'chat';
    } catch (error) {
      if (this.account.client === client) this.session = '';
      throw new Error('History');
    } finally {
      this.buffer = undefined;
    }
  }

  private demoChat(): void {
    this.page = 'chat';
    this.hostLabel = '演示电脑';
    this.session = 'sample';
    this.more = true;
    const question = new RemoteLine();
    question.user = true;
    question.text = '发布前帮我检查一下断线重连，确认消息不会重复发送。';
    const row = new RemoteLine();
    row.text = '已读取变更，准备运行两项测试。\n\n1. 断线后恢复会话历史。\n2. 发送后丢失回执时，不自动重发消息。';
    this.lines = [question, row];
    this.approval = '执行单元测试';
    this.running = true;
  }

  private decide(allow: boolean): void {
    this.run(async () => {
      const request = this.pending.find((f: HarnessClientFrame) => f.payload['sessionId'] === this.session);
      this.approval = '';
      if (!request || !this.account.client) return;
      this.pending = this.pending.filter((f: HarnessClientFrame) => f !== request);
      await this.account.client.respondApproval(request.rpcId, this.session, request.rpcId,
        allow ? 'allowed-once' : 'rejected');
      this.showApproval();
    }, true);
  }

  private async refresh(): Promise<void> {
    if (this.fixture) {
      const host = new RemoteHostDevice();
      host.name = '演示电脑';
      host.deviceId = 'demo';
      host.online = true;
      this.hosts = [host];
    } else this.hosts = await this.account.hosts();
  }

  private async login(): Promise<void> {
    const password = this.password;
    const code = this.code;
    this.password = '';
    this.code = '';
    if (!this.fixture) await this.account.login(this.server, this.email, password, code);
    if (this.fixture ? this.page === 'login' : !!this.account.challenge) {
      this.page = 'verify';
      return;
    }
    this.page = 'hosts';
    await this.refresh();
  }

  back(): void {
    if (this.busy) return;
    this.error = '';
    if (this.page === 'chat') {
      this.session = '';
      this.lines = [];
      this.text = '';
      this.approval = '';
      this.page = 'sessions';
      this.run(async () => {
        const client = this.account.client;
        if (client) {
          await client.leaveSession();
          const rows = await client.sessionList();
          if (this.account.client === client) this.sessions = rows;
        }
      });
    } else if (this.page === 'offline' || this.page === 'sessions') {
      this.disconnect();
      this.session = '';
      this.sessions = [];
      this.cwd = '';
      this.page = 'hosts';
    } else if (this.page === 'verify') {
      this.account.challenge = '';
      this.code = '';
      this.page = 'login';
    } else this.exit();
  }

  @Builder
  private action(label: string, id: string, click: () => void) {
    Button(label).id('remote-' + id).fontSize(14).height(40).borderRadius(12)
      .backgroundColor(id === 'send' || id === 'login' || id === 'verify' ? NativeDesign.accentSurface(this.dark) : NativeDesign.field(this.dark))
      .fontColor(id === 'send' || id === 'login' || id === 'verify' ? NativeDesign.accent(this.dark) : NativeDesign.textPrimary(this.dark))
      .enabled(!this.busy).onClick(click)
  }

  @Builder
  private content() {
    if (this.page === 'login') {
      TextInput({ text: this.server, placeholder: 'https:// 服务器地址' }).id('remote-server')
        .onChange((s: string) => { this.server = s; })
      TextInput({ text: this.email, placeholder: '邮箱' }).type(InputType.Email).id('remote-email')
        .onChange((s: string) => { this.email = s; })
      TextInput({ text: this.password, placeholder: '密码' }).type(InputType.Password).id('remote-password')
        .onChange((s: string) => { this.password = s; })
      this.action('登录并登记设备', 'login', () => this.run(() => this.login()))
    } else if (this.page === 'verify') {
      TextInput({ text: this.code, placeholder: '二次验证码' }).type(InputType.Password).id('remote-code')
        .onChange((s: string) => { this.code = s; })
      this.action('验证', 'verify', () => this.run(() => this.login()))
    } else if (this.page === 'hosts') {
      this.action('刷新主机', 'refresh', () => this.run(() => this.refresh()))
      ForEach(this.hosts, (h: RemoteHostDevice) => {
        this.action(h.name + (h.online ? ' · 在线' : h.presenceKnown ? ' · 离线' : ' · 连接'), 'host-' + h.deviceId, () => {
          if (h.online || !h.presenceKnown) {
            this.host = h.deviceId;
            this.hostLabel = h.name;
            this.attempts = 0;
            this.run(() => this.connect());
          }
        })
      })
    } else if (this.page === 'offline') {
      Text('连接中断，仅恢复读取。请核对上次操作。').fontColor(NativeDesign.textPrimary(this.dark))
      this.action('重新连接', 'retry', () => this.run(() => this.connect()))
    } else if (this.page === 'sessions') {
      TextInput({ text: this.cwd, placeholder: '主机工作目录' }).id('remote-cwd')
        .onChange((s: string) => { this.cwd = s; })
      this.action('新建会话', 'create', () => this.run(async () => {
        if (this.fixture) this.demoChat();
        else if (this.cwd.trim() && this.account.client) await this.open(await this.account.client.sessionCreate(this.cwd));
        else this.error = '请填写主机工作目录';
      }, true))
      ForEach(this.sessions, (s: HarnessRemoteSession) => {
        this.action(s.title || s.cwd || '未命名会话', 'session-' + s.sessionId, () => this.run(() => this.open(s.sessionId)))
      })
    } else {
      if (this.more) {
        this.action('加载更早消息', 'earlier', () => {
          this.followTail = false;
          this.run(() => this.earlier());
        })
      }
      ForEach(this.lines, (line: RemoteLine) => {
        Text(line.text).fontSize(16).lineHeight(24).width('100%')
          .fontColor(NativeDesign.textPrimary(this.dark)).padding(10)
          .backgroundColor(line.user ? NativeDesign.field(this.dark) : Color.Transparent).borderRadius(12)
      }, (line: RemoteLine, i: number) => i + ':' + line.text)
    }
  }

  build() {
    Column({ space: 10 }) {
      Row({ space: 8 }) {
        this.action('返回', 'back', () => this.back())
        Text(this.page === 'chat' || this.page === 'sessions' ? 'Remote · ' + this.hostLabel : 'DSH Remote')
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).fontWeight(FontWeight.Medium).layoutWeight(1).fontColor(NativeDesign.textPrimary(this.dark))
        if (this.page !== 'login' && this.page !== 'verify') {
          this.action('退出', 'logout', () => this.run(async () => {
            this.disconnect();
            this.page = 'hosts';
            this.host = '';
            this.hostLabel = '';
            this.hosts = [];
            this.sessions = [];
            this.email = '';
            this.cwd = '';
            this.session = '';
            if (!this.fixture) await this.account.logout();
            this.page = 'login';
          }))
        }
      }.width('100%')
      if (this.busy) { LoadingProgress().width(24).height(24) }
      if (this.error) { Text(this.error).fontColor(NativeDesign.danger(this.dark)) }
      Scroll(this.scroll) {
        Column({ space: 12 }) { this.content() }.width('100%')
          .onAreaChange(() => {
            if (this.page === 'chat' && this.followTail) this.scroll.scrollEdge(Edge.Bottom);
          })
      }.layoutWeight(1).align(Alignment.Top).width('100%').enabled(!this.busy)
        .onScrollFrameBegin((offset: number) => {
          if (offset < 0) this.followTail = false;
          return { offsetRemain: offset };
        })
        .onReachEnd(() => { this.followTail = true; })
      if (this.page === 'chat') {
        if (this.approval) {
          Text(this.approval).fontColor(NativeDesign.textPrimary(this.dark))
          Row({ space: 10 }) {
            this.action('仅允许一次', 'allow', () => this.decide(true))
            this.action('拒绝', 'reject', () => this.decide(false))
          }
        }
        TextInput({ text: this.text, placeholder: '发送文本消息' }).id('remote-input').enabled(!this.busy)
          .onChange((s: string) => { this.text = s; })
        Row({ space: 10 }) {
          this.action('发送', 'send', () => this.run(async () => {
            const message = this.text.trim();
            if (!message) return;
            this.text = '';
            if (this.fixture) {
              const line = new RemoteLine();
              line.user = true;
              line.text = message;
              this.lines = this.lines.concat([line]);
              this.running = true;
            } else await this.account.client?.sessionPrompt(this.session, message, randomId());
          }, true))
          if (this.running) {
            this.action('取消运行', 'cancel', () => this.run(async () => {
              if (this.fixture) this.running = false;
              else await this.account.client?.sessionCancel(this.session);
            }, true))
          }
          if (this.fixture) { this.action('模拟断线', 'drop', () => this.lost()) }
        }
      }
    }.padding({ top: this.safeTop + 8, bottom: this.safeBottom + 8, left: 16, right: 16 })
      .height('100%').width('100%').backgroundColor(NativeDesign.base(this.dark))
  }
}
