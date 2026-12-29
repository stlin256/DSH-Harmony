param(
  [string]$DevEcoHome = '',
  [string]$Device = '',
  [string]$HapPath = '',
  [ValidateSet('remote', 'launch', 'conversation', 'process', 'disclosure', 'sidebar', 'browser', 'preview', 'settings',
    'lineage', 'subagent', 'plugins', 'automation', 'more')]
  [string]$Screen = 'conversation',
  [ValidateSet(
    'remote-login', 'remote-verify', 'remote-hosts', 'remote-sessions', 'remote-offline', 'remote-chat',
    'iteration-notice',
    'completed',
    'showcase-plan',
    'showcase-process',
    'showcase-lineage',
    'showcase-dark',
    'showcase-dark-process',
    'showcase-subagent',
    'showcase-approval',
    'live-change',
    'attachments',
    'streaming',
    'stream-long',
    'stream-burst-quiet',
    'stream-reconnect',
    'connection-retrying',
    'stream-tail',
  'stream-tail-end',
    'subagent-unavailable',
    'secret-masked',
    'stream-repaired',
    'document-preview',
    'text-config-preview',
    'delimited-preview',
    'tsv-preview',
    'delimited-error-preview',
    'binary-preview',
    'html-preview',
    'empty',
    'long-history',
    'dock-send-idle',
    'dock-queue-pending',
    'dock-queue-authoritative',
    'dock-queue-many',
    'dock-send-error',
    'dock-material-quiet',
    'dock-material-elevated',
    'interaction-approval',
    'interaction-question',
    'question-approval-timeout',
    'question-approval-held',
    'sidebar-attention',
    'session-search',
    'session-search-error',
    'session-search-empty',
    'session-search-unavailable',
    'session-search-indexing',
    'file-search',
    'file-search-empty',
    'file-search-partial',
    'file-search-error',
    'job-list',
    'job-detail',
    'job-empty',
    'job-error',
    'queue-resume',
    'queue-steering',
    'queue-retry',
    'plugins-update-refused',
    'plugins-update-restored',
    'plugins-update-restore-failed',
    'permission-current-read-only',
    'permission-current-workspace',
    'permission-current-full',
    'permission-current-custom',
    'permission-menu',
    'permission-menu-error',
    'model-menu',
    'permission-full-confirm',
    'permission-full-cancel',
    'approval-workspace-once',
    'approval-full-once',
    'approval-long-reason',
    'approval-submitting',
    'approval-ended',
    'approval-disconnected',
    'permission-default-setting',
    'plan-subagent',
    'plan-subagent-long-count',
    'plan-dock-overlay',
    'plan-off-error',
    'subagent-continuable',
    'subagent-one-shot',
    'subagent-unknown',
    'subagent-parent-offline',
    'plugins-list',
    'plugins-empty',
    'plugins-error',
    'plugins-detail',
    'plugins-restart',
    'plugins-install-failed',
    'plugins-install-approval',
    'automation-list',
    'automation-empty',
    'automation-detail',
    'automation-editor',
    'automation-history',
    'automation-conflict',
    'more-actions',
    'disclosure-task-plan',
    'disclosure-process-reasoning',
    'disclosure-process-read',
    'disclosure-process-search',
    'disclosure-process-terminal',
    'disclosure-process-diff',
    'disclosure-process-nested',
    'disclosure-process-malformed',
    'disclosure-process-empty',
    'disclosure-process-oversized',
    'disclosure-process-web',
    'disclosure-process-goal',
    'disclosure-process-job',
    'disclosure-process-web-fetch',
    'disclosure-process-job-lifecycle',
    'disclosure-process-read-image',
    'disclosure-process-command',
    'disclosure-process-subagent',
    'disclosure-process-present',
    'disclosure-process-image',
    'disclosure-process-question',
    'disclosure-process-plugin',
    'disclosure-process-plan',
    'disclosure-process-order',
    'disclosure-reasoning',
    'disclosure-legacy-tool',
    'disclosure-diff',
    'disclosure-background-notice',
    'disclosure-queue',
    'disclosure-sidebar-more',
    'disclosure-sidebar-group'
  )]
  [string]$State = 'live-change',
  [ValidateSet('light', 'dark', 'system')]
  [string]$Theme = 'dark',
  [string]$OutputDir = '',
  [ValidateRange(5, 120)]
  [int]$StartupTimeoutSeconds = 30,
  [switch]$SkipBuild,
  [switch]$SkipInstall,
  [switch]$ResetData,
  [switch]$ReduceMotion,
  [switch]$ReduceTransparency,
  [switch]$ImmersiveMaterial
)

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'resolve-deveco-home.ps1')
. (Join-Path $PSScriptRoot 'showcase-scroll-to-tail.ps1')
$layoutQuery = Join-Path $PSScriptRoot 'device-ui-layout-query.py'
$DevEcoHome = Resolve-DevEcoHome -ExplicitHome $DevEcoHome
$hdc = Join-Path $DevEcoHome 'sdk\default\openharmony\toolchains\hdc.exe'
if (-not (Test-Path -LiteralPath $hdc)) {
  throw "HDC not found: $hdc"
}
if (-not $HapPath) {
  $HapPath = Join-Path $repo 'harmony\entry\build\mock\outputs\mock\entry-mock-signed.hap'
}
if (-not $OutputDir) {
  $OutputDir = Join-Path $repo 'artifacts\device-ui-mock'
}

