@echo off
setlocal EnableExtensions EnableDelayedExpansion

title Windows Cleaner / Debloater v2.2

:: =========================
:: ADMIN CHECK
:: =========================
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Requesting administrator privileges...
    powershell -Command "Start-Process '%~f0' -Verb RunAs"
    exit /b
)

:: =========================
:: STATE
:: =========================
set "VERBOSE=0"
set "PREVIEW=0"
set "LOGFILE=%~dp0debloat_log.txt"

:: Write log header
if not "%PREVIEW%"=="1" (
    echo ======================================= >> "%LOGFILE%"
    echo  Debloat Run: %DATE% %TIME% >> "%LOGFILE%"
    echo ======================================= >> "%LOGFILE%"
)

:: =========================
:: MENU
:: =========================
:menu
cls
echo ===================================
echo   Windows Cleaner Tool - v2.2
echo ===================================
echo.
echo [V] Verbose : %VERBOSE%
echo [P] Preview : %PREVIEW%
echo.
echo 1 - Toggle Verbose
echo 2 - Toggle Preview
echo 3 - Run Debloat Engine
echo 4 - Create Manual Restore Point
echo 5 - Exit
echo.

choice /C 12345 /N /M "Select option: "
set "_choice=%errorlevel%"

if "%_choice%"=="5" goto exit
if "%_choice%"=="4" (
    call :create_restore_point
    pause
    goto menu
)
if "%_choice%"=="3" goto debloat
if "%_choice%"=="2" (
    if "%PREVIEW%"=="1" (set "PREVIEW=0") else (set "PREVIEW=1")
    goto menu
)
if "%_choice%"=="1" (
    if "%VERBOSE%"=="1" (set "VERBOSE=0") else (set "VERBOSE=1")
    goto menu
)
goto menu

:: =========================
:: DEBLOAT ENGINE
:: =========================
:debloat
cls
echo [!] Safety Check: Creating System Restore Point...
call :create_restore_point

echo.
echo == System Tweaks ==
choice /C YN /M "Disable Hibernate?"
if %errorlevel% equ 1 call :run_or_preview "powercfg -h off" "Hibernate disabled"

:: --- TEMP CLEANING ---
choice /C YN /M "Clean User and System Temp files?"
if %errorlevel% equ 1 (
    call :clean_temp "%TEMP%" "User temp"
    call :clean_temp "%SystemRoot%\Temp" "System temp"
)

:: --- UWP APP REMOVAL ---
echo.
echo == UWP App Removal ==
call :uwp_prompt "Microsoft.OneDriveSync" "OneDrive (UWP component)"
call :uwp_prompt "Microsoft.MicrosoftStickyNotes" "Sticky Notes"
call :uwp_prompt "Microsoft.WindowsFeedbackHub" "Feedback Hub"
call :uwp_prompt "Microsoft.People" "People App"
call :uwp_prompt "Microsoft.Office.OneNote" "OneNote"
call :uwp_prompt "Microsoft.ZuneVideo" "Movies and TV"
call :uwp_prompt "Microsoft.ZuneMusic" "Groove Music"
call :uwp_prompt "Microsoft.BingNews" "News"
call :uwp_prompt "Microsoft.BingWeather" "Weather"
call :uwp_prompt "Microsoft.XboxApp" "Xbox App"
call :uwp_prompt "Microsoft.GamingApp" "Xbox Gaming App"
call :uwp_prompt "Microsoft.Todos" "Microsoft To Do"
call :uwp_prompt "MicrosoftTeams" "Microsoft Teams"
call :uwp_prompt "Clipchamp.Clipchamp" "Clipchamp"
call :uwp_prompt "MicrosoftWindows.Client.WebExperience" "Copilot / Web Experience"

:: --- ONEDRIVE WIN32 REMOVAL ---
echo.
choice /C YN /M "Uninstall OneDrive (Win32 standalone)?"
if %errorlevel% equ 1 (
    call :remove_onedrive_win32
)

:: --- ADVANCED TWEAKS ---
echo.
echo == Advanced Tweaks ==
choice /C YN /M "Disable Delivery Optimization Service?"
if %errorlevel% equ 1 (
    call :run_or_preview "reg add HKLM\SYSTEM\CurrentControlSet\Services\DoSvc /v Start /t REG_DWORD /d 4 /f" "Delivery Optimization disabled"
)

