@echo off
setlocal
title Road Camera Simulator

set "PROJECT_DIR=%~dp0"
if "%PROJECT_DIR:~-1%"=="\" set "PROJECT_DIR=%PROJECT_DIR:~0,-1%"
set "LAUNCHER=%PROJECT_DIR%\camera-sim\start.py"

if not exist "%LAUNCHER%" (
    echo [ERROR] Camera simulator launcher not found:
    echo %LAUNCHER%
    goto :end
)

cd /d "%PROJECT_DIR%"

set "PYTHON_CMD="
where python >nul 2>&1
if not errorlevel 1 (
    python -c "import sys" >nul 2>&1
    if not errorlevel 1 set "PYTHON_CMD=python"
)

if not defined PYTHON_CMD (
    where py >nul 2>&1
    if not errorlevel 1 (
        py -3 -c "import sys" >nul 2>&1
        if not errorlevel 1 set "PYTHON_CMD=py -3"
    )
)

if not defined PYTHON_CMD (
    echo [ERROR] Python 3 was not found.
    echo Install Python 3.10 or later, then try again.
    goto :end
)

echo.
echo Road inspection camera simulator
echo Select the image folder inside the browser panel.
echo Press Ctrl+C in this window to stop the service.
echo.

%PYTHON_CMD% "%LAUNCHER%"

:end
echo.
echo Service stopped.
pause