function Get-ReadyDevice {
  $lines = & $hdc list targets -v
  $ready = @($lines | Where-Object {
    $_ -match '\tUSB\t(?:Ready|Connected)\t' -and $_ -notmatch '\tOffline\t'
  })
  if ($ready.Count -eq 0) {
    throw 'No unlocked USB HarmonyOS device is ready.'
  }
  return ($ready[0] -split "`t")[0]
}

function Test-AppForeground {
  param(
    [string]$BundleName
  )

  $abilityDump = (& $hdc -t $Device shell 'aa dump -a' 2>&1 | Out-String)
  $bundlePattern = [regex]::Escape($BundleName)
  $mission = [regex]::Match(
    $abilityDump,
    "(?s)Mission ID[^\r\n]*$bundlePattern`:entry`:EntryAbility.*?(?=\r?\n\s*Mission ID #|\r?\n\s*ExtensionRecords:)"
  )
  return $mission.Success -and
    $mission.Value -match 'state #FOREGROUND' -and
    $mission.Value -match 'app state #FOREGROUND'
}

function Stop-FixtureApp {
  param(
    [string]$BundleName
  )

  & $hdc -t $Device shell "aa force-stop $BundleName" | Out-Null
  $deadline = (Get-Date).AddSeconds(5)
  while ((Get-Date) -lt $deadline) {
    $remaining = ((& $hdc -t $Device shell "pidof $BundleName" 2>&1) -join ' ').Trim()
    if (-not $remaining) {
      # give the AbilityManager task a moment to release the previous Want
      Start-Sleep -Milliseconds 800
      return
    }
    Start-Sleep -Milliseconds 100
  }
  throw "Application process did not stop before fixture launch: $BundleName"
}

function Test-UiLayoutReady {
  param(
    [string]$BundleName,
    [string]$RemotePath,
    [string]$LocalPath
  )

  Remove-Item -LiteralPath $LocalPath -Force -ErrorAction SilentlyContinue
  & $hdc -t $Device shell "rm -f $RemotePath" | Out-Null
  & $hdc -t $Device shell "uitest dumpLayout -p $RemotePath -i -b $BundleName" | Out-Null
  if ($LASTEXITCODE -ne 0) {
    $script:lastLayoutFailure = "dump-exit-$LASTEXITCODE"
    return $false
  }
  # The command can return just before the remote JSON file is fully flushed.
  Start-Sleep -Milliseconds 200
  & $hdc -t $Device file recv $RemotePath $LocalPath | Out-Null
  if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $LocalPath)) {
    $script:lastLayoutFailure = "recv-exit-$LASTEXITCODE"
    return $false
  }

  try {
    $parsed = Get-Content -Raw -Encoding UTF8 -LiteralPath $LocalPath | ConvertFrom-Json
    $root = @($parsed)[0]
    $ready = $root.attributes.pagePath -eq 'pages/Index' -and
      @($root.children).Count -gt 0 -and
      $root.attributes.bundleName -eq $BundleName
    if (-not $ready) {
      $script:lastLayoutFailure = "shape-page-$($root.attributes.pagePath)-bundle-$($root.attributes.bundleName)-children-$(@($root.children).Count)"
    } else {
      $script:lastLayoutFailure = ''
    }
    return $ready
  } catch {
    $message = ($_.Exception.Message -split "`r?`n")[0]
    $script:lastLayoutFailure = "parse-$message"
    return $false
  }
}

