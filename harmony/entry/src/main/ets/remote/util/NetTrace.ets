// Do not retain network diagnostics or Host error details across accounts.
export class NetTrace {
  static record(label: string, totalMs: number, detail: string = '', alwaysLog: boolean = false): void {}
}
