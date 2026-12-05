@echo off
REM =============================================================
REM run_collect.bat
REM Takes ONE snapshot of STIB vehicle positions and appends the
REM output to logs\collect.log. Meant to be run every 15 minutes
REM by the Windows Task Scheduler (96 calls per day, under the
REM 100 requests/day limit of the anonymous API).
REM Uses the Python of the project venv, no activation needed.
REM =============================================================

REM Go to the repo root (the folder above this script)
cd /d "%~dp0.."

if not exist logs mkdir logs

REM Force UTF-8 output so accents do not break the log
set PYTHONIOENCODING=utf-8

".venv\Scripts\python.exe" collecte\collect_vehicles.py >> logs\collect.log 2>&1
set EXITCODE=%ERRORLEVEL%

if not "%EXITCODE%"=="0" (
    echo [%DATE% %TIME%] collection failed, exit code %EXITCODE% >> logs\collect.log
)

exit /b %EXITCODE%