function Get-FixtureReadyCriteria {
  param(
    [string]$Screen,
    [string]$State
  )

  switch ($Screen) {
    'plugins' {
      if ($State -eq 'plugins-install-approval') {
        return @([pscustomobject]@{ kind = 'id'; value = 'plugin-install-confirm' })
      }
    }
    'sidebar' {
      switch ($State) {
        'session-search' {
          return @([pscustomobject]@{ kind = 'id'; value = 'session-search-more' })
        }
        'session-search-empty' {
          return @([pscustomobject]@{ kind = 'text'; value = '未找到匹配会话' })
        }
        'session-search-unavailable' {
          return @([pscustomobject]@{ kind = 'text'; value = '正文索引不可用' })
        }
        'session-search-indexing' {
          return @([pscustomobject]@{ kind = 'text'; value = '索引构建中' })
        }
        'session-search-error' {
          return @([pscustomobject]@{ kind = 'text'; value = '正文搜索失败' })
        }
      }
    }
    'browser' {
      switch ($State) {
        'file-search' {
          return @([pscustomobject]@{ kind = 'id'; value = 'file-search-match-docs/BUILDING.md' })
        }
        'file-search-empty' {
          return @([pscustomobject]@{ kind = 'text'; value = '未找到匹配项' })
        }
        'file-search-partial' {
          return @([pscustomobject]@{ kind = 'text'; value = '部分路径未扫描' })
        }
        'file-search-error' {
          return @(
            [pscustomobject]@{ kind = 'text'; value = '文件搜索失败' },
            [pscustomobject]@{ kind = 'id'; value = 'file-search-retry' }
          )
        }
      }
    }
    'conversation' {
      switch ($State) {
        'job-list' {
          return @([pscustomobject]@{ kind = 'id'; value = 'job-row-bash-check' })
        }
        'job-detail' {
          return @([pscustomobject]@{ kind = 'text'; value = '输出总量' })
        }
        'job-empty' {
          return @([pscustomobject]@{ kind = 'text'; value = '当前会话没有后台任务' })
        }
        'job-error' {
          return @(
            [pscustomobject]@{ kind = 'text'; value = '暂时无法加载后台任务' },
            [pscustomobject]@{ kind = 'id'; value = 'jobs-retry' }
          )
        }
        'model-menu' {
          return @([pscustomobject]@{ kind = 'text'; value = '模型与推理' })
        }
      }
    }
  }
  return @()
}

function Test-FixtureReadyState {
  param(
    [string]$LayoutPath,
    [object[]]$Criteria
  )

  foreach ($criterion in $Criteria) {
    $arguments = @(
      $layoutQuery,
      $LayoutPath,
      '--target',
      'text',
      '--expect-count',
      '1'
    )
    if ($criterion.kind -eq 'id') {
      $arguments += @('--find-id', $criterion.value)
    } else {
      $hex = [BitConverter]::ToString([Text.Encoding]::UTF8.GetBytes($criterion.value)).Replace('-', '')
      $arguments += @('--find-text-hex', $hex, '--exact-text')
    }
    $previousErrorAction = $ErrorActionPreference
    try {
      $ErrorActionPreference = 'Continue'
      $probeOutput = & python @arguments 2>&1
      $probeExit = $LASTEXITCODE
    } finally {
      $ErrorActionPreference = $previousErrorAction
    }
    if ($probeExit -ne 0) {
      $script:lastReadyFailure = (@($probeOutput) -join ' ').Trim()
      return $false
    }
  }
  $script:lastReadyFailure = ''
  return $true
}

