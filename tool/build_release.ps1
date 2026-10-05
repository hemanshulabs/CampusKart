param(
  [string]$ApiBaseUrl = 'https://campuskart-api-staging.campuskart7.workers.dev/api/v1',
  [string]$BuildName = '1.0.0',
  [int]$BuildNumber = 2
)

$serverEnv = Join-Path $PSScriptRoot '..\server\.env'
if (-not (Test-Path -LiteralPath $serverEnv)) {
  throw "Missing $serverEnv. Create server/.env from server/.env.example first."
}

$publishableKey = $null
foreach ($line in Get-Content -LiteralPath $serverEnv) {
  if ($line -match '^\s*CLERK_PUBLISHABLE_KEY\s*=\s*(.+?)\s*$') {
    $publishableKey = $matches[1].Trim()
    break
  }
}

if ([string]::IsNullOrWhiteSpace($publishableKey)) {
  throw 'CLERK_PUBLISHABLE_KEY is empty in server/.env.'
}
if ([string]::IsNullOrWhiteSpace($ApiBaseUrl) -or $ApiBaseUrl -notmatch '^https?://') {
  throw 'ApiBaseUrl must be an absolute http(s) URL ending in /api/v1.'
}

flutter build apk --release `
  "--dart-define=CLERK_PUBLISHABLE_KEY=$publishableKey" `
  "--dart-define=API_BASE_URL=$ApiBaseUrl" `
  "--build-name=$BuildName" `
  "--build-number=$BuildNumber"
