# Builds the web app safely and publishes it to the YEMTRIP Netlify site (production).
#
#   powershell -ExecutionPolicy Bypass -File tool/deploy_web.ps1
#
# Needs: netlify-cli (npm i -g netlify-cli), "netlify login" once, and the site
# linked once (.netlify/state.json holds its id; git-ignored). The build itself
# is tool/build_web.ps1, which stops if any secret is found in build/web.

$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)

if (-not (Get-Command netlify -ErrorAction SilentlyContinue)) {
  throw 'netlify-cli is missing. Install it with: npm install -g netlify-cli'
}
if (-not (Test-Path '.netlify/state.json')) {
  throw 'This folder is not linked to a Netlify site. Run: netlify link --name yemtrip'
}
$siteId = (Get-Content '.netlify/state.json' -Raw | ConvertFrom-Json).siteId
if (-not $siteId) { throw '.netlify/state.json has no siteId. Run: netlify link --name yemtrip' }

& powershell -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'build_web.ps1')
if ($LASTEXITCODE -ne 0) { throw 'Build failed or a secret was found; nothing was deployed.' }

Write-Host "> netlify deploy --prod --dir build/web --site $siteId"
netlify deploy --prod --dir build/web --site $siteId --message "deploy_web.ps1 $(Get-Date -Format s)"
if ($LASTEXITCODE -ne 0) { throw 'netlify deploy failed.' }
Write-Host 'Done: the site is live.'
