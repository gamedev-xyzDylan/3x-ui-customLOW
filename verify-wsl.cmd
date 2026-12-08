@echo off
setlocal

where.exe pwsh.exe >nul 2>&1
if errorlevel 1 (
    set "PSModulePath="
    "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -File "%~dp0scripts\verify-wsl.ps1"
) else (
    pwsh.exe -NoProfile -File "%~dp0scripts\verify-wsl.ps1"
)

set "verifyExit=%errorlevel%"
echo.
pause
exit /b %verifyExit%