echo.
echo All tasks completed.
if not "%PREVIEW%"=="1" echo Log saved to: %LOGFILE%
pause
goto menu

:: =========================
:: HELPER FUNCTIONS
:: =========================

:create_restore_point
if "%PREVIEW%"=="1" (
    echo [PREVIEW] Would create Restore Point: Pre-Debloat_v2.2
    exit /b 0
)
powershell -Command "Checkpoint-Computer -Description 'Pre-Debloat_v2.2' -RestorePointType 'MODIFY_SETTINGS'" >nul 2>&1
if %errorlevel% equ 0 (
    echo [+] Restore Point Created.
    call :write_log "Restore Point created successfully."
) else (
    echo [!] Failed to create Restore Point. Ensure System Protection is ON.
    call :write_log "ERROR: Failed to create Restore Point."
)
exit /b

:uwp_prompt
choice /C YN /M "Uninstall %~2?"
if %errorlevel% neq 1 exit /b
if "%PREVIEW%"=="1" (
    echo [PREVIEW] Would remove UWP: %~1
    exit /b
)
powershell -Command "Get-AppxPackage -AllUsers *%~1* | Remove-AppxPackage -AllUsers" >nul 2>&1
if %errorlevel% equ 0 (
    if "%VERBOSE%"=="1" echo [LOG] Uninstalled %~2
    call :write_log "Uninstalled UWP: %~2 (%~1)"
) else (
    echo [!] Could not remove %~2 (may not be installed or already removed)
    call :write_log "WARN: Could not remove %~2 (%~1)"
)
exit /b

:remove_onedrive_win32
if "%PREVIEW%"=="1" (
    echo [PREVIEW] Would kill OneDrive.exe and run Win32 uninstaller
    exit /b
)
taskkill /f /im OneDrive.exe >nul 2>&1

:: Try 64-bit uninstaller first, then 32-bit fallback
set "ODU64=%SystemRoot%\SysWOW64\OneDriveSetup.exe"
set "ODU32=%SystemRoot%\System32\OneDriveSetup.exe"

if exist "%ODU64%" (
    "%ODU64%" /uninstall >nul 2>&1
    if %errorlevel% equ 0 (
        echo [+] OneDrive (Win32) uninstalled via SysWOW64.
        call :write_log "OneDrive Win32 uninstalled via SysWOW64."
    ) else (
        echo [!] OneDrive uninstaller returned an error.
        call :write_log "ERROR: OneDrive SysWOW64 uninstaller failed (errorlevel %errorlevel%)."
    )
) else if exist "%ODU32%" (
    "%ODU32%" /uninstall >nul 2>&1
    if %errorlevel% equ 0 (
        echo [+] OneDrive (Win32) uninstalled via System32.
        call :write_log "OneDrive Win32 uninstalled via System32."
    ) else (
        echo [!] OneDrive uninstaller returned an error.
        call :write_log "ERROR: OneDrive System32 uninstaller failed (errorlevel %errorlevel%)."
    )
) else (
    echo [!] OneDrive Win32 uninstaller not found. May already be removed.
    call :write_log "WARN: OneDrive Win32 uninstaller not found."
)
exit /b

:clean_temp
set "TARGET=%~1"
set "LABEL=%~2"
if not exist "%TARGET%" exit /b
if "%PREVIEW%"=="1" (
    echo [PREVIEW] Would clean: %TARGET%
    exit /b
)
del /f /s /q "%TARGET%\*" >nul 2>&1
for /d %%D in ("%TARGET%\*") do rd /s /q "%%D" >nul 2>&1
if "%VERBOSE%"=="1" echo [LOG] %LABEL% cleaned.
call :write_log "Cleaned: %LABEL% (%TARGET%)"
exit /b

:run_or_preview
if "%PREVIEW%"=="1" (
    echo [PREVIEW] %~1
    exit /b
)
%~1 >nul 2>&1
if %errorlevel% equ 0 (
    if "%VERBOSE%"=="1" echo [LOG] %~2
    call :write_log "OK: %~2"
) else (
    echo [!] Failed: %~2 (errorlevel %errorlevel%)
    call :write_log "ERROR: %~2 failed (errorlevel %errorlevel%)"
)
exit /b

:write_log
echo [%TIME%] %~1 >> "%LOGFILE%"
exit /b

:exit
exit /b
