#!/bin/bash

echo "Starting POS System API Server..."
echo ""

# Check if Python is installed
if ! command -v python3 &> /dev/null; then
    echo "ERROR: Python 3 is not installed"
    echo "Please install Python 3.8+ from https://www.python.org/"
    exit 1
fi

# Check if virtual environment exists
if [ ! -d "venv" ]; then
    echo "Creating virtual environment..."
    python3 -m venv venv
fi

# Activate virtual environment
source venv/bin/activate

# Install/update dependencies
echo "Installing dependencies..."
pip install -r requirements.txt --quiet

# Create .env file if it doesn't exist
if [ ! -f ".env" ]; then
    echo "Creating .env file..."
    cat > .env << EOF
HOST=0.0.0.0
PORT=8000
DEBUG=True
API_KEY=
DATA_DIR=database
EOF
    echo ".env file created with default settings."
    echo ""
fi

# Start the server
echo ""
echo "Starting API server on http://localhost:8000"
echo "Press Ctrl+C to stop the server"
echo ""
python3 run.py
