@echo off
cd /d "%~dp0"
py -3.12 -m pip install -r requirements.txt
if errorlevel 1 (
  echo Failed to install dependencies. Check Python 3.12 and internet connection.
  pause
  exit /b 1
)
py -3.12 presence_agent.py
pause
