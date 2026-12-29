import test from 'node:test';
import assert from 'node:assert/strict';
import { registerHooks, stripTypeScriptTypes } from 'node:module';
import { readFileSync } from 'node:fs';

// Execute the actual ArkTS protocol modules. Only platform bindings and the
// network boundary are replaced. No test ever contacts a device or server.
const root = new URL('../../harmony/entry/src/main/ets/remote/', import.meta.url);
const hooks = registerHooks({
  resolve(name, context, next) {
    if (name.startsWith('@kit.')) return { shortCircuit: true, url: 'kit:platform' };
    if (context.parentURL?.startsWith(root.href) && name.startsWith('.')) {
      return { shortCircuit: true, url: new URL(name + '.ets', context.parentURL).href };
    }
    return next(name, context);
  },
  load(url, context, next) {
    if (url === 'kit:platform') return { shortCircuit: true, format: 'module', source: `
      export const common={}, asset={}, http={}, preferences={}, webSocket={}, util={}, webview={};
      export const url={URL:{parseURL: value => new URL(value)}};
      export const cryptoFramework={createRandom:()=>({generateRandomSync:n=>({data:crypto.getRandomValues(new Uint8Array(n))})})};
    ` };
    if (!url.startsWith(root.href)) return next(url, context);
    let raw = readFileSync(new URL(url), 'utf8');
    // Exercise the controller without rendering ArkUI or emulating its lifecycle.
    if (url.endsWith('/RemotePanel.ets')) {
      raw = raw.split('  @Builder')[0].replace(/^import .*NativeDesign.*$/m,'')
        .replace('@Component','class Scroller {}').replace('export struct','export class')
        .replace(/@StorageLink\([^)]*\) /g, '').replaceAll('@State ', '') + '}';
    }
    const source = stripTypeScriptTypes(raw) + [...raw.matchAll(/export interface (\w+)/g)]
      .map(([,name]) => 'export const ' + name + '=undefined;').join('');
    return { shortCircuit: true, format: 'module', source };
  },
});
const { HarnessAlphaClient } = await import(new URL('net/HarnessClient.ets', root));
const { RemoteThread } = await import(new URL('RemoteThread.ets', root));
const { RemoteAccount } = await import(new URL('RemoteAccount.ets', root));
const { RemoteServerApi, websocketUrl } = await import(new URL('net/ServerApi.ets', root));
const { NoiseIkInitiator } = await import(new URL('crypto/NoiseIk.ets', root));
const { fromBase64Url: decode, toBase64Url: encode } = await import(new URL('crypto/Bytes.ets', root));
const { RelayTransport, RelayTransportOptions } = await import(new URL('net/RelayTransport.ets', root));
const { RemotePanel } = await import(new URL('RemotePanel.ets', root));
hooks.deregister();

test('Remote rejects insecure URLs and changed authorized host keys before dialing', async t => {
  assert.throws(() => websocketUrl('http://example.org'));
  assert.equal(websocketUrl('https://example.org'), 'wss://example.org/ws/v1/connect');
  const account = new RemoteAccount();
  account.config.baseUrl = 'https://example.org';
  account.store = {
    loadIdentity: async () => ({deviceId:'test'}),
    loadCredentials: async () => ({accessTokenExpiresAt: Date.now() + 600000}),
    loadHostPins: () => ({host:'original'}),
  };
  t.mock.method(RemoteServerApi.prototype, 'deviceFor', async () =>
    ({deviceId:'host', role:'host', identityKey:'different'}));
  await assert.rejects(account.connect('host'), /Host/);
});

function fixture() {
  const calls = [], frames = [], listeners = new Set();
  const emit = (streamId, value) => listeners.forEach(fn =>
    fn({event:'harness.remote.frame', data:{streamId, hasValue:true, value}}));
  const core = {
    onEvent(fn) { listeners.add(fn); return () => listeners.delete(fn); },
    onClose() { return () => {}; },
    async rpc(method, args) {
      calls.push({method,...args});
      if (method === 'harness.remote.stream.open') {
        emit(args.streamId, args.endpoint === '$events' ? {type:'ready',clientId:'client'} :
          {type:'snapshot',cursor:1,records:[{type:'event',event:{type:'turn/start',seq:1,time:1}}]});
        return {};
      }
      if (args.endpoint === 'session/prompt') throw new Error('lost reply');
      if (args.endpoint === 'session/list') return {ok:true,value:{items:[
        {sessionId:'s',updatedAt:1,running:false,blank:false,title:'demo'}]}};
      return {ok:true,value:{sessionId:'s'}};
    },
  };
  const client = new HarnessAlphaClient(core, 3, frame => frames.push(frame), []);
  return {client,calls,frames,emit};
}

