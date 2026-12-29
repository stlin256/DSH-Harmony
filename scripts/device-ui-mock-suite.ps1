param(
  [string]$DevEcoHome = '',
  [string]$Device = '',
  [string]$OutputDir = '',
  [ValidateRange(5, 120)]
  [int]$StartupTimeoutSeconds = 30,
  [switch]$SkipBuild,
  [switch]$SkipInstall
)

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'resolve-deveco-home.ps1')
$DevEcoHome = Resolve-DevEcoHome -ExplicitHome $DevEcoHome
$hdc = Join-Path $DevEcoHome 'sdk\default\openharmony\toolchains\hdc.exe'
if (-not (Test-Path -LiteralPath $hdc)) {
  throw "HDC not found: $hdc"
}
if (-not $Device) {
  $ready = @(& $hdc list targets -v | Where-Object {
    $_ -match '\tUSB\t(?:Ready|Connected)\t' -and $_ -notmatch '\tOffline\t'
  })
  if ($ready.Count -eq 0) {
    throw 'No ready USB HarmonyOS device is available; the fixture suite remains pending.'
  }
  $Device = ($ready[0] -split "`t")[0]
}
if (-not $OutputDir) {
  $OutputDir = Join-Path $repo 'artifacts\device-ui-mock'
}
New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null

