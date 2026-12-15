@echo off
chcp 65001 >nul
setlocal enabledelayedexpansion
title Smart Event (Eviq) - Mobile App (Flutter)
color 0a

echo =========================================================
echo       Smart Event (Eviq) - Mobile App (Flutter Live Mode)
echo =========================================================
echo.

if not defined GRADLE_USER_HOME if exist "D:\Android\.gradle" set "GRADLE_USER_HOME=D:\Android\.gradle"
if not defined ANDROID_HOME if exist "D:\Android\Sdk" set "ANDROID_HOME=D:\Android\Sdk"
if exist "C:\src\flutter\bin" set "PATH=%PATH%;C:\src\flutter\bin"
if exist "D:\Android\Sdk\platform-tools" set "PATH=%PATH%;D:\Android\Sdk\platform-tools"

where flutter >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Flutter CLI not found in PATH or C:\src\flutter\bin.
    pause
    exit /b 1
)

cd /d "%~dp0mobile"

if not exist ".dart_tool\" (
    echo [INFO] Installing Flutter dependencies...
    call flutter pub get
    if errorlevel 1 (
        echo [ERROR] Failed to run flutter pub get.
        pause
        exit /b %errorlevel%
    )
)

set "API_URL=http://localhost:5000"
set "DEVICE_FLAG="

where adb >nul 2>&1
if not errorlevel 1 (
    for /f "tokens=1,2" %%A in ('adb devices ^| findstr /E "device"') do (
        set "DEV_ID=%%A"
        set "DEVICE_FLAG=-d %%A"
        echo %%A | findstr /B "emulator-" >nul
        if not errorlevel 1 (
            set "API_URL=http://10.0.2.2:5000"
            echo [INFO] Detected Android Emulator: %%A
        ) else (
            echo [INFO] Detected USB Android Device: %%A
            echo [INFO] Forwarding port 5000 via adb reverse...
            adb -s %%A reverse tcp:5000 tcp:5000
        )
        goto :run_app
    )
)

:run_app
echo [INFO] Starting Flutter app in Live Mode (%API_URL%) ...
echo [INFO] Make sure Backend (:5000) and AI Service (:8000) are running.
echo.

call flutter run %DEVICE_FLAG% --dart-define=API_BASE_URL=%API_URL%

pause
