@echo off
title Route Riot FastAPI Backend Server
echo ========================================================
echo Starting Route Riot FastAPI Backend Server on 0.0.0.0:8000
echo ========================================================
python -m uvicorn backend.app.main:app --host 0.0.0.0 --port 8000
pause
