param(
  [string]$DevEcoHome = '',
  [string]$Device = '',
  [string]$OutputDir = '',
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
if (-not $OutputDir) {
  $OutputDir = Join-Path $repo 'artifacts\device-ui-remote-e2e'
}
if (-not [IO.Path]::IsPathRooted($OutputDir)) {
  $OutputDir = Join-Path $repo $OutputDir
}
$OutputDir = [IO.Path]::GetFullPath($OutputDir)
$captureDir = Join-Path $OutputDir 'remote'
New-Item -ItemType Directory -Force -Path $captureDir | Out-Null

if (-not $Device) {
  $ready = @(& $hdc list targets -v | Where-Object {
    $_ -match '\tUSB\t(?:Ready|Connected)\t' -and $_ -notmatch '\tOffline\t'
  })
  if ($ready.Count -eq 0) {
    throw 'No ready USB HarmonyOS device is available; remote E2E remains pending.'
  }
  $Device = ($ready[0] -split "`t")[0]
}

$mockScript = Join-Path $PSScriptRoot 'device-ui-mock.ps1'
$queryScript = Join-Path $PSScriptRoot 'device-ui-layout-query.py'
$bundle = 'io.github.stlin256.dshharmony'
$e2eStartedAt = Get-Date

function Dump-Layout {
  param([string]$Name)
  $remote = "/data/local/tmp/dsh-remote-$Name.json"
  $local = Join-Path $captureDir "$Name.json"
  & $hdc -t $Device shell "uitest dumpLayout -p $remote -i -b $bundle" | Out-Null
  if ($LASTEXITCODE -ne 0) {
    throw "Layout dump failed: $Name"
  }
  & $hdc -t $Device file recv $remote $local | Out-Null
  if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $local)) {
    throw "Layout receive failed: $Name"
  }
  return $local
}

function Query-ById {
  param(
    [string]$Layout,
    [string]$Id,
    [ValidateSet('text', 'clickable', 'checkable')]
    [string]$Target = 'text',
    [int]$ExpectCount = 1
  )
  $raw = & python $queryScript $Layout --find-id $Id --target $Target --expect-count $ExpectCount 2>&1
  if ($LASTEXITCODE -ne 0) {
    throw "Layout id query failed for '$Id': $($raw -join [Environment]::NewLine)"
  }
  return (($raw -join '') | ConvertFrom-Json)
}

function Assert-RemoteId {
  param(
    [string]$Name,
    [string]$Id,
    [ValidateSet('text', 'clickable', 'checkable')]
    [string]$Target = 'text',
    [int]$TimeoutMilliseconds = 8000
  )
  $deadline = [DateTime]::UtcNow.AddMilliseconds($TimeoutMilliseconds)
  $lastError = ''
  do {
    try {
      $layout = Dump-Layout $Name
      return @{
        Layout = $layout
        Node = Query-ById $layout $Id $Target
      }
    } catch {
      $lastError = $_.Exception.Message
      Start-Sleep -Milliseconds 250
    }
  } while ([DateTime]::UtcNow -lt $deadline)
  throw "Timed out waiting for layout id '$Id': $lastError"
}

function Invoke-Click {
  param([object]$Node)
  if ($null -eq $Node.x -or $null -eq $Node.y) {
    throw "Node has no click coordinate: $($Node.bounds)"
  }
  & $hdc -t $Device shell "uitest uiInput click $($Node.x) $($Node.y)" | Out-Null
  if ($LASTEXITCODE -ne 0) {
    throw "Click failed at $($Node.x),$($Node.y)"
  }
}

function Launch-Fixture {
  param(
    [string]$Screen,
    [string]$State,
    [string]$Theme,
    [bool]$ReduceMotion,
    [bool]$FirstLaunch
  )
  $arguments = @{
    DevEcoHome = $DevEcoHome
    Device = $Device
    Screen = $Screen
    State = $State
    Theme = $Theme
    OutputDir = $OutputDir
    ResetData = $true
  }
  if (-not $FirstLaunch -or $SkipBuild) { $arguments.SkipBuild = $true }
  if (-not $FirstLaunch -or $SkipInstall) { $arguments.SkipInstall = $true }
  if ($ReduceMotion) { $arguments.ReduceMotion = $true }
  & $mockScript @arguments | Out-Host
}

function Tap-Remote([string]$Id) {
  $found = Assert-RemoteId $Id "remote-$Id" clickable
  Invoke-Click $found.Node
  Start-Sleep -Milliseconds 350
}
Launch-Fixture -Screen 'remote' -State 'remote-login' -Theme 'light' -FirstLaunch $true
Tap-Remote login
Tap-Remote verify
Tap-Remote refresh
Tap-Remote host-demo
Tap-Remote session-sample
Tap-Remote earlier
Tap-Remote allow
Tap-Remote cancel
$field = (Assert-RemoteId field remote-input).Node
& $hdc -t $Device shell "uitest uiInput inputText $($field.x) $($field.y) hello"
if ($LASTEXITCODE -ne 0) { throw "Remote text input failed" }
& $hdc -t $Device shell 'uitest uiInput keyEvent Back'
Tap-Remote send
Assert-RemoteId sent remote-cancel clickable | Out-Null
Tap-Remote back
Tap-Remote create
Tap-Remote reject
Tap-Remote drop
Assert-RemoteId recovered remote-allow clickable | Out-Null
Tap-Remote back
Tap-Remote back
Tap-Remote logout
Assert-RemoteId cleared remote-login clickable | Out-Null
Launch-Fixture -Screen 'remote' -State 'remote-chat' -Theme 'dark' -ReduceMotion $true
Tap-Remote drop
Tap-Remote retry
Tap-Remote logout
