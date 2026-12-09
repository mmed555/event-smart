@echo off
chcp 65001 >nul
title Smart Event (Eviq) - Backend Server
color 0e

echo =========================================================
echo       Smart Event (Eviq) - Backend API Server (Node.js)
echo =========================================================
echo.

cd /d "%~dp0backend"

if not exist "node_modules\" (
    echo [INFO] Installing backend dependencies...
    call npm install
    if errorlevel 1 (
        echo [ERROR] Failed to install npm packages.
        pause
        exit /b %errorlevel%
    )
)

if not exist ".env" (
    if exist ".env.example" (
        copy ".env.example" ".env" >nul
        echo [INFO] Created backend\.env from .env.example
        echo [WARN] Make sure DATABASE_URL and secrets in backend\.env are configured for your local MySQL.
    )
)

echo [INFO] Starting Backend API server on http://localhost:5000 ...
echo [INFO] Swagger Docs: http://localhost:5000/api/docs
echo.

call npm run dev

pause
