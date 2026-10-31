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

where python >nul 2>&1
if errorlevel 1 (
    where py >nul 2>&1
    if errorlevel 1 (
        echo [ERROR] Python was not found.
        goto :end
    )
    set "PYTHON_CMD=py -3"
) else (
    set "PYTHON_CMD=python"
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
