@echo off
chcp 65001 >nul
title Smart Event (Eviq) - Full Stack Launcher
color 0f

echo =========================================================
echo       Smart Event (Eviq) - Starting All Services
echo =========================================================
echo   - AI Microservice : http://127.0.0.1:8000 (Docs: /docs)
echo   - Backend API     : http://localhost:5000 (Docs: /api/docs)
echo   - Frontend Web    : http://localhost:5173
echo =========================================================
echo.

start "Smart Event - AI Service" cmd /k ""%~dp0start-ai.bat""
start "Smart Event - Backend Server" cmd /k ""%~dp0start-backend.bat""
start "Smart Event - Frontend Server" cmd /k ""%~dp0start-frontend.bat""

echo [INFO] All 3 service windows launched.
timeout /t 3 >nul
