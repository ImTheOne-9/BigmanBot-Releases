param(
  [Parameter(Mandatory = $true)]
  [ValidatePattern('^v?\d+\.\d+\.\d+$')]
  [string]$Version
)

$ErrorActionPreference = "Stop"
$ver = $Version -replace '^v', ''
$repo = Split-Path -Parent $MyInvocation.MyCommand.Path
$now = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")

$wt = Join-Path $env:TEMP "bmb_channels_promote"
if (Test-Path $wt) {
  git -C $repo worktree remove --force $wt 2>$null
}

git -C $repo fetch origin channels
git -C $repo worktree add -B channels $wt origin/channels

try {
  $stableFile = Join-Path $wt "stable.json"
  $prevHistory = @()
  if (Test-Path $stableFile) {
    $cur = Get-Content $stableFile -Raw | ConvertFrom-Json
    if ($cur.history) {
      $prevHistory = @($cur.history | Where-Object { $_.version -ne $ver })
    }
  }

  $newHistory = @(@{ version = $ver; promotedAt = $now }) + $prevHistory
  $payload = [ordered]@{
    channel    = "stable"
    version    = $ver
    platforms  = @("linux/amd64")
    releaseUrl = "https://github.com/ImTheOne-9/BigmanBot-Releases/releases/tag/v$ver"
    releasedAt = $now
    promotedAt = $now
    history    = $newHistory
  }

  $json = ($payload | ConvertTo-Json -Depth 6) + "`n"
  [IO.File]::WriteAllText($stableFile, $json, (New-Object Text.UTF8Encoding($false)))

  git -C $wt add stable.json
  $diff = git -C $wt status --porcelain
  if ($diff) {
    git -C $wt commit -m "chore(channel): promote v$ver to stable"
    git -C $wt push origin channels
    Write-Host "Promoted v$ver to stable channel successfully!" -ForegroundColor Green
  } else {
    Write-Host "v$ver is already the current stable version." -ForegroundColor Yellow
  }
} finally {
  git -C $repo worktree remove --force $wt 2>$null
}
