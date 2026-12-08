@echo off
setlocal

where.exe pwsh.exe >nul 2>&1
if errorlevel 1 (
    set "PSModulePath="
    "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -File "%~dp0scripts\start-local-acceptance.ps1"
) else (
    pwsh.exe -NoProfile -File "%~dp0scripts\start-local-acceptance.ps1"
)

set "launcherExit=%errorlevel%"
if not "%launcherExit%"=="0" pause
exit /b %launcherExit%
