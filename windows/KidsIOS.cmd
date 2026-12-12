@echo off
chcp 65001 >nul
set PYTHONUTF8=1
set PYTHONIOENCODING=utf-8
where py >nul 2>nul
if not errorlevel 1 (
  py -3 "%~dp0kidsios.py"
  exit /b
)
where python >nul 2>nul
if not errorlevel 1 (
  python "%~dp0kidsios.py"
  exit /b
)
echo Python 3.9 or newer is required: https://www.python.org/downloads/windows/
pause
exit /b 1
