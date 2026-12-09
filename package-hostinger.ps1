[CmdletBinding()]
param(
  [string]$PackageRoot = (Join-Path (Split-Path -Parent $PSScriptRoot) 'SandyPawsCRM-build-upload'),
  [string]$OutputZip = (Join-Path (Split-Path -Parent $PSScriptRoot) 'SandyPawsCRM-build-upload.zip'),
  [switch]$Force
)

$ErrorActionPreference = 'Stop'
$packagePath = (Resolve-Path -LiteralPath $PackageRoot).Path.TrimEnd('\', '/')
$requiredFiles = @(
  'backend/server.js',
  'backend/dist/server.js',
  'backend/migrations/004_phase1_pet_name.sql',
  'backend/scripts/seed-dev-data.sql',
  'frontend/dist/index.html',
  'frontend/dist/.htaccess',
  'frontend/.htaccess',
  'database/mysql/01_mysql_ddl.sql',
  'database/mysql/02_mysql_seed.sql',
  'database/mysql/02b_mysql_petname_migration.sql',
  'database/mysql/03_mysql_views.sql',
  'database/mysql/04_mysql_procedures.sql',
  'database/mysql/05_mysql_triggers.sql',
  'database/mysql/06_mysql_users_active.sql'
)

foreach ($relativePath in $requiredFiles) {
  if (-not (Test-Path -LiteralPath (Join-Path $packagePath $relativePath) -PathType Leaf)) {
    throw "Required deployment file is missing: $relativePath"
  }
}

$environmentTemplates = Get-ChildItem -LiteralPath (Join-Path $packagePath 'backend') -File -Force |
  Where-Object { $_.Name -eq '.env.example' -or ($_.Name.StartsWith('.env.') -and $_.Name.EndsWith('.example')) }
foreach ($template in $environmentTemplates) {
  $unsafeCredential = Get-Content -LiteralPath $template.FullName |
    Where-Object {
      $_ -match '^(DB_PASSWORD|JWT_SECRET|DEMO_PASSWORD|QA_[A-Z0-9_]*_PASSWORD)=' -and
      $_ -notmatch '^(DB_PASSWORD|JWT_SECRET|DEMO_PASSWORD|QA_[A-Z0-9_]*_PASSWORD)=replace-with-'
    }
  if ($unsafeCredential) {
    throw "Non-placeholder credential found in environment template: $($template.Name)"
  }
}

if ((Test-Path -LiteralPath $OutputZip) -and -not $Force) {
  throw "Archive already exists; use -Force to replace it: $OutputZip"
}

$stagePath = Join-Path ([IO.Path]::GetTempPath()) ('sandypaws-package-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stagePath | Out-Null

try {
  Get-ChildItem -LiteralPath $packagePath -Recurse -File -Force | ForEach-Object {
    $relativePath = $_.FullName.Substring($packagePath.Length).TrimStart([char[]]@('\', '/'))
    $segments = $relativePath -split '[\\/]'
    $name = $_.Name

    if ($segments -contains '.git' -or $segments -contains 'node_modules') {
      return
    }
    if ($name -match '^\.env($|\.)' -and $name -notmatch '\.example$') {
      return
    }
    if ($_.Extension -in @('.zip', '.log', '.tmp', '.bak', '.swp', '.pem', '.key', '.p12', '.pfx', '.crt', '.cer')) {
      return
    }

    $destination = Join-Path $stagePath $relativePath
    New-Item -ItemType Directory -Path (Split-Path -Parent $destination) -Force | Out-Null
    Copy-Item -LiteralPath $_.FullName -Destination $destination
  }

  foreach ($relativePath in $requiredFiles) {
    if (-not (Test-Path -LiteralPath (Join-Path $stagePath $relativePath) -PathType Leaf)) {
      throw "Required deployment file was excluded from the archive: $relativePath"
    }
  }

  $outputDirectory = Split-Path -Parent $OutputZip
  if (-not (Test-Path -LiteralPath $outputDirectory)) {
    New-Item -ItemType Directory -Path $outputDirectory -Force | Out-Null
  }
  Compress-Archive -Path (Join-Path $stagePath '*') -DestinationPath $OutputZip -CompressionLevel Optimal -Force
  Write-Output "Created clean deployment archive: $OutputZip"
}
finally {
  Remove-Item -LiteralPath $stagePath -Recurse -Force
}