test('Remote list, creation, lost prompt response and cancel preserve request envelopes with no replay', async () => {
  const {client,calls} = fixture();
  assert.equal((await client.sessionList())[0].sessionId, 's');
  assert.equal(await client.sessionCreate('/demo'), 's');
  await assert.rejects(client.sessionPrompt('s','sample','unique'));
  await client.sessionCancel('s');
  await assert.rejects(client.gateway.call('terminal/open',{}));
  assert.deepEqual(calls.map(c => c.endpoint), ['session/list','session/create','session/prompt','session/cancel']);
  assert.deepEqual(calls[1].payload.args.request, {cwd:'/demo'});
  assert.deepEqual(calls[2].payload.args.request, {sessionId:'s',requestId:'unique',mode:'queue',
    content:[{type:'text',text:'sample'}]});
  assert.deepEqual(calls[3].payload.args.request, {sessionId:'s'});
});

test('Remote follow snapshot, delta de-duplication and final replacement', async () => {
  const {client,calls,frames,emit} = fixture();
  const page = await client.sessionHistory('s',-1,100);
  assert.equal(page.entries[0].event.type,'turn/start');
  const thread = new RemoteThread();
  for (const seq of [2,2,3]) {
    emit(calls[0].streamId,{type:'event',event:{type:'assistant/chunk',time:2,seq,
      data:{turn:1,step:1,chunk:{type:'text-delta',text:'a'}}}});
  }
  for (const {payload} of frames) {
    assert.equal(payload.sessionId,'s');
    thread.apply(payload.event.type,payload.event.data,payload.event.seq);
  }
  assert.equal(thread.lines[0].text,'aa');
  thread.apply('assistant/message',{turn:1,step:1,message:{content:[{type:'text',text:'done'}]}},4);
  assert.deepEqual(thread.lines.map(l=>l.text),['done']);
  await client.close(false);
});

test('Remote approvals are scoped to the pending session and consumed once', async () => {
  const {client,calls,emit} = fixture();
  await client.start();
  emit(calls[0].streamId,{type:'waterfall',event:'approval/request',eventId:'r',agentId:'s',request:{}});
  const answer = (id, value) => client.respondApproval('r',id,'r',value);
  await assert.rejects(answer('other','allowed-once'));
  await assert.rejects(answer('s','always'));
  await answer('s','allowed-once');
  await assert.rejects(answer('s','rejected'));
  assert.equal(calls.length,2);
  assert.equal(calls[1].endpoint,'$events/result');
  assert.deepEqual(calls[1].payload.args,{clientId:'client',eventId:'r',outcome:{kind:'result',value:'allowed-once'}});
  await client.close(false);
});

