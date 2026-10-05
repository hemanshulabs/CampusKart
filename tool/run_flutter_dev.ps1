param(
  [string]$ApiBaseUrl = 'http://10.0.2.2:3000/api/v1'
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

flutter run `
  "--dart-define=CLERK_PUBLISHABLE_KEY=$publishableKey" `
  "--dart-define=API_BASE_URL=$ApiBaseUrl"
