import { asRecord, jsonArr, jsonStr } from './protocol/Types';

export class RemoteLine {
  key: string = '';
  text: string = '';
  user: boolean = false;
  partial: boolean = false;
}

export class RemoteThread {
  lines: RemoteLine[] = [];
  running: boolean = false;
  private seen: Set<number> = new Set<number>();

  apply(type: string, data: Record<string, Object>, seq: number): void {
    if (seq > 0 && this.seen.has(seq)) return;
    if (seq > 0) this.seen.add(seq);
    if (type === 'turn/start') this.running = true;
    if (type === 'turn/end') this.running = false;
    const delta = type === 'assistant/chunk';
    if (!delta && type !== 'user/message' && type !== 'assistant/message') return;
    const line = new RemoteLine();
    line.user = type === 'user/message';
    line.partial = delta;
    line.key = JSON.stringify([data['turn'], data['step']]);
    const index = this.lines.findIndex((row: RemoteLine) => row.partial && row.key === line.key);
    if (delta) {
      const chunk = asRecord(data['chunk']);
      if (!chunk || chunk['type'] !== 'text-delta') return;
      line.text = (index < 0 ? '' : this.lines[index].text) + jsonStr(chunk, 'text', '');
      this.running = true;
    } else {
      const message = asRecord(data['message']) || data;
      const parts: string[] = [];
      for (const value of jsonArr(message, 'content')) {
        const block = asRecord(value);
        if (block && block['type'] === 'text') parts.push(jsonStr(block, 'text', ''));
      }
      line.text = parts.join('\n');
    }
    if (!line.text) return;
    if (!line.user && index >= 0) this.lines[index] = line;
    else this.lines.push(line);
  }
}
