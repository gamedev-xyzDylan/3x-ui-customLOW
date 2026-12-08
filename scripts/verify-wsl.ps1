$ErrorActionPreference = 'Stop'

$repo = Split-Path -Parent $PSScriptRoot
$logDir = Join-Path $repo '.cache\wsl-verify'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$logPath = Join-Path $logDir "make-verify-$stamp-$PID.log"
$writer = [IO.StreamWriter]::new($logPath, $false, [Text.UTF8Encoding]::new($false))
$writer.AutoFlush = $true

function Write-VerificationLine([string]$Line) {
    $writer.WriteLine($Line)
    Write-Host $Line
}

$exitCode = 1
try {
    Write-VerificationLine "Starting make verify in Ubuntu-24.04 at $(Get-Date -Format o)"
    Write-VerificationLine "Log file $logPath"
    $wsl = Join-Path $env:SystemRoot 'System32\wsl.exe'
    if (!(Test-Path -LiteralPath $wsl -PathType Leaf)) {
        throw 'wsl.exe was not found. See docs/development/testing.md.'
    }

    # Log native stderr as text and report the exit code from WSL.
    $PSNativeCommandUseErrorActionPreference = $false
    $ErrorActionPreference = 'Continue'
    & $wsl -d Ubuntu-24.04 -u xui-verify --cd $repo --exec /bin/bash scripts/verify-wsl.sh 2>&1 |
        ForEach-Object { Write-VerificationLine ([string]$_) }
    $exitCode = $LASTEXITCODE
} catch {
    Write-VerificationLine $_.Exception.Message
} finally {
    Write-VerificationLine "Finished at $(Get-Date -Format o) with exit code $exitCode"
    Write-VerificationLine "Log file $logPath"
    $writer.Dispose()
}
exit $exitCode