$scenarios = @(
  [pscustomobject]@{ Screen = 'remote'; State = 'remote-login'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'remote'; State = 'remote-verify'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'remote'; State = 'remote-hosts'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'remote'; State = 'remote-sessions'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'remote'; State = 'remote-offline'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'remote'; State = 'remote-chat'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'launch'; State = 'iteration-notice'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'launch'; State = 'iteration-notice'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'launch'; State = 'iteration-notice'; Theme = 'dark'; ReduceMotion = $true },
  [pscustomobject]@{ Screen = 'conversation'; State = 'completed'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'completed'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'showcase-plan'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'process'; State = 'showcase-process'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'lineage'; State = 'showcase-lineage'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'showcase-approval'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'showcase-dark'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'process'; State = 'showcase-dark-process'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'subagent'; State = 'showcase-subagent'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'live-change'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'live-change'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'attachments'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'attachments'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'streaming'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'streaming'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'stream-long'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'stream-burst-quiet'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'stream-reconnect'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'connection-retrying'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'connection-retrying'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'subagent'; State = 'subagent-unavailable'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'secret-masked'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'secret-masked'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'stream-repaired'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'stream-repaired'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'empty'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'empty'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'long-history'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'long-history'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'dock-send-idle'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'dock-send-idle'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'dock-queue-authoritative'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'dock-queue-authoritative'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'dock-queue-many'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'dock-queue-many'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'dock-send-error'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'dock-material-quiet'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'dock-material-quiet'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'dock-material-elevated'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'dock-material-elevated'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'dock-material-elevated'; Theme = 'light'; ReduceTransparency = $true },
  [pscustomobject]@{ Screen = 'conversation'; State = 'dock-material-elevated'; Theme = 'dark'; ReduceTransparency = $true },
  [pscustomobject]@{ Screen = 'conversation'; State = 'dock-material-elevated'; Theme = 'dark'; ImmersiveMaterial = $true },
  [pscustomobject]@{ Screen = 'conversation'; State = 'dock-material-elevated'; Theme = 'light'; ImmersiveMaterial = $true },
  [pscustomobject]@{ Screen = 'conversation'; State = 'dock-material-quiet'; Theme = 'dark'; ImmersiveMaterial = $true },
  [pscustomobject]@{ Screen = 'conversation'; State = 'interaction-approval'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'interaction-approval'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'question-approval-timeout'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'question-approval-timeout'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'question-approval-held'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'question-approval-held'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'sidebar'; State = 'session-search'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'sidebar'; State = 'session-search'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'sidebar'; State = 'session-search-error'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'sidebar'; State = 'session-search-error'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'sidebar'; State = 'session-search-empty'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'sidebar'; State = 'session-search-empty'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'sidebar'; State = 'session-search-unavailable'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'sidebar'; State = 'session-search-unavailable'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'sidebar'; State = 'session-search-indexing'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'sidebar'; State = 'session-search-indexing'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'browser'; State = 'file-search'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'browser'; State = 'file-search'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'browser'; State = 'file-search-empty'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'browser'; State = 'file-search-empty'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'browser'; State = 'file-search-partial'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'browser'; State = 'file-search-partial'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'browser'; State = 'file-search-error'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'browser'; State = 'file-search-error'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'job-list'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'job-list'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'job-detail'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'job-detail'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'job-empty'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'job-empty'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'job-error'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'job-error'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'queue-resume'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'queue-resume'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'queue-steering'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'queue-steering'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'queue-retry'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'queue-retry'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'plugins'; State = 'plugins-update-refused'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'plugins'; State = 'plugins-update-refused'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'plugins'; State = 'plugins-update-restored'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'plugins'; State = 'plugins-update-restored'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'plugins'; State = 'plugins-update-restore-failed'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'plugins'; State = 'plugins-update-restore-failed'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'interaction-question'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'interaction-question'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'permission-current-read-only'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'permission-current-workspace'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'permission-current-full'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'permission-current-custom'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'permission-menu'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'permission-menu-error'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'permission-full-confirm'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'permission-full-confirm'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'permission-full-cancel'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'model-menu'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'model-menu'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'approval-workspace-once'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'approval-full-once'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'approval-long-reason'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'approval-submitting'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'approval-ended'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'approval-disconnected'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'plan-subagent'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'plan-subagent'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'plan-subagent-long-count'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'plan-subagent-long-count'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'plan-dock-overlay'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'plan-dock-overlay'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'conversation'; State = 'plan-off-error'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'lineage'; State = 'plan-subagent'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'lineage'; State = 'plan-subagent'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'subagent'; State = 'subagent-continuable'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'subagent'; State = 'subagent-continuable'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'subagent'; State = 'subagent-one-shot'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'subagent'; State = 'subagent-one-shot'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'subagent'; State = 'subagent-unknown'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'subagent'; State = 'subagent-unknown'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'subagent'; State = 'subagent-parent-offline'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'subagent'; State = 'subagent-parent-offline'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'process'; State = 'completed'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'process'; State = 'completed'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'sidebar'; State = 'completed'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'sidebar'; State = 'completed'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'sidebar'; State = 'sidebar-attention'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'sidebar'; State = 'sidebar-attention'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'browser'; State = 'completed'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'browser'; State = 'completed'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'preview'; State = 'document-preview'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'preview'; State = 'document-preview'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'preview'; State = 'text-config-preview'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'preview'; State = 'delimited-preview'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'preview'; State = 'tsv-preview'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'preview'; State = 'delimited-error-preview'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'preview'; State = 'binary-preview'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'preview'; State = 'html-preview'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'preview'; State = 'html-preview'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'settings'; State = 'completed'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'settings'; State = 'completed'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'settings'; State = 'permission-default-setting'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'settings'; State = 'permission-default-setting'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'plugins'; State = 'plugins-list'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'plugins'; State = 'plugins-list'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'plugins'; State = 'plugins-empty'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'plugins'; State = 'plugins-error'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'plugins'; State = 'plugins-detail'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'plugins'; State = 'plugins-detail'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'plugins'; State = 'plugins-restart'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'plugins'; State = 'plugins-install-failed'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'plugins'; State = 'plugins-install-approval'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'plugins'; State = 'plugins-install-approval'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'automation'; State = 'automation-list'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'automation'; State = 'automation-list'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'automation'; State = 'automation-empty'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'automation'; State = 'automation-detail'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'automation'; State = 'automation-detail'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'automation'; State = 'automation-editor'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'automation'; State = 'automation-history'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'automation'; State = 'automation-conflict'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'more'; State = 'more-actions'; Theme = 'light' },
  [pscustomobject]@{ Screen = 'more'; State = 'more-actions'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-task-plan'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-reasoning'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-read'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-search'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-terminal'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-diff'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-nested'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-malformed'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-empty'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-oversized'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-web'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-goal'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-job'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-web-fetch'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-job-lifecycle'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-read-image'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-command'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-subagent'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-present'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-image'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-question'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-plugin'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-plan'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-process-order'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-reasoning'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-legacy-tool'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-diff'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-background-notice'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'disclosure'; State = 'disclosure-queue'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'sidebar'; State = 'disclosure-sidebar-more'; Theme = 'dark' },
  [pscustomobject]@{ Screen = 'sidebar'; State = 'disclosure-sidebar-group'; Theme = 'dark' }
)

