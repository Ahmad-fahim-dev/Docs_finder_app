#requires -Version 5.1
<#
.SYNOPSIS
    Stop the optional DocFinder API started by start.ps1.
.EXAMPLE
    .\stop.ps1
#>
[CmdletBinding()]
param()

$backendDir = [System.IO.Path]::GetFullPath(
    (Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Definition) 'backend')
)
$listeners = Get-NetTCPConnection -LocalPort 8000 -State Listen -ErrorAction SilentlyContinue

foreach ($listener in $listeners) {
    $process = Get-CimInstance Win32_Process `
        -Filter "ProcessId = $($listener.OwningProcess)" `
        -ErrorAction SilentlyContinue
    if (
        $process -and
        $process.CommandLine -like '*uvicorn*main:app*' -and
        $process.CommandLine.IndexOf(
            $backendDir,
            [System.StringComparison]::OrdinalIgnoreCase
        ) -ge 0
    ) {
        Stop-Process -Id $process.ProcessId -Force
        Write-Host "Stopped DocFinder API process $($process.ProcessId)." -ForegroundColor Gray
    }
}