function Wait-FixtureReady {
  param(
    [string]$BundleName,
    [string]$Screen,
    [string]$State,
    [string]$RemoteProbeLayout,
    [string]$ProbeLayout,
    [int]$TimeoutSeconds
  )

  $criteria = @(Get-FixtureReadyCriteria -Screen $Screen -State $State)
  $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
  $lastProcessId = ''
  $lastForeground = $false
  $lastLayoutReady = $false
  $lastFixtureReady = $false
  $readyProcessId = ''
  $readyEvidenceCount = 0
  $attemptCount = 0
  while ((Get-Date) -lt $deadline) {
    $attemptCount++
    $lastProcessId = ((& $hdc -t $Device shell "pidof $BundleName" 2>&1) -join ' ').Trim()
    if ($LASTEXITCODE -ne 0 -or -not $lastProcessId) {
      $readyEvidenceCount = 0
      Start-Sleep -Milliseconds 500
      continue
    }
    $lastForeground = Test-AppForeground -BundleName $BundleName
    if ($lastForeground) {
      $lastLayoutReady = Test-UiLayoutReady `
        -BundleName $BundleName `
        -RemotePath $RemoteProbeLayout `
        -LocalPath $ProbeLayout
      if ($lastLayoutReady) {
        $lastFixtureReady = Test-FixtureReadyState -LayoutPath $ProbeLayout -Criteria $criteria
        if ($lastFixtureReady -and $criteria.Count -gt 0) {
          return $lastProcessId
        }
        # Active fixture states may contain timers or progress indicators, so a
        # whole-tree hash is not a valid readiness signal. Require two valid
        # renders from one process, but tolerate transient dump failures between
        # evidence samples; they do not make an otherwise rendered page stale.
        if (-not $lastFixtureReady) {
          $readyEvidenceCount = 0
        } elseif ($readyProcessId -ne $lastProcessId) {
          $readyProcessId = $lastProcessId
          $readyEvidenceCount = 1
        } else {
          $readyEvidenceCount++
          if ($readyEvidenceCount -ge 2) {
            return $lastProcessId
          }
        }
      } else {
        $lastFixtureReady = $false
        Start-Sleep -Milliseconds 250
      }
    } else {
      $lastFixtureReady = $false
      $readyEvidenceCount = 0
    }
    Start-Sleep -Milliseconds 500
  }

  $diagnostic = [ordered]@{
    capturedAt = (Get-Date).ToUniversalTime().ToString('o')
    bundleName = $BundleName
    processId = $lastProcessId
    foreground = $lastForeground
    layoutReady = $lastLayoutReady
    fixtureReady = $lastFixtureReady
    readyCriteria = @($criteria | ForEach-Object { "$($_.kind):$($_.value)" })
    readyFailure = $script:lastReadyFailure
    layoutFailure = $script:lastLayoutFailure
    attempts = $attemptCount
    validEvidence = $readyEvidenceCount
    timeoutSeconds = $TimeoutSeconds
  }
  $diagnostic |
    ConvertTo-Json |
    Set-Content -LiteralPath (Join-Path $captureDir 'startup-timeout.json') -Encoding utf8
  throw "Fixture did not become foreground and render a non-empty UI tree within $TimeoutSeconds seconds."
}

if (-not $Device) {
  $Device = Get-ReadyDevice
}
if (-not $SkipBuild) {
  & (Join-Path $PSScriptRoot 'build-harmony.ps1') -DevEcoHome $DevEcoHome -Product mock -BuildMode release
  if ($LASTEXITCODE -ne 0) {
    throw "Mock Release build failed: $LASTEXITCODE"
  }
}
$hap = (Resolve-Path -LiteralPath $HapPath).Path
if (-not $SkipInstall) {
  & $hdc -t $Device install -r $hap
  if ($LASTEXITCODE -ne 0) {
    throw "HAP installation failed: $LASTEXITCODE"
  }
}

$bundle = 'io.github.stlin256.dshharmony'
& $hdc -t $Device shell 'power-shell wakeup' | Out-Null
Start-Sleep -Milliseconds 300
Stop-FixtureApp -BundleName $bundle
# Let the IME connection and mission transition for the previous capture
# settle before a new Want replaces its showcase parameters.
Start-Sleep -Milliseconds 3000
if ($ResetData) {
  & $hdc -t $Device shell "bm clean -n $bundle -d"
  if ($LASTEXITCODE -ne 0) {
    throw "Fixture data reset failed: $LASTEXITCODE"
  }
}
$variantSuffix = ''
if ($ReduceMotion) { $variantSuffix += '-reduced-motion' }
if ($ReduceTransparency) { $variantSuffix += '-reduced-transparency' }
if ($ImmersiveMaterial) { $variantSuffix += '-material' }
$captureName = "$State-$Theme-$Screen$variantSuffix"
$captureDir = Join-Path $OutputDir $captureName
New-Item -ItemType Directory -Force -Path $captureDir | Out-Null
Get-ChildItem -LiteralPath $captureDir -File | Remove-Item -Force

$launch = "aa start -a EntryAbility -b $bundle -m entry " +
  "--ps storeShowcase true --ps showcaseScreen $Screen " +
  "--ps showcaseState $State --ps showcaseTheme $Theme"
if ($ReduceMotion) { $launch += ' --ps showcaseReduceMotion true' }
if ($ReduceTransparency) { $launch += ' --ps showcaseReduceTransparency true' }
if ($ImmersiveMaterial) { $launch += ' --ps showcaseReduceTransparency false' }
$remoteImage = "/data/local/tmp/dsh-ui-$Screen-$State-$Theme.jpeg"
$remoteLayout = "/data/local/tmp/dsh-ui-$Screen-$State-$Theme.json"
$localImage = Join-Path $captureDir 'screen.jpeg'
$localLayout = Join-Path $captureDir 'layout.json'
$probeLayout = Join-Path $captureDir 'layout-probe.json'
$fixtureLaunchAttempts = 0
while ($true) {
  $fixtureLaunchAttempts++
  & $hdc -t $Device shell $launch
  if ($LASTEXITCODE -ne 0) {
    throw "Fixture launch failed: $State/$Theme/$Screen"
  }
  try {
    $null = Wait-FixtureReady `
      -BundleName $bundle `
      -Screen $Screen `
      -State $State `
      -RemoteProbeLayout "/data/local/tmp/dsh-ui-ready-$Screen-$State-$Theme.json" `
      -ProbeLayout $probeLayout `
      -TimeoutSeconds $StartupTimeoutSeconds
    break
  } catch {
    if ($fixtureLaunchAttempts -ge 2) { throw }
    $timeoutPath = Join-Path $captureDir 'startup-timeout.json'
    if (Test-Path -LiteralPath $timeoutPath) {
      Move-Item -LiteralPath $timeoutPath -Destination (Join-Path $captureDir 'startup-retry-1.json') -Force
    }
    Stop-FixtureApp -BundleName $bundle
    Start-Sleep -Milliseconds 1500
  }
}
$tailEvidence = [ordered]@{ attempted = $false; atTail = $true; swipes = 0 }
if ($State -like 'showcase-*') {
  $tailEvidence = Move-ShowcaseToTail `
    -BundleName $bundle `
    -RemotePath "/data/local/tmp/dsh-ui-tail-$Screen-$State-$Theme.json" `
    -LocalPath (Join-Path $captureDir 'tail-layout.json')
  if (-not $tailEvidence.atTail) {
    throw "Fixture transcript did not settle at the tail: $State/$Theme/$Screen"
  }
}

& $hdc -t $Device shell "uitest screenCap -p $remoteImage"
if ($LASTEXITCODE -ne 0) {
  throw 'Screen capture failed.'
}
& $hdc -t $Device file recv $remoteImage $localImage | Out-Null
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $localImage)) {
  throw "Screenshot was not received from the device: $localImage"
}
& $hdc -t $Device shell "uitest dumpLayout -p $remoteLayout -i -b $bundle"
if ($LASTEXITCODE -ne 0) {
  throw 'UI layout dump failed.'
}
& $hdc -t $Device file recv $remoteLayout $localLayout | Out-Null
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $localLayout)) {
  throw "Layout dump was not received from the device: $localLayout"
}