$mockScript = Join-Path $PSScriptRoot 'device-ui-mock.ps1'
$queryScript = Join-Path $PSScriptRoot 'device-ui-layout-query.py'
$results = [System.Collections.Generic.List[object]]::new()
$firstRun = $true
$failedCount = 0

function Text-Hex {
  param([string]$Text)
  return (([System.BitConverter]::ToString(
    [Text.Encoding]::UTF8.GetBytes($Text)
  )) -replace '-', '').ToLowerInvariant()
}

function Get-ExpectedMarker {
  param([string]$Screen, [string]$State)
  switch ("$Screen/$State") {
    'remote/remote-login' { return '登录并登记设备' }
    'remote/remote-verify' { return '验证' }
    'remote/remote-hosts' { return '刷新主机' }
    'remote/remote-sessions' { return '新建会话' }
    'remote/remote-offline' { return '重新连接' }
    'remote/remote-chat' { return '仅允许一次' }
    'launch/iteration-notice' { return '项目正在快速迭代' }
    'conversation/completed' { return '发布检查完成' }
    'conversation/showcase-plan' { return '状态设置已收敛' }
    'conversation/showcase-approval' { return '等待审批' }
    'conversation/showcase-dark' { return '整理通知中心未读分组' }
    'conversation/live-change' { return '底部 Dock 运行态' }
    'conversation/attachments' { return '附件与实时变更 Dock' }
    'conversation/streaming' { return '流式输出与标题更新' }
    'conversation/stream-long' { return '长流持续输出' }
    'conversation/stream-burst-quiet' { return '分段流式输出' }
    'conversation/stream-reconnect' { return '连接恢复验收' }
    'conversation/connection-retrying' { return '连接中断，正在尝试重连' }
    'subagent/subagent-unavailable' { return '子智能体记录暂时无法读取' }
    'conversation/secret-masked' { return '凭据已遮蔽' }
    'conversation/stream-repaired' { return '流式 Markdown' }
    'conversation/empty' { return '空运行态' }
    'conversation/long-history' { return '长会话与连续预取' }
    'conversation/dock-send-idle' { return 'Dock 空闲与发送' }
    'conversation/dock-queue-authoritative' { return '权威排队消息' }
    'conversation/dock-queue-many' { return '多行排队消息' }
    'conversation/dock-send-error' { return '发送失败与重试' }
    'conversation/dock-material-quiet' { return 'Dock 空闲与发送' }
    'conversation/dock-material-elevated' { return '渐变材质与实时变更' }
    'conversation/interaction-approval' { return '等待审批' }
    'conversation/question-approval-timeout' { return '限时审批' }
    'conversation/question-approval-held' { return '已保留审批' }
    'sidebar/session-search' { return '匹配会话' }
    'sidebar/session-search-error' { return '正文搜索失败' }
    'sidebar/session-search-empty' { return '未找到匹配会话' }
    'sidebar/session-search-unavailable' { return '正文索引不可用' }
    'sidebar/session-search-indexing' { return '索引构建中' }
    'browser/file-search' { return 'docs/BUILDING.md' }
    'browser/file-search-empty' { return '未找到匹配项' }
    'browser/file-search-partial' { return '部分路径未扫描' }
    'browser/file-search-error' { return '文件搜索失败' }
    'conversation/job-list' { return '发布前检查' }
    'conversation/job-detail' { return '输出总量' }
    'conversation/job-empty' { return '当前会话没有后台任务' }
    'conversation/job-error' { return '暂时无法加载后台任务' }
    'conversation/queue-resume' { return '恢复排队' }
    'conversation/queue-steering' { return '实时干预' }
    'conversation/queue-retry' { return '确认发送结果' }
    'plugins/plugins-update-refused' { return '更新检查未通过' }
    'plugins/plugins-update-restored' { return '更新失败，已恢复旧版本' }
    'plugins/plugins-update-restore-failed' { return '更新失败，旧版本未恢复' }
    'conversation/interaction-question' { return '问题卡样式检查' }
    'conversation/permission-current-read-only' { return '当前权限 · 仅可查看' }
    'conversation/permission-current-workspace' { return '当前权限 · 工作区内修改' }
    'conversation/permission-current-full' { return '当前权限 · 完全权限' }
    'conversation/permission-current-custom' { return '当前权限 · 自定义' }
    'conversation/permission-menu' { return '切换当前会话权限' }
    'conversation/permission-menu-error' { return '权限目录不可用' }
    'conversation/model-menu' { return '模型与推理' }
    'conversation/permission-full-confirm' { return '确认启用完全权限？' }
    'conversation/permission-full-cancel' { return '确认启用完全权限？' }
    'conversation/approval-workspace-once' { return '工作区单次审批' }
    'conversation/approval-full-once' { return '完全权限' }
    'conversation/approval-long-reason' { return '需要写入一次已确认的界面修复' }
    'conversation/approval-submitting' { return '等待审批' }
    'conversation/approval-ended' { return '审批已结束' }
    'conversation/approval-disconnected' { return '审批连接中断' }
    'conversation/plan-subagent' { return '计划与子智能体' }
    'conversation/plan-subagent-long-count' { return '计划与子智能体标题很长' }
    'conversation/plan-dock-overlay' { return '悬浮任务计划' }
    'conversation/plan-off-error' { return '计划退出失败' }
    'lineage/plan-subagent' { return '可继续检查' }
    'lineage/showcase-lineage' { return '筛选状态检查' }
    'subagent/subagent-continuable' { return '可继续子会话' }
    'subagent/subagent-one-shot' { return '一次性子会话' }
    'subagent/subagent-unknown' { return '未知模式子会话' }
    'subagent/subagent-parent-offline' { return '父会话不可用' }
    'subagent/showcase-subagent' { return '可继续检查' }
    'process/completed' { return '更新了计划' }
    'process/showcase-process' { return '闪白已定位' }
    'process/showcase-dark-process' { return '重复请求已消失' }
    'sidebar/completed' { return '置顶' }
    'sidebar/sidebar-attention' { return '当前任务' }
    'browser/completed' { return '工作区根目录' }
    'preview/document-preview' { return 'diagram.svg' }
    'preview/text-config-preview' { return 'app.conf' }
    'preview/delimited-preview' { return 'users.csv' }
    'preview/tsv-preview' { return 'report.tsv' }
    'preview/delimited-error-preview' { return 'malformed.csv' }
    'preview/binary-preview' { return 'archive.zip' }
    'preview/html-preview' { return '第 1–16 行 · 764 B' }
    'settings/completed' { return '外观与动效' }
    'settings/permission-default-setting' { return '新会话默认权限' }
    'plugins/plugins-list' { return 'Workspace Tools' }
    'plugins/plugins-empty' { return '还没有可显示的插件' }
    'plugins/plugins-error' { return '插件服务暂不可用' }
    'plugins/plugins-detail' { return '包名' }
    'plugins/plugins-restart' { return '重启后生效 · 重启 DSH 后生效' }
    'plugins/plugins-install-failed' { return '无法读取插件包' }
    'plugins/plugins-install-approval' { return '@dsh/markdown-check' }
    'automation/automation-list' { return '每日检查构建状态' }
    'automation/automation-empty' { return '还没有自动化任务' }
    'automation/automation-detail' { return '任务指令' }
    'automation/automation-editor' { return '编辑任务' }
    'automation/automation-history' { return '投递记录' }
    'automation/automation-conflict' { return '任务已在其他设备更新' }
    'more/more-actions' { return '文件浏览' }
    'disclosure/disclosure-task-plan' { return 'disclosure-task-plan' }
    'disclosure/disclosure-process-reasoning' { return 'disclosure-process-reasoning' }
    'disclosure/disclosure-process-read' { return 'disclosure-process-read' }
    'disclosure/disclosure-process-search' { return 'disclosure-process-search' }
    'disclosure/disclosure-process-terminal' { return 'disclosure-process-terminal' }
    'disclosure/disclosure-process-diff' { return 'disclosure-process-diff' }
    'disclosure/disclosure-process-nested' { return 'disclosure-process-nested' }
    'disclosure/disclosure-process-malformed' { return 'disclosure-process-malformed' }
    'disclosure/disclosure-process-empty' { return 'disclosure-process-empty' }
    'disclosure/disclosure-process-oversized' { return 'disclosure-process-oversized' }
    'disclosure/disclosure-process-web' { return 'disclosure-process-web' }
    'disclosure/disclosure-process-goal' { return 'disclosure-process-goal' }
    'disclosure/disclosure-process-job' { return 'disclosure-process-job' }
    'disclosure/disclosure-process-web-fetch' { return 'disclosure-process-web-fetch' }
    'disclosure/disclosure-process-job-lifecycle' { return 'disclosure-process-job-lifecycle' }
    'disclosure/disclosure-process-read-image' { return 'disclosure-process-read-image' }
    'disclosure/disclosure-process-command' { return 'disclosure-process-command' }
    'disclosure/disclosure-process-subagent' { return 'disclosure-process-subagent' }
    'disclosure/disclosure-process-present' { return 'disclosure-process-present' }
    'disclosure/disclosure-process-image' { return 'disclosure-process-image' }
    'disclosure/disclosure-process-question' { return 'disclosure-process-question' }
    'disclosure/disclosure-process-plugin' { return 'disclosure-process-plugin' }
    'disclosure/disclosure-process-plan' { return 'disclosure-process-plan' }
    'disclosure/disclosure-process-order' { return 'disclosure-process-order' }
    'disclosure/disclosure-reasoning' { return 'disclosure-reasoning' }
    'disclosure/disclosure-legacy-tool' { return 'disclosure-legacy-tool' }
    'disclosure/disclosure-diff' { return 'disclosure-diff' }
    'disclosure/disclosure-background-notice' { return 'disclosure-background-notice' }
    'disclosure/disclosure-queue' { return 'disclosure-queue' }
    'sidebar/disclosure-sidebar-more' { return '更多' }
    'sidebar/disclosure-sidebar-group' { return 'DSH Harmony 移动端' }
    default { throw "No expected marker registered for state '$State' screen '$Screen'; add one so the capture content stays asserted." }
  }
}