test('Remote login, scoped second factor, device enrollment, recovery and logout', async t => {
  const account = new RemoteAccount();
  const origin = 'https://example.org', email = 'test@example.org';
  const challenge = 'a'.repeat(43), token = crypto.randomUUID();
  const pair = {accessToken:crypto.randomUUID(), refreshToken:crypto.randomUUID()};
  const device = {deviceId:'demo', publicKey:'test-only'};
  let saved, config, resets = 0;
  account.store = {
    resetIdentity: async () => { saved = undefined; resets++; },
    saveConfig: async value => { config = value; },
    saveCredentials: async value => { saved = value; },
    loadCredentials: async () => saved,
    loadIdentity: async () => device,
    loadOrCreateIdentity: async () => device,
  };
  const requests = [];
  t.mock.method(RemoteServerApi.prototype, 'requestText', async (path, method, body, bearer) => {
    requests.push(path);
    if (path.endsWith('/login')) return JSON.stringify({twoFactorRequired:true,challenge});
    if (path.endsWith('/verify')) {
      assert.equal(JSON.parse(body).challenge,challenge);
      return JSON.stringify({token,account:email});
    }
    if (path.endsWith('/register')) {
      assert.equal(JSON.parse(body).device.identityKey,device.publicKey);
      assert.equal(bearer,requests.length === 3 ? token : undefined);
      return JSON.stringify(pair);
    }
    assert.equal(bearer,pair.accessToken);
    return JSON.stringify({items:[{role:'host',deviceId:'host',membershipId:'member'}, {role:'client',deviceId:'client'}]});
  });
  await account.login(origin,email,crypto.randomUUID(),'');
  assert.equal(saved,undefined);
  await assert.rejects(account.login('https://other.example.org',email,'',''),/changed/);
  await account.login(origin,email,'','000000');
  assert.equal(config.email,email);
  assert.equal(saved.accessToken,pair.accessToken);
  assert.deepEqual((await account.hosts()).map(h=>h.deviceId),['host']);
  assert.deepEqual(requests.slice(0,4),['/api/v1/auth/login','/api/v1/auth/2fa/verify',
    '/api/v1/devices/register','/api/v1/devices/register']);
  await account.logout();
  assert.equal(resets,2);
  assert.equal(saved,undefined);
  assert.equal(config.baseUrl,'');
});

test('Remote enforces WSS on both control and separately allocated relay sockets', async () => {
  const options = new RelayTransportOptions();
  assert.throws(() => new RelayTransport('ws://example.org',options), /WSS/);
  const relay = new RelayTransport('wss://example.org',options);
  await assert.rejects(relay.openDataSocket('ws://example.org','',0), /WSS/);
});

// Public synthetic interoperability vector from ds-harness-remote 1935058f,
// packages/protocol/fixtures/crypto/v1/noise-ik.json (MIT, see remote/LICENSE).
test('Noise IK handshake and both transport directions match the Remote golden vector', () => {
  const [v] = JSON.parse(readFileSync(new URL('./fixtures/remote-noise-ik.json',import.meta.url))).vectors;
  const noise = new NoiseIkInitiator(decode(v.staticKeys.initiator.privateKey),
    decode(v.staticKeys.initiator.publicKey),decode(v.staticKeys.responder.publicKey),
    decode(v.prologue.bytes), n => decode(v.ephemeralPrivateKeys.initiator).slice(0,n));
  assert.equal(encode(noise.writeHandshake(decode(v.handshake.message1.payload))), v.handshake.message1.message);
  assert.equal(encode(noise.readHandshake(decode(v.handshake.message2.message))), v.handshake.message2.payload);
  assert.ok(noise.isComplete());
  for (const frame of v.transport) {
    if (frame.sender === 'initiator') assert.equal(encode(noise.encrypt(decode(frame.plaintext))), frame.ciphertext);
    else assert.equal(encode(noise.decrypt(decode(frame.ciphertext))), frame.plaintext);
  }
});

test('Reconnect discards old approvals, restores only list and follow and buffers early events', async () => {
  const panel = new RemotePanel();
  const calls = [];
  const client = {
    sessionList: async () => { calls.push('list'); return [{sessionId:'s'}]; },
    sessionHistory: async id => {
      calls.push('follow:' + id);
      const event = {type:'assistant/chunk',seq:2,data:{chunk:{type:'text-delta',text:'new'}}};
      panel.receive({payload:{type:'session/event',sessionId:'other',event}});
      panel.receive({payload:{type:'session/event',sessionId:id,event}});
      return {entries:[{event:{type:'turn/start',seq:1,data:{}}}]};
    },
  };
  panel.page = 'chat';
  panel.host = 'demo';
  panel.session = 's';
  panel.text = 'unsent';
  panel.pending = [{rpcId:'old'}];
  panel.account = {
    close() { this.client = undefined; },
    async connect(id) { calls.push('connect:' + id); this.client = client; return client; },
  };
  panel.lost();
  assert.equal(panel.page,'offline');
  assert.equal(panel.pending.length,0);
  assert.equal(panel.text,'');
  await panel.connect();
  assert.equal(panel.page,'chat');
  assert.deepEqual(calls,['connect:demo','list','follow:s']);
  assert.deepEqual(panel.lines.map(l=>l.text),['new']);
  panel.aboutToDisappear();
});
