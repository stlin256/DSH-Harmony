# Remote 接入
对照 DSH-Harmony 30ce914 的 Index、指南 65a833e9f516ced63b79fc99544f6e77 和 ds-harness-remote 1935058f 的 AppRuntime、HarnessClient。Gateway 使用独立的原生客户端和缓存。登录页另开 ArkUI Remote 视图，独占服务、账号、设备和 Host 上下文，不复用 Gateway 缓存或通知。
仅 HTTPS，禁止重定向。使用 AssetStore、授权设备公钥首次固定、WSS Relay + Noise IK、能力探测、$events 和 session/follow。断线废弃旧通道和交互 ID，仅恢复列表和当前快照。写入结果不确定时提示核对。只提供纯文本和单次审批，不暴露终端、文件、权限配置或问答。Mock 走独立内存数据。验证覆盖身份切换、迟到响应、重连和写入次数。

## 范围与验收
登录页选择「DSH Remote · 邮箱登录」，填写 HTTPS 服务、邮箱和密码。已登记设备再次进入时从安全存储加载凭据，按需刷新。只有账号登录与设备登记完成后才保存配置。Host 选择后使用列表或填写远端工作目录新建。会话支持读取更早消息、纯文本、取消和单次允许或拒绝。返回主机列表会关闭通道，退出会清除设备身份与本地登录状态。

参考实现来自 [ds-harness-remote 1935058f](https://github.com/liguobao/ds-harness-remote/tree/1935058f/apps/harmony)，许可见 remote/LICENSE。针对本应用裁剪 REST、会话 RPC 和存储迁移，限制可调用端点、关闭诊断日志、禁止非 TLS 中继及 HTTP 跳转。首次信任依赖登录服务下发的 Host 公钥，固定记录随本地身份退出清理。本期仅支持中继，不提供直连、文件、终端、附件、通知、后台保活和问答。

## 模拟器截图
API 26 首轮截图显示 Remote 顶栏与系统状态栏重叠。沿用 NativeLaunchSurface 的 nativeSafeTop 和 nativeSafeBottom，保留 16 vp 水平留白。对浅色、深色用相同 Mock 状态重拍，聊天展示合成的提问与答复，截图不包含真实账号或会话。
