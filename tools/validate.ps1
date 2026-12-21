# Runs every static gate. Usage: powershell -ExecutionPolicy Bypass -File tools/validate.ps1
$ErrorActionPreference = "Continue"
$env:PATH = "$env:USERPROFILE\.rokit\bin;$env:PATH"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$fail = 0
function Step($name, [scriptblock]$cmd) {
  Write-Host "== $name"
  & $cmd
  if ($LASTEXITCODE -ne 0) { Write-Host "FAILED: $name" -ForegroundColor Red; $script:fail++ } else { Write-Host "ok" -ForegroundColor Green }
}
Step "utf8 / line endings" { python tools/check_utf8.py }
Step "static check"        { python tools/static_check.py }
Step "rojo build"          { New-Item -ItemType Directory -Force build | Out-Null; rojo build default.project.json -o build/validate.rbxlx }
Step "rojo sourcemap"      { rojo sourcemap default.project.json -o sourcemap.json }
Step "selene"              { selene --allow-warnings --display-style quiet src }
Step "stylua (advisory)"   { stylua --check src; $global:LASTEXITCODE = 0 }
Step "release check (advisory)" { python tools/release_check.py; $global:LASTEXITCODE = 0 }
if ($fail -gt 0) { Write-Host "$fail step(s) failed" -ForegroundColor Red; exit 1 }
Write-Host "ALL GATES PASSED" -ForegroundColor Green