function Assert-LayoutMarker {
  param(
    [string]$LayoutPath,
    [string]$Marker,
    [bool]$MustExist = $true
  )
  if (-not $Marker -or -not (Test-Path -LiteralPath $LayoutPath)) { return }
  # The query writes its "not found" diagnostic to stderr; with
  # $ErrorActionPreference = 'Stop' a merged 2>&1 stream would turn that
  # expected diagnostic into a terminating error, so the exit code is the
  # only signal this assertion may read.
  $result = Invoke-LayoutQuery -QueryArguments @(
    $LayoutPath, '--find-text-hex', (Text-Hex $Marker), '--target', 'text'
  )
  $found = $result.ExitCode -eq 0
  if ($found -ne $MustExist) {
    $mode = if ($MustExist) { 'missing' } else { 'unexpected' }
    throw "Fixture marker $mode '$Marker': $($result.Output -join [Environment]::NewLine)"
  }
}

# The layout query writes diagnostics to stderr. Collecting them under
# $ErrorActionPreference = 'Stop' would raise a terminating error instead of
# letting the caller read the exit code, so every assertion goes through this
# helper.
function Invoke-LayoutQuery {
  param(
    [string[]]$QueryArguments
  )
  $previousErrorAction = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  try {
    $output = & python $queryScript @QueryArguments 2>&1
    return @{ Output = $output; ExitCode = $LASTEXITCODE }
  } finally {
    $ErrorActionPreference = $previousErrorAction
  }
}