# The drawer is a lazy list: a workspace header below the first viewport is not
# in the layout tree until it scrolls in. The captured frame stays the first
# frame (its own markers are asserted on it); a second dump after one drawer
# scroll proves the remaining registered workspace headers render too.
$scrolledLayout = Join-Path $captureDir 'layout-scrolled.json'
$scrolledRemote = "/data/local/tmp/dsh-ui-$Screen-$State-$Theme-scrolled.json"
if ($Screen -eq 'sidebar' -and $State -notlike 'session-search*') {
  & $hdc -t $Device shell "uitest uiInput swipe 540 2200 540 900 600" | Out-Null
  if ($LASTEXITCODE -ne 0) {
    throw 'Sidebar scroll failed.'
  }
  Start-Sleep -Milliseconds 400
  & $hdc -t $Device shell "uitest dumpLayout -p $scrolledRemote -i -b $bundle" | Out-Null
  if ($LASTEXITCODE -ne 0) {
    throw 'Scrolled layout dump failed.'
  }
  & $hdc -t $Device file recv $scrolledRemote $scrolledLayout | Out-Null
  if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $scrolledLayout)) {
    throw "Scrolled layout dump was not received: $scrolledLayout"
  }
}

$layoutAssertion = 'not-requested'
if ($Screen -eq 'conversation') {
  $assertScript = Join-Path $PSScriptRoot 'device-ui-layout-assert.py'
  $assertionArguments = @(
    $localLayout,
    '--match',
    'DeepSeek-V4-Pro',
    '--require-composer-visible'
  )
  if ($State -like 'job-*') {
    # The task sheet replaces the composer while open.
    $title = if ($State -eq 'job-detail') { '任务详情' } else { '后台任务' }
    $layoutJson = [IO.File]::ReadAllText($localLayout)
    if (-not $layoutJson.Contains('jobs-refresh') -or -not $layoutJson.Contains('jobs-back')) {
      throw "Task sheet controls missing: $captureDir"
    }
    $assertionArguments = @($localLayout, '--match', $title)
  }
  $assertionOutput = & python $assertScript @assertionArguments 2>&1
  $assertionExit = $LASTEXITCODE
  $assertionOutput | Set-Content -LiteralPath (Join-Path $captureDir 'layout-assert.txt') -Encoding utf8
  if ($assertionExit -ne 0) {
    throw "Bottom-dock layout assertion failed: $captureDir"
  }
  $layoutAssertion = 'passed'
}

