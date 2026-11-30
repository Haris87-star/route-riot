#!/usr/bin/env bash
# Route Riot - Backend Service Launcher for Linux / macOS
set -e
cd "$(dirname "$0")/.."
if [ -d ".venv" ]; then
    source .venv/bin/activate
fi
exec uvicorn backend.app.main:app --reload --host 0.0.0.0 --port 8000
