#requires -Version 5.1
<#
.SYNOPSIS
    Start the optional DocFinder API on localhost.
.EXAMPLE
    .\start.ps1
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Definition
$backendDir = Join-Path $root 'backend'
$pythonLauncher = Get-Command py -ErrorAction SilentlyContinue

if (-not $pythonLauncher) {
    throw 'Python launcher (py) was not found. Install Python 3.12.'
}
if (-not (Test-Path (Join-Path $backendDir 'main.py'))) {
    throw "Backend entry point not found: $backendDir\main.py"
}

Start-Process `
    -FilePath $pythonLauncher.Source `
    -ArgumentList @('-3.12', '-m', 'uvicorn', 'main:app', '--host', '127.0.0.1', '--port', '8000') `
    -WorkingDirectory $backendDir `
    -WindowStyle Normal

Write-Host 'Optional API starting at http://127.0.0.1:8000' -ForegroundColor Green
Write-Host 'The Android app does not require or connect to this API.' -ForegroundColor Gray
