@echo off
cd /d "%~dp0backend"
if exist "env\Scripts\python.exe" (
    set "PYTHON_BIN=env\Scripts\python.exe"
) else if exist "venv\Scripts\python.exe" (
    set "PYTHON_BIN=venv\Scripts\python.exe"
) else if exist ".venv\Scripts\python.exe" (
    set "PYTHON_BIN=.venv\Scripts\python.exe"
) else (
    set "PYTHON_BIN=python"
)
echo Applying migrations...
%PYTHON_BIN% manage.py migrate
echo Starting backend server at http://127.0.0.1:8000/ ...
%PYTHON_BIN% manage.py runserver 0.0.0.0:8000
pause
