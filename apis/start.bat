@echo off
echo Starting POS System API Server...
echo.

REM Check if Python is installed
python --version >nul 2>&1
if errorlevel 1 (
    echo ERROR: Python is not installed or not in PATH
    echo Please install Python 3.8+ from https://www.python.org/
    pause
    exit /b 1
)

REM Check if virtual environment exists
if not exist "venv" (
    echo Creating virtual environment...
    python -m venv venv
)

REM Activate virtual environment
call venv\Scripts\activate.bat

REM Install/update dependencies
echo Installing dependencies...
pip install -r requirements.txt --quiet

REM Create .env file if it doesn't exist
if not exist ".env" (
    echo Creating .env file...
    (
        echo HOST=0.0.0.0
        echo PORT=8000
        echo DEBUG=True
        echo API_KEY=
        echo DATA_DIR=database
    ) > .env
    echo .env file created with default settings.
    echo.
)

REM Start the server
echo.
echo Starting API server on http://localhost:8000
echo Press Ctrl+C to stop the server
echo.
python run.py
