#!/usr/bin/env bash
set -e
cd "$(dirname "$0")/backend"
if [ -f "env/bin/python" ]; then
    PYTHON_BIN="env/bin/python"
elif [ -f "venv/bin/python" ]; then
    PYTHON_BIN="venv/bin/python"
elif [ -f ".venv/bin/python" ]; then
    PYTHON_BIN=".venv/bin/python"
elif command -v python3 >/dev/null 2>&1; then
    PYTHON_BIN="python3"
else
    PYTHON_BIN="python"
fi
echo "🐍 Using Python: $PYTHON_BIN"
echo "🚀 Applying database migrations..."
$PYTHON_BIN manage.py migrate

# Ensure port 8000 is available
if command -v fuser >/dev/null 2>&1; then
    fuser -k 8000/tcp >/dev/null 2>&1 || true
fi

echo "⚡ Starting Django development server at http://127.0.0.1:8000/..."
$PYTHON_BIN manage.py runserver 0.0.0.0:8000
