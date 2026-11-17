# Runs the i4MatrixHR API on this PC and publishes it on the internet through
# a free ngrok link, so QA phones with the APK can reach it from anywhere.
#
# Started by "Start i4MatrixHR Server.bat" on the Desktop. Keep this window
# open while QA is testing: it restarts the API or the link if either stops
# and keeps the PC from going to sleep. Close the window to stop the link.
#
# The ngrok authtoken is kept in %USERPROFILE%\.i4matrixhr (outside the
# project and OneDrive). It is a separate ngrok account from any other
# tunnel on this PC, and uses its own dashboard port (4041), so other
# ngrok tunnels are not touched.

$ErrorActionPreference = 'Stop'
$Host.UI.RawUI.WindowTitle = 'i4MatrixHR server - keep this window open'

$backend  = Split-Path -Parent $PSScriptRoot
$cfgDir   = Join-Path $env:USERPROFILE '.i4matrixhr'
$tokenCfg = Join-Path $cfgDir 'ngrok-token.yml'
$webCfg   = Join-Path $cfgDir 'ngrok-web.yml'
$port     = 4000
$ngrokApi = 'http://127.0.0.1:4041/api/tunnels'

New-Item -ItemType Directory -Force $cfgDir | Out-Null

function Write-Line($text, $color = 'Gray') {
  Write-Host ("[{0:HH:mm:ss}] {1}" -f (Get-Date), $text) -ForegroundColor $color
}

# --- One-time setup: the authtoken of the ngrok account used for i4MatrixHR.
if (-not (Test-Path $tokenCfg)) {
  Write-Host ''
  Write-Host ' One-time setup' -ForegroundColor Cyan
  Write-Host ' 1. Sign in to dashboard.ngrok.com with the ngrok account made for i4MatrixHR.'
  Write-Host ' 2. Open "Your Authtoken" and copy the token.'
  Write-Host ' 3. Paste it here (right-click pastes) and press Enter.'
  Write-Host ''
  $token = (Read-Host ' Authtoken').Trim()
  if (-not $token) { Write-Line 'No token entered. Close this window and try again.' Red; Read-Host; exit 1 }
  & ngrok config add-authtoken $token --config $tokenCfg | Out-Null
  if ($LASTEXITCODE -ne 0) { Write-Line 'ngrok did not accept that token.' Red; Read-Host; exit 1 }
  Write-Line 'Token saved.' Green
}

# The link's own dashboard port, so it never clashes with another ngrok.
Set-Content -Path $webCfg -Encoding Ascii -Value @(
  'version: "3"',
  'agent:',
  '  web_addr: 127.0.0.1:4041'
)

function Test-Api {
  try { (Invoke-RestMethod "http://127.0.0.1:$port/api/health" -TimeoutSec 4).status -eq 'ok' }
  catch { $false }
}

function Get-Link {
  try {
    $t = (Invoke-RestMethod $ngrokApi -TimeoutSec 4).tunnels |
      Where-Object { $_.proto -eq 'https' } | Select-Object -First 1
    if ($t) { $t.public_url } else { $null }
  } catch { $null }
}

function Wait-For($check, $seconds) {
  for ($i = 0; $i -lt $seconds; $i++) {
    $v = & $check
    if ($v) { return $v }
    Start-Sleep -Seconds 1
  }
  return $null
}

# Keep the PC awake while this window is open (the screen may still turn off).
Add-Type -Namespace I4M -Name Power -MemberDefinition @'
[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint flags);
'@
[I4M.Power]::SetThreadExecutionState([uint32]'0x80000001') | Out-Null

Write-Host ''
Write-Host ' i4MatrixHR server' -ForegroundColor Cyan
Write-Host ' Keep this window open while QA is testing. Close it to stop.'
Write-Host ''

$shown = $null
while ($true) {
  if (-not (Test-Api)) {
    Write-Line 'Starting the API...' Yellow
    Start-Process -FilePath 'node' -ArgumentList 'src/server.js' `
      -WorkingDirectory $backend -WindowStyle Minimized
    if (Wait-For { Test-Api } 40) { Write-Line 'API is running.' Green }
    else { Write-Line 'The API did not start. Check the minimised "node" window for the error.' Red }
  }

  $link = Get-Link
  if (-not $link) {
    Write-Line 'Opening the internet link...' Yellow
    Start-Process -FilePath 'ngrok' -WindowStyle Minimized -ArgumentList @(
      'http', "$port", '--config', "`"$tokenCfg`"", '--config', "`"$webCfg`""
    )
    $link = Wait-For { Get-Link } 30
    if (-not $link) { Write-Line 'The link did not open. Check the minimised "ngrok" window.' Red }
  }

  if ($link -and $link -ne $shown) {
    Write-Line "Online at $link" Green
    Write-Line 'QA phones with the i4MatrixHR APK can use the app now.' Green
    $shown = $link
  }

  Start-Sleep -Seconds 20
}
