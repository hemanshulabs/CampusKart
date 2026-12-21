param(
  [string]$ApiBaseUrl = 'https://campuskart-api-staging.campuskart-api.workers.dev/api/v1',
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

$signingProperties = @{}
$signingPropertiesPath = Join-Path $PSScriptRoot '..\android\key.properties'
if (Test-Path -LiteralPath $signingPropertiesPath) {
  foreach ($line in Get-Content -LiteralPath $signingPropertiesPath) {
    if ($line -match '^\s*([^#!\s][^=]*)\s*=\s*(.*)$') {
      $signingProperties[$matches[1].Trim()] = $matches[2].Trim()
    }
  }
}

$signingInputs = @{
  storeFile = $env:CAMPUSKART_SIGNING_STORE_FILE
  storePassword = $env:CAMPUSKART_SIGNING_STORE_PASSWORD
  keyAlias = $env:CAMPUSKART_SIGNING_KEY_ALIAS
  keyPassword = $env:CAMPUSKART_SIGNING_KEY_PASSWORD
}
foreach ($name in @('storeFile', 'storePassword', 'keyAlias', 'keyPassword')) {
  if ([string]::IsNullOrWhiteSpace($signingInputs[$name])) {
    $signingInputs[$name] = $signingProperties[$name]
  }
  if ([string]::IsNullOrWhiteSpace($signingInputs[$name])) {
    throw "Release signing is incomplete: $name is missing. Configure android/key.properties or the CAMPUSKART_SIGNING_* environment variables."
  }
}
if (-not [IO.Path]::IsPathRooted($signingInputs.storeFile)) {
  throw 'Release signing storeFile must be an absolute path.'
}
if (-not (Test-Path -LiteralPath $signingInputs.storeFile -PathType Leaf)) {
  throw 'Release signing keystore file does not exist.'
}
if ($signingInputs.keyAlias -ieq 'androiddebugkey' -or
    [IO.Path]::GetFileName($signingInputs.storeFile) -ieq 'debug.keystore') {
  throw 'The Android debug signing identity cannot be used for a CampusKart release.'
}

flutter build apk --release `
  "--dart-define=CLERK_PUBLISHABLE_KEY=$publishableKey" `
  "--dart-define=API_BASE_URL=$ApiBaseUrl" `
  "--build-name=$BuildName" `
  "--build-number=$BuildNumber"
