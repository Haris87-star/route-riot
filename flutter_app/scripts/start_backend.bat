@echo off
REM Route Riot - Backend Service Launcher for Windows
echo Starting Route Riot Core API Server...
cd /d "%~dp0\.."
if exist .venv\Scripts\activate.bat (
    call .venv\Scripts\activate.bat
)
uvicorn backend.app.main:app --reload --host 0.0.0.0 --port 8000
