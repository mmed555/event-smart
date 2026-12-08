@echo off
chcp 65001 >nul
title Smart Event (Eviq) - AI Microservice
color 0a

echo =========================================================
echo       Smart Event (Eviq) - AI Microservice (FastAPI)
echo =========================================================
echo.

cd /d "%~dp0ai-service"

if not exist ".venv\Scripts\python.exe" (
    echo [INFO] Creating Python virtual environment and installing dependencies...
    python -m venv .venv
    if errorlevel 1 (
        echo [ERROR] Failed to create virtual environment. Make sure Python 3.11+ is installed.
        pause
        exit /b %errorlevel%
    )
    ".venv\Scripts\pip.exe" install -r requirements-dev.txt
    if errorlevel 1 (
        echo [ERROR] Failed to install Python dependencies.
        pause
        exit /b %errorlevel%
    )
)

if not exist ".env" (
    if exist ".env.example" (
        copy ".env.example" ".env" >nul
        echo [INFO] Created .env from .env.example
    )
)

echo [INFO] Starting FastAPI AI server on http://127.0.0.1:8000 ...
echo [INFO] Interactive Docs: http://127.0.0.1:8000/docs
echo.

".venv\Scripts\python.exe" -m uvicorn app.main:app --reload --host 127.0.0.1 --port 8000

pause
