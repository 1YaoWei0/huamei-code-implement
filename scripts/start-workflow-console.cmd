@echo off
setlocal

rem Launcher for start-workflow-console.ps1.
rem
rem Double-clicking a .ps1 file directly, or using the Run with PowerShell
rem context menu, closes the console window the instant the PowerShell
rem process exits, whether it finished normally, threw an error, or was
rem rejected outright by execution policy before any script code even ran.
rem That happens at the Windows/host level, so no try/catch inside the
rem PowerShell script can prevent it.
rem
rem This cmd file avoids that problem: it runs in an outer cmd.exe process
rem and always ends with pause, so the window stays open with
rem Press any key to continue . . . no matter what happened inside
rem PowerShell.
rem
rem Note: avoid unbalanced parentheses in these comment lines. cmd.exe scans
rem the whole file for matching parentheses to find the end of if/else
rem blocks below, and a stray paren character inside a rem line, even
rem though it is just a comment to a human reader, can break that scan and
rem produce a confusing "was unexpected at this time" parser error.

set "SCRIPT_DIR=%~dp0"
set "TARGET_SCRIPT=%SCRIPT_DIR%start-workflow-console.ps1"

where pwsh >nul 2>nul
if %ERRORLEVEL% EQU 0 (
    pwsh -NoProfile -ExecutionPolicy Bypass -File "%TARGET_SCRIPT%"
) else (
    echo pwsh PowerShell 7 was not found on PATH. Falling back to Windows PowerShell.
    powershell -NoProfile -ExecutionPolicy Bypass -File "%TARGET_SCRIPT%"
)

echo.
echo Workflow console exited with code %ERRORLEVEL%.
pause
