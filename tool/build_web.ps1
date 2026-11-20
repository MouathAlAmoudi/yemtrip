# Builds the web version for static hosting (Vercel; deploy with tool/deploy_web.ps1).
#
#   powershell -ExecutionPolicy Bypass -File tool/build_web.ps1
#
# Uses .env.web, which must hold ONLY SUPABASE_URL and SUPABASE_ANON_KEY (both
# are public by design; data is protected by RLS). It never reads .env for the
# build, so FIGMA_TOKEN can't reach the web files. After the build it checks
# build/web for every other value in .env and stops if one is found.

$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)

$allowed = @('SUPABASE_URL', 'SUPABASE_ANON_KEY')

function Read-EnvFile([string]$path) {
  $vars = @{}
  foreach ($line in Get-Content $path) {
    $t = $line.Trim()
    if ($t -eq '' -or $t.StartsWith('#')) { continue }
    $i = $t.IndexOf('=')
    if ($i -lt 1) { continue }
    $vars[$t.Substring(0, $i).Trim()] = $t.Substring($i + 1).Trim()
  }
  return $vars
}

if (-not (Test-Path '.env.web')) {
  throw '.env.web is missing. Create it with only SUPABASE_URL=... and SUPABASE_ANON_KEY=... (see README).'
}
$web = Read-EnvFile '.env.web'
foreach ($k in $web.Keys) {
  if ($allowed -notcontains $k) { throw ".env.web may only contain $($allowed -join ', '); found '$k'." }
}
foreach ($k in $allowed) {
  if (-not $web[$k]) { throw ".env.web: $k is empty or missing." }
}

Write-Host '> flutter build web --release --dart-define-from-file=.env.web'
flutter build web --release --dart-define-from-file=.env.web
if ($LASTEXITCODE -ne 0) { throw 'flutter build web failed.' }

if (-not (Test-Path 'build/web/vercel.json')) { throw 'build/web/vercel.json is missing (it comes from web/vercel.json).' }

# Secret check: no value from .env except the allowed ones may appear in the build.
$secrets = @()
if (Test-Path '.env') {
  $all = Read-EnvFile '.env'
  foreach ($k in $all.Keys) {
    if ($allowed -notcontains $k -and $all[$k].Length -ge 8) { $secrets += @{ Name = $k; Value = $all[$k] } }
  }
}
$files = Get-ChildItem 'build/web' -Recurse -File | Where-Object { $_.Length -lt 50MB }
foreach ($f in $files) {
  $text = [System.IO.File]::ReadAllText($f.FullName)
  if ($text.Contains('FIGMA_TOKEN')) { throw "Found the name FIGMA_TOKEN in $($f.FullName)." }
  foreach ($s in $secrets) {
    if ($text.Contains($s.Value)) { throw "The value of $($s.Name) from .env is in $($f.FullName). Do not publish this build." }
  }
}
Write-Host "OK: build/web is ready ($($files.Count) files checked, no secrets found)."
Write-Host 'Deploy: powershell -ExecutionPolicy Bypass -File tool/deploy_web.ps1'
