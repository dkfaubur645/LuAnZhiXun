@echo off
setlocal
title Road Damage AI Service

set "PROJECT_DIR=%~dp0"
if "%PROJECT_DIR:~-1%"=="\" set "PROJECT_DIR=%PROJECT_DIR:~0,-1%"
set "AI_DIR=%PROJECT_DIR%\ai-service"
set "MODEL_FILE=%PROJECT_DIR%\models\damage\best_m512.pt"

if not exist "%AI_DIR%\main.py" (
    echo [ERROR] ai-service\main.py was not found.
    echo Check that the complete project folder was extracted.
    goto :end
)

if not exist "%MODEL_FILE%" (
    echo [ERROR] Model file was not found:
    echo %MODEL_FILE%
    echo Run "git lfs pull" in the repository root, then try again.
    echo If this folder was downloaded as a ZIP, clone the repository with Git LFS.
    goto :end
)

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

cd /d "%AI_DIR%"

%PYTHON_CMD% -c "import fastapi, uvicorn, ultralytics, PIL" >nul 2>&1
if errorlevel 1 (
    echo Installing AI service dependencies...
    %PYTHON_CMD% -m pip install -r requirements.txt
    if errorlevel 1 (
        echo [ERROR] Dependency installation failed.
        goto :end
    )
)

set "DAMAGE_MODEL_PATH=%MODEL_FILE%"
set "PORT=8300"
set "USE_CUDA=0"

echo.
echo Road Damage AI Service
echo Model : %DAMAGE_MODEL_PATH%
echo Port  : %PORT%
echo Device: CPU
echo.
echo Keep this window open while using the system.
echo Press Ctrl+C to stop the service.
echo.

%PYTHON_CMD% main.py

:end
echo.
echo Service stopped.
pause