function Assert-LayoutBottomSafe {
  param(
    [string]$LayoutPath
  )
  $result = Invoke-LayoutQuery -QueryArguments @(
    $LayoutPath, '--assert-bottom-safe', '--bottom-safe-px', '60'
  )
  if ($result.ExitCode -ne 0) {
    throw "Bottom safe-area assertion failed: $($result.Output -join [Environment]::NewLine)"
  }
}

function Assert-LayoutNodeId {
  param(
    [string]$LayoutPath,
    [string]$Id
  )
  $result = Invoke-LayoutQuery -QueryArguments @(
    $LayoutPath, '--find-id', $Id, '--target', 'text', '--expect-count', '1'
  )
  if ($result.ExitCode -ne 0) {
    throw "Required layout id '$Id' is missing: $($result.Output -join [Environment]::NewLine)"
  }
}

foreach ($scenario in $scenarios) {
  $startedAt = Get-Date
  $arguments = @{
    DevEcoHome = $DevEcoHome
    Screen = $scenario.Screen
    State = $scenario.State
    Theme = $scenario.Theme
    OutputDir = $OutputDir
    StartupTimeoutSeconds = $StartupTimeoutSeconds
    # Each fixture scene must start from clean app data: the metadata cache
    # otherwise restores the previous scene's drawer/page state and the next
    # scene captures the wrong surface.
    ResetData = $true
  }
  if ($Device) {
    $arguments.Device = $Device
  }
  if ($scenario.PSObject.Properties.Name -contains 'ReduceTransparency' -and
      $scenario.ReduceTransparency) {
    $arguments.ReduceTransparency = $true
  }
  if ($scenario.PSObject.Properties.Name -contains 'ReduceMotion' -and
      $scenario.ReduceMotion) {
    $arguments.ReduceMotion = $true
  }
  if ($scenario.PSObject.Properties.Name -contains 'ImmersiveMaterial' -and
      $scenario.ImmersiveMaterial) {
    $arguments.ImmersiveMaterial = $true
  }

  # Build and install once. Reinstalling between graphical scenarios only
  # introduces unrelated process-termination noise.
  if ($SkipBuild -or -not $firstRun) {
    $arguments.SkipBuild = $true
  }
  if ($SkipInstall -or -not $firstRun) {
    $arguments.SkipInstall = $true
  }

  $message = ''
  try {
    & $mockScript @arguments | Out-Host
    $captureDir = Join-Path $OutputDir "$($scenario.State)-$($scenario.Theme)-$($scenario.Screen)"
    if ($scenario.PSObject.Properties.Name -contains 'ReduceTransparency' -and
        $scenario.ReduceTransparency) {
      $captureDir += '-reduced-transparency'
    }
    if ($scenario.PSObject.Properties.Name -contains 'ImmersiveMaterial' -and
        $scenario.ImmersiveMaterial) {
      $captureDir += '-material'
    }
    if ($scenario.PSObject.Properties.Name -contains 'ReduceMotion' -and
        $scenario.ReduceMotion) {
      $captureDir += '-reduced-motion'
    }
    Assert-LayoutMarker `
      -LayoutPath (Join-Path $captureDir 'layout.json') `
      -Marker (Get-ExpectedMarker -Screen $scenario.Screen -State $scenario.State)
    Assert-LayoutBottomSafe -LayoutPath (Join-Path $captureDir 'layout.json')
    if ($scenario.Screen -eq 'sidebar' -and $scenario.State -eq 'completed') {
      Assert-LayoutNodeId -LayoutPath (Join-Path $captureDir 'layout.json') `
        -Id 'sidebar-all-workspaces'
      Assert-LayoutNodeId -LayoutPath (Join-Path $captureDir 'layout.json') `
        -Id 'sidebar-workspace-workspace-mobile'
      # The drawer is lazy: the second workspace header only exists after the
      # driver's drawer scroll, so it is asserted on the scrolled dump.
      Assert-LayoutNodeId -LayoutPath (Join-Path $captureDir 'layout-scrolled.json') `
        -Id 'sidebar-workspace-workspace-gateway'
    }
    if ($scenario.Screen -eq 'sidebar' -and $scenario.State -eq 'sidebar-attention') {
      Assert-LayoutNodeId -LayoutPath (Join-Path $captureDir 'layout.json') `
        -Id 'sidebar-attention'
      Assert-LayoutNodeId -LayoutPath (Join-Path $captureDir 'layout.json') `
        -Id 'sidebar-session-showcase-streaming'
      Assert-LayoutNodeId -LayoutPath (Join-Path $captureDir 'layout.json') `
        -Id 'sidebar-session-showcase-files'
    }
    if ($scenario.Screen -in @('plugins', 'automation')) {
      Assert-LayoutMarker `
        -LayoutPath (Join-Path $captureDir 'layout.json') `
        -Marker 'Invalid URL format or missing URL' `
        -MustExist $false
    }
    $result = 'Passed'
  } catch {
    $result = 'Failed'
    $message = $_.Exception.Message
    $failedCount++
  }

  $results.Add([pscustomobject]@{
    screen = $scenario.Screen
    state = $scenario.State
    theme = $scenario.Theme
    result = $result
    durationSeconds = [math]::Round(((Get-Date) - $startedAt).TotalSeconds, 1)
    message = $message
  })
  $firstRun = $false
}

$summary = [ordered]@{
  generatedAt = (Get-Date).ToUniversalTime().ToString('o')
  device = $Device
  bundleName = 'io.github.stlin256.dshharmony'
  product = 'mock'
  hap = [ordered]@{
    path = 'harmony/entry/build/mock/outputs/mock/entry-mock-signed.hap'
    sha256 = (Get-FileHash -Algorithm SHA256 -LiteralPath (
      Join-Path $repo 'harmony\entry\build\mock\outputs\mock\entry-mock-signed.hap'
    )).Hash.ToLowerInvariant()
  }
  scenarios = $results
}
$summaryPath = Join-Path $OutputDir 'suite-summary.json'
$summary |
  ConvertTo-Json -Depth 5 |
  Set-Content -LiteralPath $summaryPath -Encoding utf8

$contactSheet = Join-Path $OutputDir 'dock-material-contact-sheet.png'
& python (Join-Path $PSScriptRoot 'compose-dock-contact-sheet.py') `
  --root $OutputDir `
  --out $contactSheet
if ($LASTEXITCODE -ne 0) {
  throw "Dock material contact sheet failed: $LASTEXITCODE"
}

$materialAssert = Join-Path $PSScriptRoot 'device-ui-material-assert.py'
foreach ($theme in @('light', 'dark')) {
  $captureDir = Join-Path $OutputDir "dock-material-elevated-$theme-conversation"
  & python $materialAssert `
    (Join-Path $captureDir 'layout.json') `
    (Join-Path $captureDir 'screen.jpeg') `
    --theme $theme `
    --json-out (Join-Path $OutputDir "dock-material-$theme-assert.json")
  if ($LASTEXITCODE -ne 0) {
    throw "Dock material pixel assertion failed for $theme."
  }
}

$results | Format-Table -AutoSize | Out-Host
if ($failedCount -gt 0) {
  throw "$failedCount fixture scenarios failed. See $summaryPath"
}
Write-Output "All $($results.Count) fixture scenarios passed. Evidence: $summaryPath"
