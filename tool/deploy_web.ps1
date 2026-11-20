# Builds the web app safely and publishes it to the Vercel project "yemtrip"
# (production, always the same URL: https://yemtrip.vercel.app).
#
#   powershell -ExecutionPolicy Bypass -File tool/deploy_web.ps1
#
# Needs: Node (npx), "npx vercel login" once, and the folder linked once
# ("npx vercel link --yes --project yemtrip" creates .vercel/project.json;
# git-ignored). The build is tool/build_web.ps1, which stops if any secret is
# found in build/web. Only build/web is uploaded (static files; web/vercel.json
# sends every route to index.html so refresh works anywhere).

$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)

if (-not (Test-Path '.vercel/project.json')) {
  throw 'Not linked to Vercel. Run once: npx vercel link --yes --project yemtrip'
}
$link = Get-Content '.vercel/project.json' -Raw | ConvertFrom-Json
if (-not $link.projectId -or -not $link.orgId) { throw '.vercel/project.json is missing projectId/orgId. Run: npx vercel link --yes --project yemtrip' }

& powershell -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'build_web.ps1')
if ($LASTEXITCODE -ne 0) { throw 'Build failed or a secret was found; nothing was deployed.' }

# Deploy build/web as the linked project (the env vars point the CLI at it).
$env:VERCEL_ORG_ID = $link.orgId
$env:VERCEL_PROJECT_ID = $link.projectId
Write-Host '> npx vercel deploy build/web --prod --yes'
npx --yes vercel deploy build/web --prod --yes
if ($LASTEXITCODE -ne 0) { throw 'vercel deploy failed.' }
Write-Host 'Done: https://yemtrip.vercel.app'