$bundleDump = (& $hdc -t $Device shell "bm dump -n $bundle" | Out-String)
$versionMatch = [regex]::Match($bundleDump, '"versionName"\s*:\s*"([^"]+)"')
$model = ((& $hdc -t $Device shell 'param get const.product.model') -join ' ').Trim()
$api = ((& $hdc -t $Device shell 'param get const.ohos.apiversion') -join ' ').Trim()
$appProcessId = ((& $hdc -t $Device shell "pidof $bundle") -join ' ').Trim()
$manifest = [ordered]@{
  generatedAt = (Get-Date).ToUniversalTime().ToString('o')
  device = $Device
  deviceModel = $model
  apiVersion = $api
  bundleName = $bundle
  variant = 'mock'
  bundleVersion = if ($versionMatch.Success) { $versionMatch.Groups[1].Value } else { '' }
  processId = $appProcessId
  layoutAssertion = $layoutAssertion
  fixture = [ordered]@{
    storeShowcase = $true
    screen = $Screen
    state = $State
    theme = $Theme
    reduceMotion = [bool]$ReduceMotion
    reduceTransparency = [bool]$ReduceTransparency
    immersiveMaterial = [bool]$ImmersiveMaterial
    launchAttempts = $fixtureLaunchAttempts
    tailScroll = $tailEvidence
  }
  files = [ordered]@{
    screenshot = 'screen.jpeg'
    layout = 'layout.json'
    assertion = if ($Screen -eq 'conversation') { 'layout-assert.txt' } else { '' }
  }
}
$manifest |
  ConvertTo-Json -Depth 4 |
  Set-Content -LiteralPath (Join-Path $captureDir 'manifest.json') -Encoding utf8

Get-ChildItem -LiteralPath $captureDir | Select-Object FullName, Length, LastWriteTime
